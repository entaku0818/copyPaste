import XCTest

final class SnippetCopyUITests: XCTestCase {
    @MainActor
    func testCopyIsSeparateFromEditEnglish() throws {
        try verifyCopyAndEdit(language: "en", largeText: false)
    }

    @MainActor
    func testCopyIsSeparateFromEditJapaneseLargeText() throws {
        try verifyCopyAndEdit(language: "ja", largeText: true)
    }

    @MainActor
    private func verifyCopyAndEdit(language: String, largeText: Bool) throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("ClipKit-SnippetCopy-") == true)
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language == "ja" ? "ja_JP" : "en_US",
                               "-hasCompletedOnboarding", "YES", "-clipkit.launchCount", "0", "--reset-ad-state"]
        if largeText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
        let snippets = language == "ja" ? "定型文" : "Snippets"
        XCTAssertTrue(app.tabBars.buttons[snippets].waitForExistence(timeout: 20))
        // A reused simulator may be due for the automatic paywall on launch.
        let close = app.navigationBars.buttons[language == "ja" ? "閉じる" : "Close"]
        if close.exists { close.tap() }
        app.tabBars.buttons[snippets].tap()
        let addButton = app.navigationBars.buttons["plus"]
        if !addButton.waitForExistence(timeout: 2), close.exists {
            close.tap()
            app.tabBars.buttons[snippets].tap()
        }
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        let title = largeText ? "Long reply title with a long name" : "Copy test reply"
        let existing = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "snippet.edit.", title
        )).firstMatch
        if !existing.exists {
            addButton.tap()
            app.textFields.firstMatch.tap()
            app.textFields.firstMatch.typeText(title)
            app.textViews.firstMatch.tap()
            app.textViews.firstMatch.typeText("Reply for {date} at {time}")
            app.buttons[language == "ja" ? "保存" : "Save"].tap()
        }
        let copy = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "snippet.copy.", title)).firstMatch
        XCTAssertTrue(copy.waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(copy.frame.height, 44)
        XCTAssertGreaterThanOrEqual(copy.frame.width, 44)
        copy.tap()
        let copied = language == "ja" ? "コピー済み" : "Copied"
        XCTAssertEqual(copy.value as? String, copied)
        if largeText {
            XCTAssertLessThanOrEqual(copy.frame.height, 100, "Accessible copy icon must not wrap into a tall text column")
            XCTAssertLessThanOrEqual(copy.frame.width, 100)
        }
        XCTAssertFalse(app.navigationBars[language == "ja" ? "定型文を編集" : "Edit Snippet"].exists)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Snippet copy \(language) largeText=\(largeText)"
        shot.lifetime = .keepAlways
        add(shot)
        let edit = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "snippet.edit.", title)).firstMatch
        edit.tap()
        XCTAssertTrue(app.navigationBars[language == "ja" ? "定型文を編集" : "Edit Snippet"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textViews.firstMatch.value as? String, "Reply for {date} at {time}")
        app.buttons[language == "ja" ? "キャンセル" : "Cancel"].tap()
        // Leave no fixture behind, and exercise swipe deletion with two independent row buttons.
        let cell = app.cells.containing(.button, identifier: edit.identifier).firstMatch
        cell.swipeLeft()
        app.buttons[language == "ja" ? "削除" : "Delete"].tap()
        XCTAssertFalse(copy.exists)
    }
}
