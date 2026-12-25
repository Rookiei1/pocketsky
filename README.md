# PocketSky — Living 3D Weather Diorama

> *Don't read the weather — watch it happen.*

Native iOS (SwiftUI + SceneKit + Apple WeatherKit + WidgetKit) app showcasing four interactive procedural 3D miniature weather worlds with living Home Screen & Lock Screen widgets.

## Worlds
- **Tokyo** — Neon rain crossing, reflective wet asphalt, umbrellas, 24-hour curved daylight scrubber & `Play day` timelapse.
- **Zermatt** — Alpine snow peak, steaming hearth chalet, snowman, and interactive 7-day snow depth card.
- **Peggy's Cove** — Storm lighthouse with rotating volumetric spotlight beam, animated waves, bobbing boat, and wind compass.
- **Kyoto** — Vermilion Torii gate, swimming koi pond, drifting sakura petals, and nighttime fireflies.

## Targets & Identifiers
- Main App: `com.rookiei1.pocketsky` (Capabilities: **WeatherKit**, **App Groups** `group.com.rookiei1.pocketsky`)
- Widget Extension: `com.rookiei1.pocketsky.widget` (Capabilities: **App Groups** `group.com.rookiei1.pocketsky`)
- App Store SKU: `pocketsky-iphone-001`
- Primary Language: English (`en-US`), Overseas App Store ($0.99 one-time, no subscription)

## CI & TestFlight Release
- `.github/workflows/test.yml` — Runs XcodeGen, builds App + WidgetKit extension + unit tests on iOS Simulator, and captures all 4 world screenshots on every push to `main`.
- `.github/workflows/testflight.yml` — Owner-only manual dispatch (`diagnose` / `bootstrap` / `release`) reusing the existing team distribution certificate read-only and verifying both `PocketSky.app` and embedded `PlugIns/PocketSkyWidget.appex` before uploading to TestFlight.
