import XCTest
@testable import ClipKit

final class KeyboardFeatureMeasurementSessionTests: XCTestCase {
    func testExplicitActivationAndRepeatedInputCallbacksEmitOneImpressionPerBucket() {
        var events: [FeatureMeasurementEvent] = []
        let session = KeyboardFeatureMeasurementSession { events.append($0); return .queued }
        session.activate()
        for count in [2, 3, 4, 5, 2] { session.results(count: count, outcome: .success) }
        session.results(count: 0, outcome: .success)
        session.results(count: 0, outcome: .success)
        session.results(count: 0, outcome: .noContext)
        session.results(count: 0, outcome: .noContext)
        XCTAssertEqual(events, [
            .relatedTab,
            .relatedResults(bucket: .twoToFive, outcome: .success),
            .relatedResults(bucket: .none, outcome: .success),
            .relatedResults(bucket: .none, outcome: .noContext)
        ])
        XCTAssertEqual(session.lastQueueStatus, .suppressed)
        session.activate()
        session.results(count: 3, outcome: .success)
        XCTAssertEqual(Array(events.suffix(2)), [.relatedTab, .relatedResults(bucket: .twoToFive, outcome: .success)])
    }

    func testURLSelectionAndVoidInsertionAreRequestsNotHostSuccess() {
        var events: [FeatureMeasurementEvent] = []
        let session = KeyboardFeatureMeasurementSession { events.append($0); return .queued }
        session.action(.relatedURL(action: .selected, outcome: .requested))
        session.action(.relatedURL(action: .insertRequested, outcome: .requested))
        XCTAssertEqual(events.map(\.analyticsName), ["related_url_action", "related_url_action"])
        XCTAssertEqual(events.map(\.analyticsParameters), [
            ["action": "selected", "outcome": "requested"],
            ["action": "insertRequested", "outcome": "requested"]
        ])
        XCTAssertFalse(events.contains { $0.analyticsParameters["outcome"] == "success" })
        XCTAssertFalse(events.contains { $0.analyticsName.contains("paste") })
    }

    func testImageCopyOutcomesAndLoadFailuresStayDistinct() {
        var events: [FeatureMeasurementEvent] = []
        let session = KeyboardFeatureMeasurementSession { events.append($0); return .queued }
        for outcome: FeatureMeasurementEvent.Outcome in [.success, .denied, .failure, .invalid, .readFailed] {
            session.action(.relatedImage(outcome))
        }
        session.results(count: 0, outcome: .loadFailed)
        session.action(.historyLoadFailed)
        XCTAssertEqual(events.prefix(5).map(\.analyticsName), Array(repeating: "related_image_copy", count: 5))
        XCTAssertEqual(events.prefix(5).map { $0.analyticsParameters["outcome"] }, ["success", "denied", "failure", "invalid", "readFailed"])
        XCTAssertEqual(Array(events.suffix(2)), [.relatedResults(bucket: .none, outcome: .loadFailed), .historyLoadFailed])
        XCTAssertFalse(events.contains { $0.analyticsName == "host_paste_success" })
    }

    func testDisabledFullAccessDeniedAndUnavailableRemainLocalQueueOutcomes() {
        for result in [FeatureEnqueueResult.disabled, .fullAccessDenied, .unavailable, .queued] {
            var attempts: [FeatureMeasurementEvent] = []
            let session = KeyboardFeatureMeasurementSession { attempts.append($0); return result }
            session.activate()
            XCTAssertEqual(session.lastQueueStatus, result)
            XCTAssertEqual(attempts, [.relatedTab])
            // Session reports the queue's actual decision; it cannot upgrade a
            // disabled/unavailable decision into a sent or successful event.
            session.results(count: 1, outcome: .success)
            XCTAssertEqual(session.lastQueueStatus, result)
            session.results(count: 1, outcome: .success)
            XCTAssertEqual(session.lastQueueStatus, .suppressed)
            XCTAssertEqual(attempts.count, 2)
        }
    }
}
