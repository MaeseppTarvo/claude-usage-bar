import AppKit

enum Format {
    static func color(forPercent percent: Double) -> NSColor {
        switch percent {
        case 90...: return .systemRed
        case 75..<90: return .systemOrange
        case 50..<75: return .systemYellow
        default: return .systemGreen
        }
    }

    /// "4h 12m", "2d 3h", "8m"
    static func duration(until date: Date) -> String {
        let seconds = Int(date.timeIntervalSinceNow)
        guard seconds > 0 else { return "now" }

        let days = seconds / 86_400
        let hours = seconds % 86_400 / 3600
        let minutes = seconds % 3600 / 60

        if days > 0 { return "\(days)d \(hours)h" }
        if hours > 0 { return "\(hours)h \(minutes)m" }
        return "\(minutes)m"
    }

    /// "resets 14:40 (in 4h 12m)" or "resets Sat 17:00 (in 2d 3h)"
    static func resetTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = Calendar.current.isDateInToday(date) ? "HH:mm" : "EEE HH:mm"
        return "resets \(formatter.string(from: date)) (in \(duration(until: date)))"
    }

    static func timeAgo(_ date: Date) -> String {
        let seconds = Int(-date.timeIntervalSinceNow)
        if seconds < 60 { return "just now" }
        if seconds < 3600 { return "\(seconds / 60)m ago" }
        return "\(seconds / 3600)h \(seconds % 3600 / 60)m ago"
    }

    static func progressBar(_ percent: Double, width: Int = 20) -> String {
        let filled = min(width, max(0, Int((percent / 100 * Double(width)).rounded())))
        return String(repeating: "█", count: filled) + String(repeating: "░", count: width - filled)
    }
}
