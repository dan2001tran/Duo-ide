import XCTest

@MainActor final class SignInUITests: XCTestCase {
    let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .dark
    }

    override func tearDown() async throws {
        XCUIDevice.shared.appearance = .light
    }

    func testCodePanel() {
        launch("-fixtureSignIn")
        expect(app.buttons["Sign in with GitHub"])
        expect(app.buttons["Sign in with Token"])
        expect(app.buttons["Open Folder"])
        attachScreenshot("sign-in")

        app.buttons["Sign in with GitHub"].tap()
        let code = app.staticTexts["WDJB-MJHT"]
        expect(code)
        expect(app.staticTexts["Enter this code on GitHub"])
        expect(text(beginning: "Waiting for GitHub"))
        attachScreenshot("code-panel")

        app.buttons["Copy"].tap()
        expect(app.buttons["Copied"])

        let openGitHub = app.buttons["Open GitHub"]
        expect(openGitHub)
        XCTAssertTrue(openGitHub.isHittable)
        openGitHub.tap()
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 15))
        app.activate()
        expect(code)

        app.buttons["Cancel"].tap()
        expect(app.buttons["Sign in with GitHub"])
        XCTAssertFalse(code.exists)
    }

    // A token that works would be written to the Keychain, so only a rejected one is tested.
    func testTokenSheet() {
        launch("-fixtureSignIn")
        expect(app.buttons["Sign in with Token"])
        app.buttons["Sign in with Token"].tap()

        let title = app.navigationBars["GitHub Token"]
        let field = app.secureTextFields["Paste your token"]
        let signIn = app.buttons["Sign In"]
        expect(title)
        expect(field)
        expect(app.buttons["Paste"])
        expect(app.descendants(matching: .any)["Create a Token on GitHub"].firstMatch)   // link or button
        XCTAssertFalse(signIn.isEnabled)
        attachScreenshot("token-sheet")

        field.tap()
        field.typeText("rejected")
        XCTAssertTrue(signIn.isEnabled)
        signIn.tap()
        expect(text(beginning: "GitHub didn’t accept this token"))
        XCTAssertTrue(title.exists)
        attachScreenshot("token-rejected")

        app.buttons["Cancel"].tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 5))
    }

    func testNoClientID() {
        launch("-fixtureNoClientID")
        expect(text(beginning: "GitHub sign-in isn’t set up in this build"))
        expect(app.buttons["Sign in with Token"])
        XCTAssertFalse(app.buttons["Sign in with GitHub"].exists)
        attachScreenshot("no-client-id")
    }

    private func launch(_ argument: String) {
        app.launchArguments = [argument]
        app.launch()
    }

    private func expect(_ element: XCUIElement, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Missing \(element)", line: line)
    }

    private func text(beginning prefix: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
