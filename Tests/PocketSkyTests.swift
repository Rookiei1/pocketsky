import XCTest
@testable import PocketSky

final class PocketSkyTests: XCTestCase {
    func testAllFourWorldsHaveDistinctMetadata() {
        let all = DioramaWorldID.allCases
        XCTAssertEqual(all.count, 4)
        XCTAssertEqual(Set(all.map(\.displayName)).count, 4)
        XCTAssertEqual(DioramaWorldID.tokyo.next, .zermatt)
        XCTAssertEqual(DioramaWorldID.kyoto.next, .tokyo)
        XCTAssertEqual(DioramaWorldID.tokyo.previous, .kyoto)
    }

    func testAtmosphereDayNightInterpolation() {
        let midnight = AtmosphereState.compute(hour: 0.0, weather: .clear)
        let noon = AtmosphereState.compute(hour: 13.0, weather: .clear)
        let dusk = AtmosphereState.compute(hour: 18.5, weather: .rain)

        XCTAssertEqual(midnight.nightFactor, 1.0, accuracy: 0.01)
        XCTAssertEqual(noon.nightFactor, 0.0, accuracy: 0.01)
        XCTAssertGreaterThan(dusk.nightFactor, 0.4)
        XCTAssertLessThan(dusk.nightFactor, 0.8)
        XCTAssertGreaterThan(AtmosphereState.compute(hour: 21.0, weather: .gale).windStrength, 0.8)
    }

    func testHourFormattingAndWrapping() {
        XCTAssertEqual(WorldCatalog.formatHour12(0.0), "12:00 AM")
        XCTAssertEqual(WorldCatalog.formatHour12(2.5), "2:30 AM")
        XCTAssertEqual(WorldCatalog.formatHour12(12.0), "12:00 PM")
        XCTAssertEqual(WorldCatalog.formatHour12(21.0), "9:00 PM")
        XCTAssertEqual(WorldCatalog.formatHour12(26.5), "2:30 AM")
    }

    func testSharedSnapshotStoreRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let suite = "com.rookiei1.pocketsky.tests.\(UUID().uuidString)"
        let store = SharedSnapshotStore(suiteName: suite, customContainerURL: tempDir)
        defer {
            UserDefaults().removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: tempDir)
        }

        store.selectedWorldID = .peggysCove
        XCTAssertEqual(store.selectedWorldID, .peggysCove)

        var snap = WorldCatalog.defaultSnapshot(for: .tokyo)
        snap.temperatureC = 14
        snap.weather = .clear
        store.saveSnapshot(snap)

        let loaded = store.loadSnapshot(for: .tokyo)
        XCTAssertEqual(loaded.temperatureC, 14)
        XCTAssertEqual(loaded.weather, .clear)
    }

    func testOpenMeteoWmoCodeMapping() {
        XCTAssertEqual(WeatherRepository.mapWmoCode(0, windKmh: 10), .clear)
        XCTAssertEqual(WeatherRepository.mapWmoCode(63, windKmh: 15), .rain)
        XCTAssertEqual(WeatherRepository.mapWmoCode(73, windKmh: 12), .snow)
        XCTAssertEqual(WeatherRepository.mapWmoCode(0, windKmh: 62), .gale)
    }
}
