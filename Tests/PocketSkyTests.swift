import XCTest
@testable import PocketSky

final class PocketSkyTests: XCTestCase {
    func testAllSevenWorldsHaveDistinctMetadata() {
        let all = DioramaWorldID.allCases
        XCTAssertEqual(all.count, 7)
        XCTAssertEqual(Set(all.map(\.displayName)).count, 7)
        XCTAssertEqual(DioramaWorldID.tokyo.next, .london)
        XCTAssertEqual(DioramaWorldID.london.next, .arabia)
        XCTAssertEqual(DioramaWorldID.arabia.displayName, "Riyadh")
        XCTAssertEqual(DioramaWorldID.kyoto.next, .tokyo)
        XCTAssertEqual(DioramaWorldID.tokyo.previous, .kyoto)
    }

    func testGlobalCityDirectoryIncludesMiddleEastAndMajorHubs() {
        let ids = Set(GlobalCityDirectory.majorCities.map(\.id))
        XCTAssertTrue(ids.contains("riyadh"))
        XCTAssertTrue(ids.contains("jeddah"))
        XCTAssertTrue(ids.contains("dubai"))
        XCTAssertTrue(ids.contains("doha"))
        XCTAssertTrue(ids.contains("london"))
        XCTAssertTrue(ids.contains("new-york"))
        XCTAssertTrue(ids.contains("tokyo"))
        XCTAssertEqual(GlobalCityDirectory.preset(id: "riyadh")?.recommendedWorld, .arabia)
        XCTAssertEqual(GlobalCityDirectory.preset(id: "london")?.recommendedWorld, .london)
    }

    func testAtmosphereDayNightAndDesertTint() {
        let midnight = AtmosphereState.compute(hour: 0.0, weather: .clear)
        let noon = AtmosphereState.compute(hour: 13.0, weather: .clear)
        let dusk = AtmosphereState.compute(hour: 18.5, weather: .rain)
        let arabiaNoon = AtmosphereState.compute(hour: 13.0, weather: .clear, world: .arabia)

        XCTAssertEqual(midnight.nightFactor, 1.0, accuracy: 0.01)
        XCTAssertEqual(noon.nightFactor, 0.0, accuracy: 0.01)
        XCTAssertGreaterThan(dusk.nightFactor, 0.4)
        XCTAssertLessThan(dusk.nightFactor, 0.8)
        XCTAssertGreaterThan(AtmosphereState.compute(hour: 21.0, weather: .gale).windStrength, 0.8)
        XCTAssertGreaterThan(arabiaNoon.bottomRGB.r, noon.bottomRGB.r)
    }

    func testHourFormattingAndWrapping() {
        XCTAssertEqual(WorldCatalog.formatHour12(0.0), "12:00 AM")
        XCTAssertEqual(WorldCatalog.formatHour12(2.5), "2:30 AM")
        XCTAssertEqual(WorldCatalog.formatHour12(12.0), "12:00 PM")
        XCTAssertEqual(WorldCatalog.formatHour12(21.0), "9:00 PM")
        XCTAssertEqual(WorldCatalog.formatHour12(26.5), "2:30 AM")
    }

    func testSharedSnapshotStoreRoundTripAndCollection() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let suite = "com.rookiei1.pocketsky.tests.\(UUID().uuidString)"
        let store = SharedSnapshotStore(suiteName: suite, customContainerURL: tempDir)
        defer {
            UserDefaults().removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: tempDir)
        }

        store.selectedWorlds = [.london, .arabia, .tokyo]
        XCTAssertEqual(store.nextSelectedWorld(after: .london), .arabia)
        XCTAssertEqual(store.nextSelectedWorld(after: .tokyo), .london)

        store.weatherFeedMode = .localWeather
        XCTAssertEqual(store.weatherFeedMode, .localWeather)

        if let riyadh = GlobalCityDirectory.preset(id: "riyadh") {
            store.homeCity = riyadh
            XCTAssertEqual(store.homeCity?.name, "Riyadh")
        }

        var snap = WorldCatalog.defaultSnapshot(for: .london)
        snap.temperatureC = 14
        snap.weather = .clear
        snap.drivenByLocalCity = "Riyadh"
        store.saveSnapshot(snap)

        let loaded = store.loadSnapshot(for: .london)
        XCTAssertEqual(loaded.temperatureC, 14)
        XCTAssertEqual(loaded.drivenByLocalCity, "Riyadh")
        XCTAssertTrue(loaded.isDrivenByLocalWeather)
        XCTAssertEqual(loaded.localizedWeatherCityName, "Riyadh")
        XCTAssertEqual(loaded.localizedCityName, "London")
    }

    func testOpenMeteoWmoCodeMapping() {
        XCTAssertEqual(WeatherRepository.mapWmoCode(0, windKmh: 10), .clear)
        XCTAssertEqual(WeatherRepository.mapWmoCode(63, windKmh: 15), .rain)
        XCTAssertEqual(WeatherRepository.mapWmoCode(73, windKmh: 12), .snow)
        XCTAssertEqual(WeatherRepository.mapWmoCode(0, windKmh: 62), .gale)
    }

    func testAllNineLocalizationsConfigured() {
        let required: Set<String> = ["en", "zh-Hans", "zh-Hant", "ja", "ko", "ar", "es", "fr", "de"]
        XCTAssertEqual(Set(L10n.supportedLocales), required)

        let plistLocalizations = Bundle.main.infoDictionary?["CFBundleLocalizations"] as? [String] ?? []
        XCTAssertTrue(
            required.isSubset(of: Set(plistLocalizations)),
            "Missing CFBundleLocalizations: \(required.subtracting(plistLocalizations))"
        )

        let bundleLocalizations = Set(Bundle.main.localizations)
        XCTAssertTrue(
            required.isSubset(of: bundleLocalizations),
            "Missing compiled bundle localizations: \(required.subtracting(bundleLocalizations))"
        )
    }
}
