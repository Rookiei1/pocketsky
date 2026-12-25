"""Verify the PocketSky iPhone archive and exported IPA (main app + WidgetKit extension) before upload."""
import argparse
import datetime as dt
import hashlib
import os
from pathlib import Path
import plistlib
import subprocess
import tempfile

APP_BUNDLE_ID = "com.rookiei1.pocketsky"
WIDGET_BUNDLE_ID = "com.rookiei1.pocketsky.widget"
APP_GROUP_ID = "group.com.rookiei1.pocketsky"


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def command(*args):
    result = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False)
    require(result.returncode == 0, f"Package verification command failed: {args[0]}\n{result.stderr.decode(errors='replace')}")
    return result.stdout


def read_plist(data):
    xml_start = data.find(b"<?xml")
    if xml_start >= 0:
        data = data[xml_start:]
    return plistlib.loads(data)


def read_signed_entitlements(bundle):
    data = command("/usr/bin/codesign", "--display", "--entitlements", "-", "--xml", str(bundle))
    try:
        entitlements = read_plist(data)
    except (plistlib.InvalidFileException, ValueError) as error:
        raise RuntimeError("codesign did not return a valid XML entitlements plist; refusing upload") from error
    require(isinstance(entitlements, dict), "Signed entitlements must be a plist dictionary")
    return entitlements


def verify_bundle(bundle, bundle_id, package_type, team_id, version, build_number, require_weatherkit, label, require_widget_extension=False, expected_min_os=None):
    info = plistlib.loads((bundle / "Info.plist").read_bytes())
    expected = {
        "CFBundleIdentifier": bundle_id,
        "CFBundlePackageType": package_type,
        "DTPlatformName": "iphoneos",
        "CFBundleShortVersionString": version,
        "CFBundleVersion": build_number,
    }
    for key, value in expected.items():
        require(info.get(key) == value, f"{label}: {key} must be {value!r}; got {info.get(key)!r}")
    require("iPhoneOS" in info.get("CFBundleSupportedPlatforms", []), f"{label}: iPhoneOS platform is missing")
    require(bool(info.get("CFBundleDisplayName")), f"{label}: CFBundleDisplayName must be non-empty")
    require(1 in info.get("UIDeviceFamily", []), f"{label}: UIDeviceFamily must include iPhone (1); got {info.get('UIDeviceFamily')!r}")
    if expected_min_os is not None:
        require(info.get("MinimumOSVersion") == expected_min_os, f"{label}: MinimumOSVersion must match host {expected_min_os!r}; got {info.get('MinimumOSVersion')!r}")
    if require_widget_extension:
        ns_ext = info.get("NSExtension")
        require(isinstance(ns_ext, dict), f"{label}: NSExtension dictionary is missing from Info.plist")
        ext_point = ns_ext.get("NSExtensionPointIdentifier")
        require(
            ext_point == "com.apple.widgetkit-extension",
            f"{label}: NSExtensionPointIdentifier must be 'com.apple.widgetkit-extension'; got {ext_point!r}",
        )
    executable = info.get("CFBundleExecutable", "")
    require(executable and Path(executable).name == executable and (bundle / executable).is_file(), f"{label}: executable is missing")

    command("/usr/bin/codesign", "--verify", "--strict", "--verbose=2", str(bundle))

    profile_path = bundle / "embedded.mobileprovision"
    require(profile_path.is_file(), f"{label}: embedded App Store profile is missing")
    profile = read_plist(command("/usr/bin/security", "cms", "-D", "-i", str(profile_path)))
    require(team_id in profile.get("TeamIdentifier", []), f"{label}: provisioning profile Team does not match")
    require("iOS" in profile.get("Platform", []), f"{label}: provisioning profile is not for iOS")
    require(not profile.get("ProvisionsAllDevices", False) and "ProvisionedDevices" not in profile, f"{label}: profile must be App Store distribution")
    expiry = profile.get("ExpirationDate")
    require(isinstance(expiry, dt.datetime), f"{label}: profile expiration is missing")
    require(expiry.replace(tzinfo=dt.timezone.utc) > dt.datetime.now(dt.timezone.utc), f"{label}: provisioning profile has expired")

    profile_ent = profile.get("Entitlements", {})
    signed_ent = read_signed_entitlements(bundle)
    prefixes = profile.get("ApplicationIdentifierPrefix", [])
    expected_app_ids = {f"{prefix}.{bundle_id}" for prefix in prefixes}
    require(profile_ent.get("application-identifier") in expected_app_ids, f"{label}: profile Bundle ID mismatch")
    require(signed_ent.get("application-identifier") == profile_ent.get("application-identifier"), f"{label}: signed app-id mismatch")
    require(profile_ent.get("com.apple.developer.team-identifier") == team_id, f"{label}: profile Team mismatch")
    require(signed_ent.get("com.apple.developer.team-identifier") == team_id, f"{label}: signed Team mismatch")
    require(profile_ent.get("get-task-allow") is False and signed_ent.get("get-task-allow") is False, f"{label}: debugging must be disabled")
    require(APP_GROUP_ID in signed_ent.get("com.apple.security.application-groups", []), f"{label}: missing App Group {APP_GROUP_ID}")
    if require_weatherkit:
        require(signed_ent.get("com.apple.developer.weatherkit") is True, f"{label}: missing WeatherKit signed entitlement")

    with tempfile.TemporaryDirectory(prefix="pocketsky-cert-") as directory:
        prefix = str(Path(directory) / "signer")
        command("/usr/bin/codesign", "--display", f"--extract-certificates={prefix}", str(bundle))
        leaf = Path(prefix + "0")
        require(leaf.is_file(), f"{label}: signing certificate missing")
        digest = hashlib.sha256(leaf.read_bytes()).digest()
        allowed = {hashlib.sha256(cert).digest() for cert in profile.get("DeveloperCertificates", [])}
        require(digest in allowed, f"{label}: signing certificate is not included in the provisioning profile")
    return info


def verify_app(app, team_id, version, build_number, label):
    app_info = verify_bundle(app, APP_BUNDLE_ID, "APPL", team_id, version, build_number, True, f"{label} App")
    command("/usr/bin/codesign", "--verify", "--deep", "--strict", "--verbose=2", str(app))
    plugins = list((app / "PlugIns").glob("*.appex")) if (app / "PlugIns").is_dir() else []
    require(len(plugins) == 1, f"{label}: expected exactly 1 embedded WidgetKit appex in PlugIns/, found {len(plugins)}")
    verify_bundle(
        plugins[0],
        WIDGET_BUNDLE_ID,
        "XPC!",
        team_id,
        version,
        build_number,
        False,
        f"{label} Widget",
        require_widget_extension=True,
        expected_min_os=app_info.get("MinimumOSVersion"),
    )
    print(f"{label}: App + WidgetKit signatures, NSExtension, entitlements, Team and {version} ({build_number}) passed.")


def verify(archive, ipa, team_id, version, build_number):
    apps = list((archive / "Products" / "Applications").glob("*.app"))
    require(len(apps) == 1, "Archive must contain exactly one iPhone app")
    verify_app(apps[0], team_id, version, build_number, "Archive")
    require(ipa.is_file(), "Exported IPA does not exist")
    with tempfile.TemporaryDirectory(prefix="pocketsky-ipa-") as directory:
        command("/usr/bin/ditto", "-x", "-k", str(ipa), directory)
        exported = list((Path(directory) / "Payload").glob("*.app"))
        require(len(exported) == 1, "Exported IPA Payload must contain exactly one iPhone app")
        verify_app(exported[0], team_id, version, build_number, "Exported IPA")
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as handle:
            handle.write(
                f"### Signed package verification passed\nArchive and exported IPA match `{APP_BUNDLE_ID}` + `{WIDGET_BUNDLE_ID}`, Team `{team_id}`, version `{version}` build `{build_number}`.\n"
            )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", required=True, type=Path)
    parser.add_argument("--ipa", required=True, type=Path)
    parser.add_argument("--team-id", required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--build-number", required=True)
    arguments = parser.parse_args()
    verify(arguments.archive, arguments.ipa, arguments.team_id, arguments.version, arguments.build_number)
