import XCTest

final class MeasurementUITests: XCTestCase {
    @MainActor
    func testOptionalConsentAndSaveRecall() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("ClipKit-AppPreview-") == true)
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-hasCompletedOnboarding", "YES", "-clipkit.launchCount", "0", "--reset-ad-state", "-FIRDebugEnabled"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Settings"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Settings"].tap()
        let toggle = app.switches["settings.keyboardMeasurement"]
        for _ in 0..<4 where !toggle.isHittable { app.swipeUp() }
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "0")
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "1")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Optional content-free keyboard measurement consent"
        shot.lifetime = .keepAlways
        add(shot)
        if ProcessInfo.processInfo.environment["CLIPKIT_RECEIPT_FIXTURE"] == "1" {
            // Host writes two dummy requests through the same counter implementation.
            // This validates aggregate delivery, not a real keyboard tap / paste success.
            fputs("KEYBOARD_COUNTER_FIXTURE_READY\n", stderr)
            fflush(stderr)
            sleep(15)
            XCUIDevice.shared.press(.home)
            app.activate()
            sleep(5)
        }
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "0")
        app.tabBars.buttons["Snippets"].tap()
        app.navigationBars.buttons["plus"].tap()
        app.textFields.firstMatch.tap()
        app.textFields.firstMatch.typeText("Test receipt")
        app.textViews.firstMatch.tap()
        app.textViews.firstMatch.typeText("Dummy customer reply")
        app.buttons["Save"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Test receipt")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(app.navigationBars["Edit Snippet"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textViews.firstMatch.value as? String, "Dummy customer reply")
        // Give Firebase debug delivery an opportunity; receive evidence is checked separately.
        sleep(5)
    }
}
