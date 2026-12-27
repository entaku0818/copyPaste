import Foundation

/// First active observation per JST day. Each return carries the original day's
/// classification, not the state observed after the person came back.
struct KeyboardRetention {
    enum Setting: String {
        case listed, notListed = "not_listed", unknown

        // AppleKeyboards is a best-effort OS preference, not a guaranteed public
        // status API. Never persist or export the list or infer from language.
        static func read(_ list: [String]?) -> Setting {
            guard let list, !list.isEmpty, list.allSatisfy({ !$0.isEmpty }) else { return .unknown }
            let own = "com.entaku.clipkit.ClipboardKeyboard"
            if list.contains(where: { $0 == own || $0.hasPrefix(own + "@") }) { return .listed }
            guard list.contains(where: { $0.contains("@sw=") }),
                  !list.contains(where: { $0.contains(own) }) else { return .unknown }
            return .notListed
        }
    }

    let defaults: UserDefaults
    let counter: KeyboardUsageCounter
    private let key = "clipkit.retention.keyboard"

    func observe(now: Date, setting: Setting, emit: (String, [String: String]) -> Void) {
        let day = Int((now.timeIntervalSince1970 + 9 * 3600) / 86400)
        var entries = defaults.dictionary(forKey: key) as? [String: String] ?? [:]
        guard entries[String(day)] == nil else { return }
        entries = entries.filter { (day - 7...day).contains(Int($0.key) ?? Int.min) }
        entries[String(day)] = setting.rawValue
        defaults.set(entries, forKey: key)
        let usage = counter.usageSnapshot(day: day, date: now)
        for offset in [0, 1, 7] {
            let index = day - offset
            guard let raw = entries[String(index)], let baseline = Setting(rawValue: raw) else { continue }
            emit("keyboard_retention_d\(offset)", [
                "ck_keyboard_setting": baseline.rawValue,
                "ck_keyboard_use": usage[index] ?? "unknown"
            ])
        }
    }
}
