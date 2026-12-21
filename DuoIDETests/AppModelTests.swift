import Testing
@testable import DuoIDE

@MainActor
struct AppModelTests {
    @Test func startsInFileMode() {
        #expect(AppModel().mode == .file)
    }
}
