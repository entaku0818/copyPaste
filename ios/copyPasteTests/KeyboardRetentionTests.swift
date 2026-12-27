import XCTest
@testable import ClipKit

final class KeyboardRetentionTests: XCTestCase {
    typealias Setting = KeyboardRetention.Setting

    func testSettingDoesNotTrustUnknownFormatsOrSimilarNames() {
        XCTAssertEqual(Setting.read(nil), .unknown)
        XCTAssertEqual(Setting.read([]), .unknown)
        XCTAssertEqual(Setting.read(["ja"]), .unknown)
        XCTAssertEqual(Setting.read(["en_US@sw=QWERTY"]), .notListed)
        XCTAssertEqual(Setting.read(["com.entaku.clipkit.ClipboardKeyboard"]), .listed)
        XCTAssertEqual(Setting.read(["com.entaku.clipkit.ClipboardKeyboard@sw=custom"]), .listed)
        XCTAssertEqual(Setting.read(["com.entaku.clipkit.ClipboardKeyboardFake", "ja@sw=kana"]), .unknown)
    }

    func testExactDaysAndFrozenSignals() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: dir)
        }
        var date = Date(timeIntervalSince1970: 1_800_000_000)
        let c = KeyboardUsageCounter(directory: dir, now: { date })
        let subject = KeyboardRetention(defaults: defaults, counter: c)
        var events = [(String, [String: String])]()
        func observe(_ setting: Setting) {
            subject.observe(now: date, setting: setting) { events.append(($0, $1)) }
        }
        XCTAssertTrue(c.setEnabled(true))
        c.recordAction(hasFullAccess: false)
        observe(.notListed)
        let start = date
        let end = date.addingTimeInterval(86400)
        XCTAssertEqual(c.trialUse(start: start, end: end, at: date), "unknown")
        c.recordAction(hasFullAccess: true)
        XCTAssertEqual(c.trialUse(start: start, end: end, at: date), "observed")
        XCTAssertEqual(c.trialUse(start: start, end: start, at: date), "unknown")
        observe(.listed)
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events[0].1, ["ck_keyboard_setting": "not_listed", "ck_keyboard_use": "no_signal"])
        date.addTimeInterval(86400)
        observe(.listed)
        XCTAssertEqual(events.map { $0.0 }, ["keyboard_retention_d0", "keyboard_retention_d0", "keyboard_retention_d1"])
        XCTAssertEqual(events[1].1["ck_keyboard_use"], "observed")
        XCTAssertEqual(events[0].1, events[2].1)
        date.addTimeInterval(6 * 86400)
        observe(.unknown)
        XCTAssertEqual(events.count, 5)
        XCTAssertEqual(events.last?.0, "keyboard_retention_d7")
        XCTAssertEqual(events.last?.1, events[0].1)
        XCTAssertEqual(events[3].1["ck_keyboard_use"], "no_signal")
        XCTAssertTrue(c.setEnabled(false))
        date.addTimeInterval(86400)
        observe(.unknown)
        XCTAssertEqual(events.last?.1["ck_keyboard_use"], "unknown")
        XCTAssertTrue(c.setEnabled(true))
        XCTAssertEqual(c.usageSnapshot(day: 30, date: date), [30: "no_signal"])
    }

    func testTrialFollowupIsBoundedAndDeduplicatedAcrossLaunches() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var events = [(String, [String: String])]()
        func make() -> ConversionAnalytics {
            ConversionAnalytics(defaults: defaults) { events.append(($0, $1)) }
        }
        let start = Date().addingTimeInterval(-3600)
        let end = start.addingTimeInterval(86400)
        let a = make()
        a.updateAccess("trial", original: start, end: end)
        a.log("copy_item")
        a.log("snippet_save_completed")
        let b = make()
        b.updateAccess("paid", original: end, purchase: end, now: end)
        b.updateAccess("paid", original: start, purchase: end.addingTimeInterval(-1), now: end)
        b.updateAccess("paid", original: start, purchase: end, now: end)
        make().updateAccess("paid", original: start, purchase: end, now: end)
        XCTAssertEqual(events.map { $0.0 }, ["trial_observed", "copy_item", "snippet_save_completed", "trial_paid_observed"])
        XCTAssertEqual(events.last?.1["ck_trial_actions"], "copy_and_save")
        XCTAssertEqual(events.last?.1["ck_access"], "paid")
        XCTAssertEqual(events[1].1["ck_access"], "trial")
        var trial = TrialObservation(original: start, end: end)
        trial.record("snippet_copy", now: end)
        XCTAssertEqual(trial.actions, "none_observed")
        XCTAssertFalse(trial.follow(original: start, purchase: end.addingTimeInterval(86400), now: end.addingTimeInterval(86400)))
    }
}
