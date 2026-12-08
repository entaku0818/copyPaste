import XCTest
@testable import ClipKit

final class FeatureMeasurementTests: XCTestCase {
    private var directory: URL!
    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: directory) }

    func testDefaultOffFullAccessAndUnavailableFailClosed() {
        let c = KeyboardUsageCounter(directory: directory)
        XCTAssertEqual(c.enqueue(.relatedTab, source: .app), .disabled)
        XCTAssertTrue(c.setEnabled(true))
        XCTAssertEqual(c.enqueue(.relatedTab, source: .keyboard, hasFullAccess: false), .fullAccessDenied)
        XCTAssertEqual(c.flushFeatureEvents { _, _, _ in XCTFail("No pending event"); return true }.accepted, 0)
        XCTAssertEqual(KeyboardUsageCounter(directory: nil).enqueue(.relatedTab, source: .app), .unavailable)
        XCTAssertTrue(KeyboardUsageCounter(directory: nil).flushFeatureEvents { _, _, _ in XCTFail(); return true }.unavailable)
    }

    func testLegacyConsentMigratesOffAndRequiresNewConsent() throws {
        try Data(#"{"schema_version":1,"consent":true,"count":3}"#.utf8).write(to: directory.appendingPathComponent("keyboard-usage.json"))
        let c = KeyboardUsageCounter(directory: directory)
        XCTAssertFalse(c.isEnabled)
        XCTAssertEqual(c.enqueue(.relatedTab, source: .app), .disabled)
        c.flush { _ in XCTFail("Legacy count discarded with expanded-scope migration") }
        XCTAssertTrue(c.setEnabled(true))
        XCTAssertEqual(c.enqueue(.relatedTab, source: .app), .queued)
        XCTAssertEqual(c.flushFeatureEvents { _, _, _ in true }.accepted, 1)
    }

    func testResultDedupWithinMinuteAndTypedPayloadOnly() throws {
        var date = Date(timeIntervalSince1970: 60_000)
        let c = KeyboardUsageCounter(directory: directory, now: { date })
        XCTAssertTrue(c.setEnabled(true))
        let event = FeatureMeasurementEvent.relatedResults(bucket: .twoToFive, outcome: .success)
        XCTAssertEqual(c.enqueue(event, source: .keyboard), .queued)
        XCTAssertEqual(c.enqueue(event, source: .keyboard), .suppressed)
        date.addTimeInterval(60)
        XCTAssertEqual(c.enqueue(event, source: .keyboard), .queued)
        var payloads: [[String: String]] = []
        let result = c.flushFeatureEvents { event, source, age in
            var params = event.analyticsParameters
            params["source"] = source.rawValue
            params["queue_age_bucket"] = age.rawValue
            payloads.append(params)
            return true
        }
        XCTAssertEqual(result.accepted, 2)
        XCTAssertEqual(payloads.first, ["result_bucket": "twoToFive", "outcome": "success", "source": "keyboard", "queue_age_bucket": "underHour"])
        XCTAssertEqual(c.flushFeatureEvents { _, _, _ in XCTFail("Already claimed"); return true }.accepted, 0)
    }

    func testFalseSDKAcceptanceRetriesAtMostThreeTimesAndRevocationClearsQueue() {
        let c = KeyboardUsageCounter(directory: directory)
        XCTAssertTrue(c.setEnabled(true))
        XCTAssertEqual(c.enqueue(.relatedImage(.readFailed), source: .keyboard), .queued)
        for _ in 0..<2 { XCTAssertEqual(c.flushFeatureEvents { _, _, _ in false }.retained, 1) }
        XCTAssertEqual(c.flushFeatureEvents { _, _, _ in false }.discarded, 1)
        XCTAssertEqual(c.flushFeatureEvents { _, _, _ in XCTFail("Retry budget exhausted"); return false }.retained, 0)
        XCTAssertEqual(c.enqueue(.relatedTab, source: .keyboard), .queued)
        XCTAssertTrue(c.setEnabled(false))
        c.flushFeatureEvents { _, _, _ in XCTFail("Revoked"); return true }
        XCTAssertTrue(c.setEnabled(true))
        c.flushFeatureEvents { _, _, _ in XCTFail("Old queue gone"); return true }
    }

    func testQueueIsBoundedAndOldEventsExpire() {
        var date = Date(timeIntervalSince1970: 100_000)
        let c = KeyboardUsageCounter(directory: directory, now: { date })
        XCTAssertTrue(c.setEnabled(true))
        for _ in 0..<120 { XCTAssertEqual(c.enqueue(.relatedTab, source: .app), .queued) }
        XCTAssertEqual(c.flushFeatureEvents { _, _, _ in true }.accepted, 100)
        XCTAssertEqual(c.enqueue(.relatedTab, source: .app), .queued)
        date.addTimeInterval(8 * 24 * 60 * 60)
        let result = c.flushFeatureEvents { _, _, _ in XCTFail("Expired"); return true }
        XCTAssertEqual(result.discarded, 1)
    }

    func testNegativeQueueMinuteFailsClosedWithoutOverflow() throws {
        let c = KeyboardUsageCounter(directory: directory)
        XCTAssertTrue(c.setEnabled(true))
        c.enqueue(.relatedTab, source: .app)
        let url = directory.appendingPathComponent("keyboard-usage.json")
        let data = try Data(contentsOf: url)
        var payload = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var records = try XCTUnwrap(payload["featureQueue"] as? [[String: Any]])
        records[0]["minute"] = Int.min
        payload["featureQueue"] = records
        try JSONSerialization.data(withJSONObject: payload).write(to: url)
        XCTAssertFalse(c.isEnabled)
        c.flushFeatureEvents { _, _, _ in XCTFail("Invalid state must fail closed"); return true }
    }

    func testDedupIsNamespacedAndResetOnNewConsent() throws {
        let other = directory.appendingPathComponent("other")
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        let a = KeyboardUsageCounter(directory: directory)
        let b = KeyboardUsageCounter(directory: other)
        XCTAssertTrue(a.setEnabled(true))
        XCTAssertTrue(b.setEnabled(true))
        let event = FeatureMeasurementEvent.relatedResults(bucket: .none, outcome: .success)
        XCTAssertEqual(a.enqueue(event, source: .app), .queued)
        XCTAssertEqual(b.enqueue(event, source: .app), .queued)
        XCTAssertEqual(a.enqueue(event, source: .app), .suppressed)
        XCTAssertTrue(a.setEnabled(false))
        XCTAssertTrue(a.setEnabled(true))
        XCTAssertEqual(a.enqueue(event, source: .app), .queued)
        XCTAssertEqual(b.enqueue(event, source: .app), .suppressed)
    }

    func testConcurrentDrainsCannotDuplicateAcceptedEvents() {
        let c = KeyboardUsageCounter(directory: directory)
        XCTAssertTrue(c.setEnabled(true))
        for _ in 0..<50 { c.enqueue(.relatedTab, source: .keyboard) }
        let lock = NSLock()
        var accepted = 0
        DispatchQueue.concurrentPerform(iterations: 10) { _ in
            KeyboardUsageCounter(directory: directory).flushFeatureEvents { _, _, _ in
                lock.lock(); accepted += 1; lock.unlock()
                return true
            }
        }
        XCTAssertEqual(accepted, 50)
    }

    func testRevocationWaitsForInFlightCallbackThenDropsRemainingPendingData() {
        let c = KeyboardUsageCounter(directory: directory)
        XCTAssertTrue(c.setEnabled(true))
        c.enqueue(.relatedTab, source: .app)
        let entered = DispatchSemaphore(value: 0)
        let finish = DispatchSemaphore(value: 0)
        let revoked = expectation(description: "revoked")
        DispatchQueue.global().async {
            c.flushFeatureEvents { _, _, _ in entered.signal(); finish.wait(); return true }
        }
        XCTAssertEqual(entered.wait(timeout: .now() + 3), .success)
        DispatchQueue.global().async { XCTAssertTrue(c.setEnabled(false)); revoked.fulfill() }
        finish.signal()
        wait(for: [revoked], timeout: 3)
        XCTAssertFalse(c.isEnabled)
        c.flushFeatureEvents { _, _, _ in XCTFail("Revoked"); return true }
    }
}
