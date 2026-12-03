import XCTest
final class InternationalAssetUITests: XCTestCase {
    /// Real UI capture driver; run only on the dedicated, disposable preview Simulator.
    @MainActor
    func testEnglishPreviewCapture() throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("ClipKit-AppPreview-") == true,
            "Capture is restricted to a dedicated disposable App Preview Simulator.")
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
            "-hasCompletedOnboarding", "YES", "-clipkit.launchCount", "0", "--reset-ad-state"]
        app.launch()
        let tab = app.tabBars.buttons["Snippets"]
        XCTAssertTrue(tab.waitForExistence(timeout: 20))
        tab.tap()
        // Seed one dummy template through the same UI used in the recording.
        app.navigationBars.buttons["plus"].tap()
        let seedTitle = app.textFields.firstMatch
        XCTAssertTrue(seedTitle.waitForExistence(timeout: 5))
        seedTitle.tap()
        seedTitle.typeText("Quick reply")
        app.textViews.firstMatch.tap()
        app.textViews.firstMatch.typeText("Thanks for your message. I will get back to you soon.")
        app.buttons["Save"].tap()
        sleep(3)
        print("PREVIEW_READY")
        sleep(12)
        app.navigationBars.buttons["plus"].tap()
        let title = app.textFields.firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
        title.typeText("Order update")
        let body = app.textViews.firstMatch
        body.tap()
        body.typeText("Thanks for your order. I will send an update shortly.")
        sleep(2)
        app.buttons["Save"].tap()
        sleep(4)
        app.buttons.containing(.staticText, identifier: "Order update").firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Edit Snippet"].waitForExistence(timeout: 5))
        sleep(4)
        app.buttons["Cancel"].tap()
        sleep(4)
    }
}
