import XCTest
@testable import ClipKit

final class KeyboardUsageCounterTests: XCTestCase {
    private var directory: URL!
    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: directory) }

    func testDefaultOffAndNoFullAccessNeverEmit() {
        let c = KeyboardUsageCounter(directory: directory)
        XCTAssertFalse(c.isEnabled)
        c.recordInsertRequested(hasFullAccess: true)
        c.flush { _ in XCTFail("No consent") }
        XCTAssertTrue(c.setEnabled(true))
        c.recordInsertRequested(hasFullAccess: false)
        c.flush { _ in XCTFail("No full access") }
    }

    func testTwoInstancesShareBatchClaimOnceAndPayloadHasNoContent() throws {
        let app = KeyboardUsageCounter(directory: directory)
        let keyboard = KeyboardUsageCounter(directory: directory)
        XCTAssertTrue(app.setEnabled(true))
        for _ in 0..<3 { keyboard.recordInsertRequested(hasFullAccess: true) }
        var received: [Int] = []
        app.flush { received.append($0) }
        keyboard.flush { received.append($0) }
        XCTAssertEqual(received, [3])
        let data = try Data(contentsOf: directory.appendingPathComponent("keyboard-usage.json"))
        let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(payload.keys), ["schema_version", "consent", "count", "lastAction"])
        XCTAssertEqual(payload["count"] as? Int, 0)
    }

    func testRevocationClearsPendingAndReconsentStartsEmpty() {
        let c = KeyboardUsageCounter(directory: directory)
        XCTAssertTrue(c.setEnabled(true))
        c.recordInsertRequested(hasFullAccess: true)
        XCTAssertTrue(c.setEnabled(false))
        c.flush { _ in XCTFail("Revoked consent") }
        XCTAssertTrue(c.setEnabled(true))
        c.flush { _ in XCTFail("Old batch must be gone") }
    }

    func testCorruptAndUnknownSchemaFailClosed() throws {
        let c = KeyboardUsageCounter(directory: directory)
        for data in [Data("broken".utf8), Data(#"{"schema_version":3,"consent":true,"count":3}"#.utf8)] {
            try data.write(to: directory.appendingPathComponent("keyboard-usage.json"))
            c.recordInsertRequested(hasFullAccess: true)
            XCTAssertFalse(c.isEnabled)
            c.flush { _ in XCTFail("Corrupt consent must fail closed") }
        }
    }

    func testConcurrentRecordingAndDrainingDoNotDuplicateOrLoseAcceptedCounts() {
        let c = KeyboardUsageCounter(directory: directory)
        XCTAssertTrue(c.setEnabled(true))
        DispatchQueue.concurrentPerform(iterations: 100) { _ in
            KeyboardUsageCounter(directory: directory).recordInsertRequested(hasFullAccess: true)
        }
        var count = 0
        c.flush { count += $0 }
        c.flush { count += $0 }
        XCTAssertEqual(count, 100)
    }

    func testOverflowCappedAndUnavailableContainerDoesNotEmit() throws {
        try Data(#"{"schema_version":2,"consent":true,"count":10000}"#.utf8)
            .write(to: directory.appendingPathComponent("keyboard-usage.json"))
        let c = KeyboardUsageCounter(directory: directory)
        c.recordInsertRequested(hasFullAccess: true)
        c.flush { XCTAssertEqual($0, 10000) }
        let unavailable = KeyboardUsageCounter(directory: nil)
        XCTAssertFalse(unavailable.setEnabled(true))
        unavailable.recordInsertRequested(hasFullAccess: true)
        unavailable.flush { _ in XCTFail("Unavailable container") }
    }
}
