import SwiftUI

@main
struct DuoIDEApp: App {
#if DEBUG
    // Signed-out fixtures must not find a token saved on this simulator.
    @State private var model = CommandLine.arguments.contains { ["-fixtureSignIn", "-fixtureNoClientID"].contains($0) }
        ? AppModel(tokenKey: UUID().uuidString) : AppModel()
#else
    @State private var model = AppModel()
#endif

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
