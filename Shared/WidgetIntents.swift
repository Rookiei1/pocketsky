import AppIntents
import WidgetKit

@available(iOS 17.0, *)
public struct CycleWorldIntent: AppIntent {
    public static var title: LocalizedStringResource = "Next Diorama World"
    public static var description = IntentDescription("Switches the PocketSky widget to the next 3D miniature world in your collection.")

    public init() {}

    public func perform() async throws -> some IntentResult {
        let store = SharedSnapshotStore.shared
        store.selectedWorldID = store.nextSelectedWorld(after: store.selectedWorldID)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
