import Foundation

enum Settings {
    static let thresholdChoices = [50, 75, 80, 90, 95]

    private static let defaults = UserDefaults.standard

    static var thresholds: [Int] {
        get { defaults.array(forKey: "thresholds") as? [Int] ?? [75, 90] }
        set { defaults.set(newValue.sorted(), forKey: "thresholds") }
    }

    static var apiFallbackEnabled: Bool {
        get { defaults.object(forKey: "apiFallback") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "apiFallback") }
    }

    static var skipPermissionDialog: Bool {
        get { defaults.bool(forKey: "skipPermissionDialog") }
        set { defaults.set(newValue, forKey: "skipPermissionDialog") }
    }

    /// Highest threshold we've already notified about, per limit window.
    /// Keyed by the window's reset time so a new window starts from zero.
    static func notifiedThreshold(for limit: String, window: String) -> Int {
        let stored = defaults.dictionary(forKey: "notified.\(limit)") as? [String: Int]
        return stored?[window] ?? 0
    }

    static func setNotifiedThreshold(_ value: Int, for limit: String, window: String) {
        defaults.set([window: value], forKey: "notified.\(limit)")
    }
}
