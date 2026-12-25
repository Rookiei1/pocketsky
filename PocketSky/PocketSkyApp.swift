import SwiftUI

@main
struct PocketSkyApp: App {
    @StateObject private var viewModel = PocketSkyViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    if url.scheme == "pocketsky",
                       let host = url.host,
                       let world = DioramaWorldID(rawValue: host) {
                        viewModel.selectWorld(world)
                    }
                }
        }
    }
}
