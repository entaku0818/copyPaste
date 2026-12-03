//
//  copyPasteUITests.swift
//  copyPasteUITests
//
//  Created by 遠藤拓弥 on 2025/05/02.
//

import XCTest

final class ClipKitUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testExample() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launch()

        // Use XCTAssert and related functions to verify your tests produce the correct results.
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
    /// Real UI capture driver; run only on the dedicated, disposable preview Simulator.
    @MainActor
    func testAppPreviewCapture() throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("ClipKit-AppPreview-") == true,
            "Capture is restricted to a dedicated disposable App Preview Simulator.")
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP",
            "-hasCompletedOnboarding", "YES", "-clipkit.launchCount", "0", "--reset-ad-state"]
        app.launch()
        let tab = app.tabBars.buttons["定型文"]
        XCTAssertTrue(tab.waitForExistence(timeout: 20))
        tab.tap()
        // Seed one dummy template through the same UI used in the recording.
        app.navigationBars.buttons["plus"].tap()
        let seedTitle = app.textFields.firstMatch
        XCTAssertTrue(seedTitle.waitForExistence(timeout: 5))
        seedTitle.tap()
        seedTitle.typeText("いつもの挨拶")
        app.textViews.firstMatch.tap()
        app.textViews.firstMatch.typeText("お世話になっております。よろしくお願いいたします。")
        app.buttons["保存"].tap()
        sleep(3)
        print("PREVIEW_READY")
        sleep(12)
        app.navigationBars.buttons["plus"].tap()
        let title = app.textFields.firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
        title.typeText("お礼の返信")
        let body = app.textViews.firstMatch
        body.tap()
        body.typeText("ありがとうございます。確認してご連絡します。")
        sleep(2)
        app.buttons["保存"].tap()
        sleep(4)
        app.buttons.containing(.staticText, identifier: "お礼の返信").firstMatch.tap()
        XCTAssertTrue(app.navigationBars["定型文を編集"].waitForExistence(timeout: 5))
        sleep(4)
        app.buttons["キャンセル"].tap()
        sleep(4)
    }
}
