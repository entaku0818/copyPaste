import XCTest
@testable import ClipKit

final class ConversionAnalyticsTests: XCTestCase {
    func testLimitCohortsAndReturns() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var events: [(String, [String: String])] = []
        let analytics = ConversionAnalytics(defaults: defaults) { events.append(($0, $1)) }
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        analytics.launch(now: now)
        analytics.foreground(now: now)
        analytics.inventory(history: 19, favorites: 9, oldest: now, snippets: 2, free: true, now: now)
        analytics.updateAccess("trial", now: now)
        analytics.inventory(history: 20, favorites: 10, oldest: now.addingTimeInterval(-345600),
                            snippets: 3, free: true, now: now)
        XCTAssertFalse(events.contains { $0.0 == "free_limit_reached" })
        analytics.updateAccess("free", now: now)
        analytics.foreground(now: now)
        let hits = events.filter { $0.0 == "free_limit_reached" }
        XCTAssertEqual(hits.count, 4)
        XCTAssertEqual(Set(hits.compactMap { $0.1["ck_limit"] }), ["history", "favorite", "age_limit", "snippet"])
        XCTAssertEqual(hits.first?.1["ck_history_days"], "d_0")
        XCTAssertFalse(events.contains { $0.0 == "free_limit_return" })
        let next = ConversionAnalytics(defaults: defaults) { events.append(($0, $1)) }
        for _ in 0..<2 { next.foreground(now: now.addingTimeInterval(86400)) }
        let returns = events.filter { $0.0 == "free_limit_return" }
        XCTAssertEqual(returns.count, 4)
        XCTAssertEqual(returns.first?.1["ck_active_days_7"], "n_2")
        XCTAssertEqual(returns.first?.1["ck_age_days"], "d_1")
        XCTAssertEqual(returns.first?.1["ck_access"], "unknown")
        next.foreground(now: now.addingTimeInterval(8 * 86400))
        XCTAssertEqual(events.last?.1["ck_active_days_7"], "n_1")
    }

    func testUpgradeAndTrigger() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(5, forKey: "clipkit.launchCount")
        var fields: [String: String] = [:]
        let analytics = ConversionAnalytics(defaults: defaults) { fields = $1 }
        analytics.launch()
        analytics.foreground()
        analytics.log("paywall_viewed", ["source": "settings_export"])
        XCTAssertEqual(fields["ck_trigger"], "settings_export")
        XCTAssertEqual(fields["ck_age_days"], "unknown")
        XCTAssertEqual(fields["ck_history"], "unknown")
        XCTAssertEqual(ConversionAnalytics.status(nil), "unknown")
    }
}
