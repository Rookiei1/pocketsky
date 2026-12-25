#!/bin/bash
# Captures simulator screenshots for all 4 PocketSky 3D diorama worlds.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build/screenshots"
mkdir -p "$OUT"
cp "$ROOT/PocketSky/Assets.xcassets/AppIcon.appiconset/AppIcon.png" "$OUT/AppIcon.png"
sips -z 180 180 "$OUT/AppIcon.png" --out "$OUT/AppIcon-180.png" >/dev/null

APP="$(find "$ROOT/build/DerivedData" -path '*Debug-iphonesimulator/PocketSky.app' -type d | head -n 1)"
if [[ -z "$APP" ]]; then
  echo "Debug app was not built." >&2
  exit 1
fi

DEVICE_UDID="$(python3 - <<'PY'
import json, subprocess
data = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))
phones = [
    d for rt, ds in data["devices"].items() if "iOS" in rt
    for d in ds if d.get("isAvailable") and "iPhone" in d.get("name", "")
]
pick = next((d for d in phones if "Pro" in d["name"] and "Max" in d["name"]), None) \
    or next((d for d in phones if "Pro" in d["name"]), None) \
    or (phones[0] if phones else None)
if not pick:
    raise SystemExit("No iPhone simulator available")
print(pick["udid"])
PY
)"

xcrun simctl boot "$DEVICE_UDID" || true
xcrun simctl bootstatus "$DEVICE_UDID" -b
xcrun simctl install "$DEVICE_UDID" "$APP"

for WORLD in tokyo london arabia newYork zermatt peggysCove kyoto; do
  xcrun simctl terminate "$DEVICE_UDID" com.rookiei1.pocketsky || true
  xcrun simctl launch "$DEVICE_UDID" com.rookiei1.pocketsky -PocketSkyWorld "$WORLD" -PocketSkyShowcaseOnly
  sleep 4
  xcrun simctl io "$DEVICE_UDID" screenshot "$OUT/world-${WORLD}.png"
done

find "$OUT" -name '*.png' -print
