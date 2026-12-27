import Foundation
import Darwin

/// Content-free, opt-in diagnostics shared with the keyboard. Never accepts user text.
/// A locked transaction owns consent + pending diagnostics; no user content or IDs.
/// The occurrence minute stays local and only a coarse queue-age bucket is uploaded.
final class KeyboardUsageCounter: @unchecked Sendable {
    static let shared = KeyboardUsageCounter(directory: FileManager.default
        .containerURL(forSecurityApplicationGroupIdentifier: SharedConstants.appGroupID))
    private static let processLock = NSLock()
    private let directory: URL?
    private let limit = 10_000
    private let now: () -> Date
    private static var featureWindows: [String: Int] = [:]
    private struct FeatureRecord: Codable {
        var event: FeatureMeasurementEvent
        var source: FeatureMeasurementSource
        var minute: Int
        var attempts: Int = 0
    }
    private struct State: Codable {
        var schema_version = 2
        var consent = false
        var count = 0
        var featureQueue: [FeatureRecord] = []
        // Local-only evidence. Reset together with consent on opt-out or re-consent.
        var lastAction: Date?
        var observedDays: [Int: Bool] = [:]
        enum CodingKeys: String, CodingKey { case schema_version, consent, count, featureQueue, lastAction, observedDays }
        init(consent: Bool = false) { self.consent = consent }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            schema_version = try c.decode(Int.self, forKey: .schema_version)
            consent = try c.decode(Bool.self, forKey: .consent)
            count = try c.decode(Int.self, forKey: .count)
            lastAction = try c.decodeIfPresent(Date.self, forKey: .lastAction)
            observedDays = try c.decodeIfPresent([Int: Bool].self, forKey: .observedDays) ?? [:]
            featureQueue = try c.decodeIfPresent([FeatureRecord].self, forKey: .featureQueue) ?? []
        }
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(schema_version, forKey: .schema_version)
            try c.encode(consent, forKey: .consent)
            try c.encode(count, forKey: .count)
            try c.encodeIfPresent(lastAction, forKey: .lastAction)
            if !observedDays.isEmpty { try c.encode(observedDays, forKey: .observedDays) }
            if !featureQueue.isEmpty { try c.encode(featureQueue, forKey: .featureQueue) }
        }
    }

    init(directory: URL?, now: @escaping () -> Date = Date.init) {
        self.directory = directory
        self.now = now
    }

    var isEnabled: Bool { transaction { $0.consent } ?? false }

    @discardableResult
    func setEnabled(_ enabled: Bool) -> Bool {
        transaction { state in
            // Re-consenting starts a new batch. Revocation discards all pending use.
            state = State(consent: enabled)
            clearFeatureWindows()
            return true
        } ?? false
    }

    func recordInsertRequested(hasFullAccess: Bool) {
        recordAction(hasFullAccess: hasFullAccess, snippet: true)
    }

    /// No input kind, host, or payload. Only the existing snippet counter is incremented.
    func recordAction(hasFullAccess: Bool, snippet: Bool = false) {
        guard hasFullAccess else { return }
        _ = transaction(nonblocking: true) { state in
            guard state.consent else { return }
            if snippet { state.count = min(state.count + 1, limit) }
            state.lastAction = now()
        }
    }

    /// Called by the main app only. Freeze the signal at first foreground, never backfill
    /// it with an action on a return day. A missing signal cannot establish non-use.
    func usageSnapshot(day: Int, date: Date) -> [Int: String] {
        transaction { state -> [Int: String] in
            guard state.consent else { return [:] }
            if let action = state.lastAction, !(0..<604800).contains(date.timeIntervalSince(action)) {
                state.lastAction = nil
            }
            state.observedDays = state.observedDays.filter { (day - 7...day).contains($0.key) }
            if state.observedDays[day] == nil {
                state.observedDays[day] = state.lastAction != nil
            }
            return state.observedDays.mapValues { $0 ? "observed" : "no_signal" }
        } ?? [:]
    }

    /// A newer action can obscure earlier activity. Never treat a missing match as non-use.
    func trialUse(start: Date, end: Date, at date: Date) -> String {
        transaction { state in
            guard state.consent, let action = state.lastAction,
                  (0..<604800).contains(date.timeIntervalSince(action)),
                  action >= start, action < end else { return "unknown" }
            return "observed"
        } ?? "unknown"
    }

    /// Claims before emitting: at-most-once best effort, with possible crash loss.
    /// Keep emit inside the lock so revocation cannot race an in-flight local flush.
    func flush(_ emit: (Int) -> Void) {
        _ = transaction { state in
            guard state.consent, state.count > 0 else { return }
            let count = state.count
            state.count = 0
            // Persist the claim BEFORE calling Analytics (which has no delivery ack).
            guard write(state) else { return }
            emit(count)
        }
    }

    /// Bounded local queue, sharing the same locked consent record as legacy counts.
    /// Input text and identifiers cannot enter this API. Full Access gates keyboard writes.
    @discardableResult
    func enqueue(_ event: FeatureMeasurementEvent, source: FeatureMeasurementSource,
                 hasFullAccess: Bool = true) -> FeatureEnqueueResult {
        guard source != .keyboard || hasFullAccess else { return .fullAccessDenied }
        return transaction(nonblocking: source == .keyboard) { state in
            guard state.consent else { return .disabled }
            let minute = Int(now().timeIntervalSince1970 / 60)
            state.featureQueue.removeAll { minute - $0.minute > 7 * 24 * 60 || $0.minute > minute }
            let deduplicated: Bool
            switch event { case .relatedResults, .automaticClassification: deduplicated = true; default: deduplicated = false }
            if deduplicated {
                let key = (directory?.path ?? "") + "|" + source.rawValue + event.analyticsName + event.analyticsParameters.sorted { $0.key < $1.key }.map { $0.key + $0.value }.joined()
                if Self.featureWindows[key] == minute { return .suppressed }
                Self.featureWindows = Self.featureWindows.filter { $0.value == minute }
                Self.featureWindows[key] = minute
            }
            if state.featureQueue.count >= 100 { state.featureQueue.removeFirst() }
            state.featureQueue.append(.init(event: event, source: source, minute: minute))
            return .queued
        } ?? .unavailable
    }

    /// true means SDK-call acceptance only, never network delivery or host insertion success.
    /// Claim is persisted before SDK invocation: crash loss is possible, duplicates are not retried
    /// after acceptance. A false callback retries up to three flushes, within seven days.
    /// Lock stays held through the callback so consent revocation cannot race the local send.
    /// The callback must not recursively call this counter.
    @discardableResult
    func flushFeatureEvents(_ emit: (FeatureMeasurementEvent, FeatureMeasurementSource, FeatureQueueAgeBucket) -> Bool) -> FeatureFlushResult {
        transaction { state in
            var result = FeatureFlushResult()
            guard state.consent else { return result }
            let minute = Int(now().timeIntervalSince1970 / 60)
            let before = state.featureQueue.count
            state.featureQueue.removeAll { minute - $0.minute > 7 * 24 * 60 || $0.minute > minute || $0.attempts >= 3 }
            result.discarded = before - state.featureQueue.count
            let batch = state.featureQueue
            state.featureQueue = []
            guard write(state) else { result.unavailable = true; return result }
            for var record in batch {
                if emit(record.event, record.source, FeatureQueueAgeBucket(minutes: minute - record.minute)) {
                    result.accepted += 1
                } else {
                    record.attempts += 1
                    if record.attempts < 3 { state.featureQueue.append(record) }
                    else { result.discarded += 1 }
                }
            }
            result.retained = state.featureQueue.count
            return result
        } ?? FeatureFlushResult(unavailable: true)
    }

    private func clearFeatureWindows() {
        guard let directory else { return }
        let prefix = directory.path + "|"
        Self.featureWindows = Self.featureWindows.filter { !$0.key.hasPrefix(prefix) }
    }

    private func transaction<T>(nonblocking: Bool = false, _ body: (inout State) -> T) -> T? {
        guard let directory else { return nil }
        Self.processLock.lock()
        defer { Self.processLock.unlock() }
        let lockURL = directory.appendingPathComponent("keyboard-usage.lock")
        let fd = open(lockURL.path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        // Do not delay insertion if another process is busy. Losing diagnostics is OK.
        guard flock(fd, LOCK_EX | (nonblocking ? LOCK_NB : 0)) == 0 else { return nil }
        defer { flock(fd, LOCK_UN) }
        let url = directory.appendingPathComponent("keyboard-usage.json")
        var state = State()
        if FileManager.default.fileExists(atPath: url.path) {
            // Corrupt or unknown state must fail closed, including its consent.
            guard let data = try? Data(contentsOf: url), data.count < 64 * 1024,
                  let saved = try? JSONDecoder().decode(State.self, from: data),
                  (1...2).contains(saved.schema_version), (0...limit).contains(saved.count),
                  saved.observedDays.count <= 8,
                  saved.featureQueue.count <= 100, saved.featureQueue.allSatisfy({ (0...3).contains($0.attempts) && $0.minute >= 0 }) else {
                _ = write(state)
                return nil
            }
            // Expanded feature diagnostics require fresh consent: legacy opt-in covered
            // snippet counts only. Migration discards diagnostics, never clipboard content.
            if saved.schema_version == 1 {
                clearFeatureWindows()
                state = State()
            } else { state = saved }
        }
        let result = body(&state)
        guard write(state) else { return nil }
        return result
    }

    private func write(_ state: State) -> Bool {
        guard let directory, let data = try? JSONEncoder().encode(state) else { return false }
        do {
            try data.write(to: directory.appendingPathComponent("keyboard-usage.json"),
                           options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            return true
        } catch { return false }
    }
}
