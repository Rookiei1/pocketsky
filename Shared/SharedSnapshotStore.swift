import Foundation
#if canImport(UIKit)
import UIKit
#endif

public final class SharedSnapshotStore {
    public static let appGroupID = "group.com.rookiei1.pocketsky"
    public static let shared = SharedSnapshotStore()

    private let defaults: UserDefaults
    private let containerURL: URL?
    private let selectedWorldKey = "pocketsky.selectedWorldID"
    private let weatherModeKey = "pocketsky.weatherFeedMode"
    private let homeCityKey = "pocketsky.homeCityPreset.v1"
    private let favoriteWorldsKey = "pocketsky.favoriteWorlds.v1"
    private let snapshotsKey = "pocketsky.weatherSnapshots.v1"

    public init(suiteName: String? = SharedSnapshotStore.appGroupID, customContainerURL: URL? = nil) {
        if let suiteName, let grouped = UserDefaults(suiteName: suiteName) {
            self.defaults = grouped
        } else {
            self.defaults = .standard
        }
        if let customContainerURL {
            self.containerURL = customContainerURL
        } else if let suiteName,
                  let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: suiteName) {
            self.containerURL = url
        } else {
            self.containerURL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        }
    }

    public var selectedWorldID: DioramaWorldID {
        get {
            guard let raw = defaults.string(forKey: selectedWorldKey),
                  let id = DioramaWorldID(rawValue: raw) else {
                return .tokyo
            }
            return id
        }
        set {
            defaults.set(newValue.rawValue, forKey: selectedWorldKey)
        }
    }

    public var weatherFeedMode: WeatherFeedMode {
        get {
            guard let raw = defaults.string(forKey: weatherModeKey),
                  let mode = WeatherFeedMode(rawValue: raw) else {
                return .localWeather
            }
            return mode
        }
        set {
            defaults.set(newValue.rawValue, forKey: weatherModeKey)
        }
    }

    /// The user's chosen or GPS-detected local city whose live weather drives ANY selected 3D diorama world in `.localWeather` mode.
    public var homeCity: CityPreset? {
        get {
            guard let data = defaults.data(forKey: homeCityKey),
                  let decoded = try? JSONDecoder().decode(CityPreset.self, from: data) else {
                return nil
            }
            return decoded
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: homeCityKey)
            } else {
                defaults.removeObject(forKey: homeCityKey)
            }
        }
    }

    /// User's chosen list of worlds to swipe through & cycle on the Home Screen widget (defaults to 5 signature worlds).
    public var selectedWorlds: [DioramaWorldID] {
        get {
            guard let rawList = defaults.stringArray(forKey: favoriteWorldsKey) else {
                return DioramaWorldID.allCases
            }
            let parsed = rawList.compactMap(DioramaWorldID.init(rawValue:))
            return parsed.isEmpty ? DioramaWorldID.allCases : parsed
        }
        set {
            let unique = Array(NSOrderedSet(array: newValue.map(\.rawValue))) as? [String] ?? []
            if !unique.isEmpty {
                defaults.set(unique, forKey: favoriteWorldsKey)
            }
        }
    }

    public func nextSelectedWorld(after current: DioramaWorldID) -> DioramaWorldID {
        let list = selectedWorlds
        guard let idx = list.firstIndex(of: current) else { return list.first ?? .tokyo }
        return list[(idx + 1) % list.count]
    }

    public func saveSnapshot(_ snapshot: WorldWeatherSnapshot) {
        var all = loadAllSnapshots()
        all[snapshot.worldID.rawValue] = snapshot
        if let data = try? JSONEncoder().encode(all) {
            defaults.set(data, forKey: snapshotsKey)
        }
    }

    public func loadSnapshot(for worldID: DioramaWorldID) -> WorldWeatherSnapshot {
        let all = loadAllSnapshots()
        return all[worldID.rawValue] ?? WorldCatalog.defaultSnapshot(for: worldID)
    }

    public func loadAllSnapshots() -> [String: WorldWeatherSnapshot] {
        guard let data = defaults.data(forKey: snapshotsKey),
              let decoded = try? JSONDecoder().decode([String: WorldWeatherSnapshot].self, from: data) else {
            return [:]
        }
        return decoded
    }

    public func snapshotImageURL(for worldID: DioramaWorldID) -> URL? {
        guard let base = containerURL else { return nil }
        let dir = base.appendingPathComponent("WidgetSnapshots", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("\(worldID.rawValue).png")
    }

    #if canImport(UIKit)
    public func saveRenderedImage(_ image: UIImage, for worldID: DioramaWorldID) {
        guard let url = snapshotImageURL(for: worldID),
              let data = image.pngData() else { return }
        try? data.write(to: url, options: .atomic)
    }

    public func loadRenderedImage(for worldID: DioramaWorldID) -> UIImage? {
        guard let url = snapshotImageURL(for: worldID),
              let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }
    #endif
}
