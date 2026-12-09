import XCTest

final class ReviewPromptUITests: XCTestCase {
    @MainActor
    func testNoRatingOrSatisfactionPromptDuringOnboardingOrLaterLaunches() {
        let app = XCUIApplication()
        app.launchEnvironment["CLIPKIT_REVIEW_TEST_FRESH_USE"] = "1"
        for (launchCount, onboardingComplete) in [(0, false), (1, false), (100, true)] {
            app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                "-clipkit.launchCount", String(launchCount),
                "-hasCompletedOnboarding", onboardingComplete ? "YES" : "NO"]
            app.launch()
            XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 15))
            let satisfaction = app.staticTexts["Are you satisfied with the app quality?"]
            XCTAssertFalse(satisfaction.waitForExistence(timeout: 5),
                           "No unsolicited rating pre-prompt at launch count \(launchCount)")
            XCTAssertFalse(app.buttons["Satisfied"].exists)
            XCTAssertFalse(app.alerts.buttons["Submit"].exists)
            let screenshot = XCTAttachment(screenshot: app.screenshot())
            screenshot.name = "no-rating-launch-\(launchCount)-onboarding-\(!onboardingComplete)"
            screenshot.lifetime = .keepAlways
            add(screenshot)
            app.terminate()
        }
    }
}
