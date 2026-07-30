import Foundation

/// The slice of `UserDefaults` that `AppState` actually needs.
///
/// Exists so tests can persist to memory instead of the real preferences system. Going
/// through `UserDefaults(suiteName:)` in tests meant every run left plist files behind in
/// ~/Library/Preferences — `removePersistentDomain` doesn't reliably win a race with
/// `cfprefsd` rewriting them.
protocol KeyValueStore: AnyObject {
    func data(forKey key: String) -> Data?
    func string(forKey key: String) -> String?
    func integer(forKey key: String) -> Int
    func set(_ value: Any?, forKey key: String)
    func removeObject(forKey key: String)
}

/// `UserDefaults` already satisfies every requirement.
extension UserDefaults: KeyValueStore {}

/// Test double. Not used by the app.
final class InMemoryStore: KeyValueStore {
    private var storage: [String: Any] = [:]

    init(_ initial: [String: Any] = [:]) {
        storage = initial
    }

    func data(forKey key: String) -> Data? { storage[key] as? Data }
    func string(forKey key: String) -> String? { storage[key] as? String }
    func integer(forKey key: String) -> Int { storage[key] as? Int ?? 0 }

    func set(_ value: Any?, forKey key: String) {
        if let value { storage[key] = value } else { storage.removeValue(forKey: key) }
    }

    func removeObject(forKey key: String) { storage.removeValue(forKey: key) }

    /// Snapshot of what's been written, for asserting a reload sees the same bytes.
    var contents: [String: Any] { storage }
}
