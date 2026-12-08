import Foundation
import FirebaseCore
import FirebaseAnalytics

/// Main-app bridge only. The keyboard shares the typed queue, never this Firebase adapter.
struct FeatureMeasurementAnalytics {
    let counter: KeyboardUsageCounter
    var collectionAllowed: () -> Bool
    var sdkReady: () -> Bool
    var emit: (String, [String: String]) -> Bool

    static let live = FeatureMeasurementAnalytics(
        counter: .shared,
        collectionAllowed: {
            collectionIsConfigured(Bundle.main.infoDictionary ?? [:])
        },
        sdkReady: { FirebaseApp.app() != nil },
        emit: { name, parameters in
            Analytics.logEvent(name, parameters: parameters)
            return true // SDK invocation only; Firebase exposes no per-event delivery acknowledgement.
        }
    )

    static func collectionIsConfigured(_ info: [String: Any]) -> Bool {
        info["FIREBASE_ANALYTICS_COLLECTION_DEACTIVATED"] as? Bool != true
            && info["FIREBASE_ANALYTICS_COLLECTION_ENABLED"] as? Bool != false
    }

    func recordApp(_ event: FeatureMeasurementEvent) {
        guard collectionAllowed() else {
            _ = counter.setEnabled(false)
            return
        }
        _ = counter.enqueue(event, source: .app)
        _ = flush()
    }

    @discardableResult
    func flush() -> FeatureFlushResult {
        guard collectionAllowed() else {
            _ = counter.setEnabled(false) // Collection stop discards unsent diagnostics.
            return FeatureFlushResult()
        }
        guard sdkReady() else { return FeatureFlushResult(unavailable: true) }
        return counter.flushFeatureEvents { event, source, age in
            // Do not query the counter inside this callback: its consent lock is held.
            emit(event.analyticsName, Self.parameters(event, source: source, age: age))
        }
    }

    static func parameters(_ event: FeatureMeasurementEvent, source: FeatureMeasurementSource,
                           age: FeatureQueueAgeBucket) -> [String: String] {
        var parameters = event.analyticsParameters
        parameters["source"] = source.rawValue
        parameters["schema_version"] = "2"
        parameters["queue_age_bucket"] = age.rawValue
        return parameters
    }
}
