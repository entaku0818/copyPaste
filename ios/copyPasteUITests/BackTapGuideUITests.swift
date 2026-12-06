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
            // This test starts after clipboard onboarding; its alert blocks the tab bar.
            "-hasRequestedClipboardPermission", "YES",
            // Reproduce the startup sheet that blocked Settings in CI.
            "-clipkit.autoPaywall.onboardingTrialPending", "YES",
            // The review prompt can cover the tab bar on a repeat launch.
            "-clipkit.launchCount", "0",
            "--reset-ad-state"
        ]
        app.launch()

        // A trial/monthly paywall can be pending in the reused CI installation.
        // This test covers Settings, so dismiss that independent startup sheet first.
        let paywallClose = app.buttons["Close"]
        XCTAssertTrue(paywallClose.waitForExistence(timeout: 10))
        paywallClose.tap()

        let settingsTab = app.tabBars.buttons["Settings"]
        XCTAssertTrue(settingsTab.waitForExistence(timeout: 10))
        let hittable = NSPredicate(format: "isHittable == true")
        expectation(for: hittable, evaluatedWith: settingsTab)
        waitForExpectations(timeout: 10)
        settingsTab.tap()

        let guide = app.buttons["settings.backTapGuide"]
        XCTAssertTrue(guide.waitForExistence(timeout: 5))
        guide.tap()

        XCTAssertTrue(app.navigationBars["Set Up Back Tap"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Create a shortcut"].exists)
        XCTAssertTrue(app.staticTexts["Assign it to Back Tap"].exists)
    }
}
