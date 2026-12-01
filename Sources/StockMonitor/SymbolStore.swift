import Foundation

/// Reads and writes the tracked symbol list (docs/adr/0007).
///
/// Normally the list is saved in UserDefaults under `symbols`. When the
/// `-symbols` launch argument is set, the list for that run lives in memory
/// only: Add Symbol, Remove, Move Left and Move Right change what is on screen
/// but never touch the saved list. Without this, a write would replace the
/// user's saved list, and reads would still return the argument value, so a
/// move would not show.
struct SymbolStore {
    static let key = "symbols"
    /// Used when the list is empty, so the app never runs with no menu bar item.
    static let fallback = ["BZ=F"]

    private let defaults: UserDefaults
    /// The list for this run when the launch argument overrides it. Never saved.
    private var session: [String]?

    /// `argumentDomain` is the launch-argument domain, for example
    /// `defaults.volatileDomain(forName: UserDefaults.argumentDomain)`.
    init(defaults: UserDefaults, argumentDomain: [String: Any]) {
        self.defaults = defaults
        session = Self.launchOverride(in: argumentDomain)
    }

    /// The symbol list set by the `-symbols` launch argument, or nil when it is absent.
    static func launchOverride(in argumentDomain: [String: Any]) -> [String]? {
        argumentDomain[key] as? [String]
    }

    /// Whether changes are kept in memory for this run instead of being saved.
    var isSessionOnly: Bool { session != nil }

    var symbols: [String] {
        get {
            let current = session ?? defaults.stringArray(forKey: Self.key) ?? []
            return current.isEmpty ? Self.fallback : current
        }
        set {
            if session != nil {
                session = newValue
            } else {
                defaults.set(newValue, forKey: Self.key)
            }
        }
    }
}
