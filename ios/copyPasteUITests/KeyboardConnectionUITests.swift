import XCTest

/// Opt-in real extension/host checks; never changes the CI or a user's simulator settings.
final class KeyboardConnectionUITests: XCTestCase {
    private let urlID = "E6EFB595-1530-4BA3-AE25-3C7FE27F0001"
    private let imageID = "E6EFB595-1530-4BA3-AE25-3C7FE27F0002"
    private let savedURL = "https://example.com/clipkit-growth-cafe"

    @MainActor
    func testRealExtensionConnectionAndCandidates() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("ClipKit-Growth") == true)
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                               "-hasCompletedOnboarding", "YES", "-clipkit.launchCount", "0",
                               "-cloudKitSyncMode", "disabled", "--reset-ad-state", "--verify-keyboard-connection"]
        app.launch()
        let normal = app.textViews["keyboardVerification.normalHost"]
        XCTAssertTrue(normal.waitForExistence(timeout: 20), app.debugDescription)
        let ready = NSPredicate(format: "label CONTAINS %@", "Fixtures ready")
        expectation(for: ready, evaluatedWith: app.staticTexts["keyboardVerification.status"])
        waitForExpectations(timeout: 10)
        // Install/open host before Settings activation, avoiding simulator reinstall races.
        try configureKeyboard(fullAccess: true)
        // Permission changes may relaunch the app without its verification arguments.
        app.launch()
        XCTAssertTrue(normal.waitForExistence(timeout: 20), app.debugDescription)
        normal.tap()
        if app.buttons["Continue"].exists { app.buttons["Continue"].tap() }
        if app.segmentedControls["keyboard.mode"].exists {
            app.buttons["Next keyboard"].press(forDuration: 1.2)
            app.cells.matching(NSPredicate(format: "label BEGINSWITH %@", "English (US)")).firstMatch.tap()
        }
        normal.typeText(" cafe")
        try switchToClipKit(app)
        related(app)
        record(app, "normal input and real extension")
        XCTAssertTrue(app.buttons[urlID].waitForExistence(timeout: 10), app.debugDescription)
        app.buttons[urlID].tap()
        XCTAssertTrue((normal.value as? String ?? "").contains(savedURL))

        app.buttons["keyboardVerification.failHistory"].tap()
        related(app)
        expectation(for: NSPredicate(format: "label CONTAINS %@", "読み込めません"), evaluatedWith: app.staticTexts["keyboard.message"])
        waitForExpectations(timeout: 5)
        XCTAssertFalse(app.buttons[urlID].exists, "Failed reload must remove stale candidates")
        record(app, "history read failure clears stale candidates")
        app.buttons["keyboardVerification.recoverHistory"].tap()
        related(app)
        XCTAssertTrue(app.buttons[urlID].waitForExistence(timeout: 10))

        app.buttons["keyboardVerification.longContext"].tap()
        related(app)
        record(app, "400 character host context")
        XCTAssertTrue(app.buttons[urlID].waitForExistence(timeout: 5))
        app.buttons["keyboardVerification.selectCafe"].tap()
        related(app)
        record(app, "selected cafe")
        XCTAssertTrue(app.staticTexts["keyboard.contextDiagnostic"].label.contains("selected=4"))
        app.buttons[urlID].tap()
        XCTAssertEqual(normal.value as? String, "prefix " + savedURL + " suffix")

        app.buttons["keyboardVerification.clear"].tap()
        related(app)
        record(app, "empty host context")
        XCTAssertFalse(app.buttons[urlID].exists)
        XCTAssertTrue(app.staticTexts["keyboard.message"].exists)

        app.segmentedControls["keyboardVerification.mode"].buttons["Rich"].tap()
        let rich = app.textViews["keyboardVerification.richHost"]
        XCTAssertTrue(rich.waitForExistence(timeout: 5))
        if !app.segmentedControls["keyboard.mode"].exists { try switchToClipKit(app) }
        related(app)
        XCTAssertTrue(app.buttons[imageID].waitForExistence(timeout: 5), app.debugDescription)
        app.buttons[imageID].tap()
        XCTAssertTrue(app.staticTexts["keyboard.message"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["keyboard.message"].label.contains("画像をコピーしました"))
        rich.press(forDuration: 1.2)
        print("KEYBOARD_PASTE_MENU: " + app.debugDescription)
        let paste = app.menuItems["Paste"].exists ? app.menuItems["Paste"] : app.buttons["Paste"]
        XCTAssertTrue(paste.waitForExistence(timeout: 5), app.debugDescription)
        paste.tap()
        if app.alerts.buttons["Allow Paste"].waitForExistence(timeout: 2) { app.alerts.buttons["Allow Paste"].tap() }
        let attached = NSPredicate(format: "label CONTAINS %@", "richAttachments=1")
        expectation(for: attached, evaluatedWith: app.staticTexts["keyboardVerification.hostResult"])
        waitForExpectations(timeout: 10)
        record(app, "extension copy and rich host manual paste")

        try configureKeyboard(fullAccess: false)
        // Permission changes may relaunch the app without its verification arguments.
        app.launch()
        XCTAssertTrue(normal.waitForExistence(timeout: 20), app.debugDescription)
        if !app.segmentedControls["keyboard.mode"].exists { try switchToClipKit(app) }
        related(app)
        record(app, "Full Access denied")
        if app.buttons[imageID].exists { app.buttons[imageID].tap() }
        XCTAssertTrue(app.staticTexts["keyboard.message"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.staticTexts["keyboard.message"].label.contains("フルアクセス"))

        app.segmentedControls["keyboardVerification.mode"].buttons["Secure"].tap()
        let secure = app.secureTextFields["keyboardVerification.secureHost"]
        XCTAssertTrue(secure.waitForExistence(timeout: 5))
        secure.tap()
        XCTAssertFalse(app.segmentedControls["keyboard.mode"].exists)
        record(app, "secure host uses system keyboard")
        app.buttons["keyboardVerification.cleanup"].tap()
        expectation(for: NSPredicate(format: "label CONTAINS %@", "Fixtures removed"), evaluatedWith: app.staticTexts["keyboardVerification.status"])
        waitForExpectations(timeout: 10)
    }

    @MainActor
    private func related(_ app: XCUIApplication) {
        let mode = app.segmentedControls["keyboard.mode"]
        XCTAssertTrue(mode.waitForExistence(timeout: 10), app.debugDescription)
        mode.buttons.element(boundBy: 0).tap()
        mode.buttons.element(boundBy: 2).tap()
    }

    @MainActor
    private func switchToClipKit(_ app: XCUIApplication) throws {
        if app.segmentedControls["keyboard.mode"].exists { return }
        let globe = app.buttons["Next keyboard"].exists ? app.buttons["Next keyboard"] : app.buttons["Emoji"]
        XCTAssertTrue(globe.waitForExistence(timeout: 10), app.debugDescription)
        globe.press(forDuration: 1.2)
        let entry = app.cells.matching(NSPredicate(format: "label CONTAINS[c] %@", "ClipboardKeyboard")).firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 5), app.debugDescription)
        entry.tap()
        XCTAssertTrue(app.segmentedControls["keyboard.mode"].waitForExistence(timeout: 15), app.debugDescription)
    }

    @MainActor
    private func configureKeyboard(fullAccess: Bool) throws {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        settings.launch()
        for _ in 0..<5 {
            let back = settings.navigationBars.buttons["BackButton"]
            if back.exists { back.tap() } else { break }
        }
        let general = settings.buttons["General"]
        for _ in 0..<6 where !general.exists { settings.swipeDown() }
        for _ in 0..<6 where !general.isHittable { settings.swipeUp() }
        XCTAssertTrue(general.exists, settings.debugDescription)
        general.tap()
        let keyboard = settings.buttons["Keyboard"]
        for _ in 0..<6 where !keyboard.isHittable { settings.swipeUp() }
        XCTAssertTrue(keyboard.exists, settings.debugDescription)
        keyboard.tap()
        let keyboards = settings.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Keyboards")).firstMatch
        XCTAssertTrue(keyboards.waitForExistence(timeout: 5), settings.debugDescription)
        keyboards.tap()
        let installed = settings.cells["com.entaku.clipkit.ClipboardKeyboard"]
        if !installed.exists {
            settings.buttons["AddNewKeyboard"].tap()
            let entry = settings.cells.matching(NSPredicate(format: "label CONTAINS[c] %@", "ClipKit")).firstMatch
            XCTAssertTrue(entry.waitForExistence(timeout: 5), settings.debugDescription)
            entry.tap()
        }
        XCTAssertTrue(installed.waitForExistence(timeout: 5), settings.debugDescription)
        installed.tap()
        print("KEYBOARD_PERMISSION: " + settings.debugDescription)
        let permission = settings.switches.firstMatch
        XCTAssertTrue(permission.waitForExistence(timeout: 5), settings.debugDescription)
        if (permission.value as? String == "1") != fullAccess {
            permission.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
            if fullAccess && settings.buttons["Allow"].waitForExistence(timeout: 3) { settings.buttons["Allow"].tap() }
        }
        XCTAssertEqual(permission.value as? String, fullAccess ? "1" : "0")
    }

    @MainActor
    private func record(_ app: XCUIApplication, _ stage: String) {
        let diagnostic = app.staticTexts["keyboard.contextDiagnostic"]
        let host = app.staticTexts["keyboardVerification.hostResult"]
        print("REAL_KEYBOARD_PROBE: \(stage): \(diagnostic.exists ? diagnostic.label : "extension absent"), \(host.label)")
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = stage
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
