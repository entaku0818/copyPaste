import XCTest

final class BackTapGuideUITests: XCTestCase {
    @MainActor
    func testBackTapGuideOpensFromSettings() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom != .phone, "Back Tap is an iPhone feature.")
        continueAfterFailure = false

        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(en)",
            "-hasCompletedOnboarding", "YES",
            // The review prompt can cover the tab bar on a repeat launch.
            "-clipkit.launchCount", "0",
            "--reset-ad-state"
        ]
        app.launch()

        let settingsTab = app.tabBars.buttons["Settings"]
        XCTAssertTrue(settingsTab.waitForExistence(timeout: 10))
        settingsTab.tap()

        let guide = app.buttons["settings.backTapGuide"]
        XCTAssertTrue(guide.waitForExistence(timeout: 5))
        guide.tap()

        XCTAssertTrue(app.navigationBars["Set Up Back Tap"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Create a shortcut"].exists)
        XCTAssertTrue(app.staticTexts["Assign it to Back Tap"].exists)
    }
}
