import Foundation

/// Local-only matching. A normal period following a trial is an entitlement
/// observation, never a receipt, revenue event, or proof of payment.
struct TrialObservation: Codable {
    let original: Date
    let end: Date
    private(set) var copied = false
    private(set) var saved = false
    private(set) var followed = false

    var actions: String {
        switch (copied, saved) {
        case (true, true): return "copy_and_save"
        case (true, false): return "copy"
        case (false, true): return "save"
        default: return "none_observed"
        }
    }

    mutating func record(_ event: String, now: Date) {
        guard !followed, original <= now, now < end else { return }
        switch event {
        case "copy_item", "snippet_copy": copied = true
        case "snippet_save_completed": saved = true
        default: break
        }
    }

    mutating func follow(original: Date?, purchase: Date?, now: Date) -> Bool {
        guard !followed, original == self.original, let purchase,
              purchase <= now, (0..<86400).contains(purchase.timeIntervalSince(end)) else { return false }
        followed = true
        return true
    }
}
