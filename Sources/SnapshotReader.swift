import Foundation

/// Reads the file that scripts/statusline.sh writes after every Claude Code response.
///
/// Claude Code hands the statusline command a JSON blob that includes `rate_limits`,
/// so this is the cheapest and most reliable way to get the numbers.
struct SnapshotReader {
    static let defaultURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".claude/usage-bar/snapshot.json")

    let url: URL
    private var lastModified: Date?

    init(url: URL = SnapshotReader.defaultURL) {
        self.url = url
    }

    /// Returns a new snapshot if the file changed since the last call, otherwise nil.
    mutating func readIfChanged() -> Usage? {
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        guard let modified = attributes?[.modificationDate] as? Date, modified != lastModified else {
            return nil
        }
        lastModified = modified
        return read()
    }

    func read() -> Usage? {
        guard let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let limits = json["rate_limits"] as? [String: Any]
        else { return nil }

        func window(_ key: String) -> LimitWindow? {
            guard let raw = limits[key] as? [String: Any],
                  let used = (raw["used_percentage"] as? NSNumber)?.doubleValue
            else { return nil }
            let resets = (raw["resets_at"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) }
            return LimitWindow(usedPercent: used, resetsAt: resets)
        }

        let capturedAt = (json["captured_at"] as? NSNumber)?.doubleValue ?? 0
        return Usage(
            session: window("five_hour"),
            weekly: window("seven_day"),
            updatedAt: Date(timeIntervalSince1970: capturedAt),
            source: .claudeCode
        )
    }
}
