import XCTest
@testable import ClipKit

final class FeatureMeasurementAnalyticsTests: XCTestCase {
    func testAppCallsiteUsesOnlyFixedParametersAndOneSDKInvocation() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let counter = KeyboardUsageCounter(directory: directory)
        XCTAssertTrue(counter.setEnabled(true))
        var calls: [(String, [String: String])] = []
        let client = FeatureMeasurementAnalytics(counter: counter, collectionAllowed: { true }, sdkReady: { true }) {
            calls.append(($0, $1)); return true
        }
        client.recordApp(.category(action: .added, level: .subcategory, outcome: .success))
        client.flush()
        XCTAssertEqual(calls.count, 1)
        XCTAssertEqual(calls.first?.0, "content_category_action")
        XCTAssertEqual(calls.first?.1, ["action": "added", "level": "subcategory", "outcome": "success", "source": "app", "schema_version": "2", "queue_age_bucket": "sameMinute"])
    }

    func testSDKNotReadyRetainsQueueAndCollectionStopPurgesIt() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let counter = KeyboardUsageCounter(directory: directory)
        XCTAssertTrue(counter.setEnabled(true))
        counter.enqueue(.relatedImage(.success), source: .keyboard)
        var ready = false
        var allowed = true
        var received = 0
        let client = FeatureMeasurementAnalytics(counter: counter, collectionAllowed: { allowed }, sdkReady: { ready }) { _, _ in received += 1; return true }
        XCTAssertTrue(client.flush().unavailable)
        ready = true
        XCTAssertEqual(client.flush().accepted, 1)
        XCTAssertEqual(received, 1)
        counter.enqueue(.relatedTab, source: .keyboard)
        allowed = false
        client.flush()
        XCTAssertFalse(counter.isEnabled)
        allowed = true
        counter.setEnabled(true)
        XCTAssertEqual(client.flush().accepted, 0)
        XCTAssertEqual(received, 1)
    }

    func testCollectionConfigurationAndPayloadContractForEveryEventFamily() {
        XCTAssertTrue(FeatureMeasurementAnalytics.collectionIsConfigured([:]))
        XCTAssertFalse(FeatureMeasurementAnalytics.collectionIsConfigured(["FIREBASE_ANALYTICS_COLLECTION_ENABLED": false]))
        XCTAssertFalse(FeatureMeasurementAnalytics.collectionIsConfigured(["FIREBASE_ANALYTICS_COLLECTION_DEACTIVATED": true]))
        let events: [FeatureMeasurementEvent] = [
            .category(action: .edited, outcome: .failure), .classification(mode: .manual, outcome: .success),
            .automaticClassification(classified: .one, unclassified: .none), .relatedTab,
            .relatedResults(bucket: .none, outcome: .noContext), .relatedURL(action: .insertRequested, outcome: .requested),
            .relatedImage(.denied), .historyLoadFailed
        ]
        let allowed = Set(["action", "level", "mode", "outcome", "classified_bucket", "unclassified_bucket", "result_bucket", "source", "schema_version", "queue_age_bucket"])
        for event in events {
            let payload = FeatureMeasurementAnalytics.parameters(event, source: .keyboard, age: .older)
            XCTAssertTrue(Set(payload.keys).isSubset(of: allowed))
            XCTAssertFalse(payload.values.contains { $0.contains("http") || UUID(uuidString: $0) != nil })
            XCTAssertFalse(event.analyticsName.contains("paste_success"))
        }
    }
}
