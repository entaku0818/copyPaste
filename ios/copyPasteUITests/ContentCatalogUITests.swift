import XCTest

final class ContentCatalogUITests: XCTestCase {
    @MainActor
    func testCustomCategoryCanBeCreatedRenamedAndDeleted() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP",
                               "-hasCompletedOnboarding", "YES", "-clipkit.launchCount", "0", "--reset-ad-state"]
        app.launch()
        let manage = app.buttons["catalog.manage"]
        XCTAssertTrue(manage.waitForExistence(timeout: 30))
        manage.tap()
        app.buttons["カテゴリを追加"].tap()
        let name = app.textFields["catalog.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        let title = "GrowthCategory" + String(UUID().uuidString.prefix(6))
        name.tap()
        name.typeText(title)
        app.buttons["catalog.save"].tap()
        let created = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "catalog.category.", title)).firstMatch
        for _ in 0..<8 {
            if created.exists && created.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(created.exists, app.debugDescription)
        created.tap()
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Updated")
        let renamed = try XCTUnwrap(name.value as? String)
        XCTAssertTrue(renamed.contains("Updated"))
        XCTAssertNotEqual(renamed, title)
        app.buttons["catalog.save"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "catalog.category.", renamed)).firstMatch.waitForExistence(timeout: 5))
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.lifetime = .keepAlways
        add(screenshot)
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label == %@", "catalog.menu.", renamed)).firstMatch.tap()
        app.buttons["削除"].tap()
        app.buttons["削除"].tap()
        XCTAssertFalse(app.staticTexts[renamed].exists)
    }
}
