import Foundation

/// One visible activation of the related-candidate UI. The interface accepts only
/// closed measurement enums and bucketed counts, never input text or item IDs.
final class KeyboardFeatureMeasurementSession {
    typealias Emit = (FeatureMeasurementEvent) -> FeatureEnqueueResult
    private let emit: Emit
    private var resultFingerprints: Set<String> = []
    private(set) var lastQueueStatus: FeatureEnqueueResult?

    init(emit: @escaping Emit) { self.emit = emit }

    func activate() {
        resultFingerprints.removeAll(keepingCapacity: true)
        action(.relatedTab)
    }

    func results(count: Int, outcome: FeatureMeasurementEvent.Outcome) {
        let bucket = FeatureMeasurementEvent.ResultBucket(count: count)
        // Both components are closed enum values. The set is bounded by the
        // enum cases rather than by the number of text/selection callbacks.
        let fingerprint = bucket.rawValue + ":" + outcome.rawValue
        guard resultFingerprints.insert(fingerprint).inserted else {
            lastQueueStatus = .suppressed
            return
        }
        action(.relatedResults(bucket: bucket, outcome: outcome))
    }

    func action(_ event: FeatureMeasurementEvent) {
        lastQueueStatus = emit(event)
    }
}
