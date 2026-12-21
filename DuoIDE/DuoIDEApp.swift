import SwiftUI

@main
struct DuoIDEApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
#if DEBUG
                .task { if CommandLine.arguments.contains("-fixtures") { await model.loadFixtures() } }
#endif
        }
    }
}
