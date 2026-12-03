import Foundation
import Darwin

/// Content-free, opt-in diagnostics shared with the keyboard. Never accepts user text.
/// A locked transaction owns consent + pending count; no per-user IDs or timestamps.
final class KeyboardUsageCounter: @unchecked Sendable {
    static let shared = KeyboardUsageCounter(directory: FileManager.default
        .containerURL(forSecurityApplicationGroupIdentifier: SharedConstants.appGroupID))
    private static let processLock = NSLock()
    private let directory: URL?
    private let limit = 10_000
    private struct State: Codable {
        var schema_version = 1
        var consent = false
        var count = 0
    }

    init(directory: URL?) { self.directory = directory }

    var isEnabled: Bool { transaction { $0.consent } ?? false }

    @discardableResult
    func setEnabled(_ enabled: Bool) -> Bool {
        transaction { state in
            // Re-consenting starts a new batch. Revocation discards all pending use.
            state = State(consent: enabled)
            return true
        } ?? false
    }

    func recordInsertRequested(hasFullAccess: Bool) {
        guard hasFullAccess else { return }
        _ = transaction(nonblocking: true) { state in
            guard state.consent else { return }
            state.count = min(state.count + 1, limit)
        }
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
            guard let data = try? Data(contentsOf: url), data.count < 1024,
                  let saved = try? JSONDecoder().decode(State.self, from: data),
                  saved.schema_version == 1, (0...limit).contains(saved.count) else {
                _ = write(state)
                return nil
            }
            state = saved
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
