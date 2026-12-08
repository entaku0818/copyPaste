import Foundation

/// Closed, content-free vocabulary. No strings, identifiers, or user content are accepted.
enum FeatureMeasurementEvent: Codable, Equatable {
    enum CategoryAction: String, Codable { case added, edited, reordered, deleted }
    enum ClassificationMode: String, Codable { case manual, automatic, unclassified }
    enum CategoryLevel: String, Codable { case root, subcategory }
    enum Outcome: String, Codable {
        case success, failure, denied, unavailable, noContext, loadFailed, invalid, readFailed, requested
    }
    enum ResultBucket: String, Codable {
        case none, one, twoToFive, sixOrMore
        init(count: Int) {
            switch count { case ...0: self = .none; case 1: self = .one; case 2...5: self = .twoToFive; default: self = .sixOrMore }
        }
    }
    enum URLAction: String, Codable { case selected, insertRequested }
    case category(action: CategoryAction, level: CategoryLevel = .root, outcome: Outcome)
    case classification(mode: ClassificationMode, outcome: Outcome)
    case automaticClassification(classified: ResultBucket, unclassified: ResultBucket)
    case relatedTab
    case relatedResults(bucket: ResultBucket, outcome: Outcome)
    case relatedURL(action: URLAction, outcome: Outcome)
    case relatedImage(Outcome)
    case historyLoadFailed

    var analyticsName: String {
        switch self {
        case .category: return "content_category_action"
        case .classification: return "content_classification"
        case .automaticClassification: return "content_auto_classification"
        case .relatedTab: return "related_tab_viewed"
        case .relatedResults: return "related_results"
        case .relatedURL: return "related_url_action"
        case .relatedImage: return "related_image_copy"
        case .historyLoadFailed: return "keyboard_history_load_failed"
        }
    }

    /// Fixed enum-derived values only. Queue occurrence time is deliberately omitted.
    var analyticsParameters: [String: String] {
        switch self {
        case let .category(action, level, outcome): return ["action": action.rawValue, "level": level.rawValue, "outcome": outcome.rawValue]
        case let .classification(mode, outcome): return ["mode": mode.rawValue, "outcome": outcome.rawValue]
        case let .automaticClassification(classified, unclassified): return ["classified_bucket": classified.rawValue, "unclassified_bucket": unclassified.rawValue]
        case .relatedTab: return [:]
        case let .relatedResults(bucket, outcome): return ["result_bucket": bucket.rawValue, "outcome": outcome.rawValue]
        case let .relatedURL(action, outcome): return ["action": action.rawValue, "outcome": outcome.rawValue]
        case let .relatedImage(outcome): return ["outcome": outcome.rawValue]
        case .historyLoadFailed: return ["outcome": Outcome.loadFailed.rawValue]
        }
    }
}

enum FeatureMeasurementSource: String, Codable { case app, keyboard }
enum FeatureEnqueueResult: String { case queued, suppressed, disabled, fullAccessDenied, unavailable }
struct FeatureFlushResult: Equatable {
    var accepted = 0
    var retained = 0
    var discarded = 0
    var unavailable = false
}

/// Age at upload is a coarse delay bucket, not the occurrence timestamp.
enum FeatureQueueAgeBucket: String {
    case sameMinute, underHour, underDay, older
    init(minutes: Int) {
        switch minutes { case ...0: self = .sameMinute; case 1..<60: self = .underHour; case 60..<1440: self = .underDay; default: self = .older }
    }
}
