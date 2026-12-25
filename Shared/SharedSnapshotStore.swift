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
