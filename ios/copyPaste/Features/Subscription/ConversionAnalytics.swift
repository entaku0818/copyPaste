import Foundation
import FirebaseAnalytics
import RevenueCat

/// Only aggregate values enter this recorder. Day boundaries match the GA property (JST).
final class ConversionAnalytics: @unchecked Sendable {
    static let shared = ConversionAnalytics(defaults: .standard, keyboard: .shared) { name, fields in
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        Analytics.logEvent(name, parameters: fields)
    }

    enum Limit: String, CaseIterable {
        case history, age_limit, favorite, snippet
        var field: String { "ck_\(rawValue)_days" }
    }

    private let lock = NSLock()
    private let defaults: UserDefaults
    private let keyboard: KeyboardUsageCounter?
    private let emit: (String, [String: String]) -> Void
    private let prefix = "clipkit.conversion."
    private var history: Int?
    private var favorites: Int?
    private var snippets: Int?
    private var oldest: Date?
    private var access = "unknown"
    private var trial: TrialObservation? {
        didSet {
            if let trial, let data = try? JSONEncoder().encode(trial) {
                defaults.set(data, forKey: prefix + "trial")
            } else {
                defaults.removeObject(forKey: prefix + "trial")
            }
        }
    }
    private var freeRules = false
    private var active = false

    init(defaults: UserDefaults, keyboard: KeyboardUsageCounter? = nil, emit: @escaping (String, [String: String]) -> Void) {
        self.defaults = defaults
        self.keyboard = keyboard
        self.emit = emit
        if let data = defaults.data(forKey: prefix + "trial") {
            trial = try? JSONDecoder().decode(TrialObservation.self, from: data)
        }
    }

    private func day(_ date: Date) -> Int {
        Int((date.timeIntervalSince1970 + 9 * 3600) / 86400)
    }

    func launch(now: Date = Date()) {
        lock.withLock {
            if defaults.object(forKey: prefix + "initialized") == nil {
                if defaults.integer(forKey: "clipkit.launchCount") == 0,
                   !defaults.bool(forKey: "hasCompletedOnboarding"),
                   defaults.integer(forKey: "clipkit.captureCount") == 0 {
                    defaults.set(day(now), forKey: prefix + "first")
                }
                defaults.set(true, forKey: prefix + "initialized")
            }
        }
    }

    func foreground(now: Date = Date()) {
        lock.withLock {
            active = true
            let today = day(now)
            var days = activeDays(today)
            if !days.contains(today) {
                days.append(today)
                defaults.set(days, forKey: prefix + "days")
                if access != "unknown" { emitAccess(now) }
                for limit in Limit.allCases {
                    if let first = firstDay(limit), first < today {
                        emit("free_limit_return", fields(today).merging(["ck_limit": limit.rawValue]) { _, new in new })
                    }
                }
            }
            observe(now)

        }
    }

    func background() {
        lock.withLock { active = false }
    }

    private func activeDays(_ today: Int) -> [Int] {
        (defaults.array(forKey: prefix + "days") as? [Int] ?? []).filter { (0..<7).contains(today - $0) }
    }

    static func status(_ info: CustomerInfo?) -> String {
        guard let info else { return "unknown" }
        guard let pro = info.entitlements["pro"], pro.isActive else { return "free" }
        guard pro.store == .appStore, !pro.isSandbox, pro.ownershipType == .purchased else { return "unknown" }
        switch pro.periodType {
        case .trial: return "trial"
        case .normal, .intro: return "paid"
        default: return "unknown"
        }
    }

    func updateAccess(_ value: String, original: Date? = nil, end: Date? = nil,
                      purchase: Date? = nil, now: Date = Date()) {
        lock.withLock {
            let changed = access != value
            access = value
            if let previous = trial, now.timeIntervalSince(previous.end) > 30 * 86400 {
                trial = nil
            }
            if value == "trial", let original, let end, original <= now, now < end,
               trial?.original != original || trial?.end != end {
                trial = TrialObservation(original: original, end: end)
                emit("trial_observed", fields(day(now)))
            } else if value == "paid", trial?.follow(original: original, purchase: purchase, now: now) == true {
                var params = fields(day(now))
                if let trial {
                    params["ck_trial_actions"] = trial.actions
                    params["ck_keyboard_use"] = keyboard?.trialUse(start: trial.original, end: trial.end, at: now)
                }
                emit("trial_paid_observed", params)
            }
            guard changed else { return }
            observe(now)
            if active { emitAccess(now) }
        }
    }

    private func emitAccess(_ now: Date) {
        var params = fields(day(now))
        if access == "trial", let trial, trial.original <= now, now < trial.end, !trial.followed {
            params["ck_keyboard_use"] = keyboard?.trialUse(start: trial.original, end: trial.end, at: now)
        } else if access == "trial" {
            params["ck_access"] = "unknown"
        }
        emit("pro_access_observed", params)
    }

    func invalidate(history failedHistory: Bool) {
        lock.withLock {
            if failedHistory {
                history = nil
                favorites = nil
                oldest = nil
            } else {
                snippets = nil
            }
        }
    }

    func inventory(history: Int?, favorites: Int?, oldest: Date?, snippets: Int?, free: Bool,
                   now: Date = Date()) {
        lock.withLock {
            if let history {
                self.history = history
                self.favorites = favorites
                self.oldest = oldest
            }
            if let snippets { self.snippets = snippets }
            freeRules = free
            observe(now)
        }
    }

    private func firstDay(_ limit: Limit) -> Int? {
        defaults.object(forKey: prefix + limit.rawValue) as? Int
    }

    // First observed exposure per installation, including existing inventories on upgrade.
    private func observe(_ now: Date) {
        guard active, freeRules, access == "free" else { return }
        let today = day(now)
        let cutoff = Calendar.current.date(byAdding: .day, value: -3, to: now) ?? now
        typealias State = ClipboardHistoryFeature.State
        let checks: [(Limit, Bool)] = [
            (.history, (history ?? 0) >= State.freeHistoryLimit),
            (.age_limit, oldest.map { $0 < cutoff } ?? false),
            (.favorite, (favorites ?? 0) >= State.freeFavoriteLimit),
            (.snippet, (snippets ?? 0) >= State.freeSnippetLimit)
        ]
        let reached = checks.filter { $0.1 && firstDay($0.0) == nil }
        for (limit, _) in reached { defaults.set(today, forKey: prefix + limit.rawValue) }
        for (limit, _) in reached {
            var params = fields(today)
            params["ck_limit"] = limit.rawValue
            emit("free_limit_reached", params)
        }
        if history != nil, snippets != nil, defaults.integer(forKey: prefix + "sample") != today {
            defaults.set(today, forKey: prefix + "sample")
            emit("free_usage_snapshot", fields(today))
        }
    }

    private func fields(_ today: Int) -> [String: String] {
        func count(_ value: Int?) -> String {
            guard let value else { return "unknown" }
            return value >= 100 ? "100_plus" : "n_\(value)"
        }
        func age(_ first: Int?) -> String {
            guard let first, today >= first else { return "unknown" }
            return today - first >= 90 ? "90_plus" : "d_\(today - first)"
        }
        var result = [
            "ck_history": count(history), "ck_favorites": count(favorites), "ck_snippets": count(snippets),
            "ck_captures": count(defaults.object(forKey: "clipkit.captureCount") as? Int),
            "ck_age_days": age(defaults.object(forKey: prefix + "first") as? Int),
            "ck_active_days_7": count(activeDays(today).count), "ck_access": access
        ]
        for limit in Limit.allCases { result[limit.field] = age(firstDay(limit)) }
        return result
    }

    func log(_ name: String, _ params: [String: String] = [:]) {
        lock.withLock {
            let now = Date()
            var result = fields(day(now))
            if access == "trial" {
                if let prior = trial, prior.original <= now, now < prior.end, !prior.followed {
                    trial?.record(name, now: now)
                } else {
                    result["ck_access"] = "unknown"
                }
            }
            result["ck_trigger"] = params["source"]
            emit(name, result.merging(params) { _, new in new })
        }
    }
}
