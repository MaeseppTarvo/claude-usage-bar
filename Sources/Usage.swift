import Foundation

/// One rate limit window, e.g. the 5 hour session or the weekly limit.
struct LimitWindow {
    var usedPercent: Double
    var resetsAt: Date?

    /// Once the reset time has passed the old numbers are meaningless, so treat it as empty.
    var current: LimitWindow {
        guard let resetsAt, resetsAt < Date() else { return self }
        return LimitWindow(usedPercent: 0, resetsAt: nil)
    }
}

struct Usage {
    enum Source: String {
        case claudeCode = "Claude Code"
        case api = "API"
    }

    var session: LimitWindow?
    var weekly: LimitWindow?
    var updatedAt: Date
    var source: Source
}
