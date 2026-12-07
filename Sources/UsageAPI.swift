import Foundation

/// Fallback for when Claude Code has been idle for a while: asks the same endpoint
/// that claude.ai's Settings > Usage page uses, with Claude Code's own login.
///
/// This endpoint isn't documented and it rate limits hard (an hour at a time),
/// so it's only called every few minutes at most and we respect Retry-After.
enum UsageAPI {
    enum Result {
        case success(Usage)
        case rateLimited(retryAfter: TimeInterval)
        case failure(String)
    }

    private static let endpoint = URL(string: "https://api.anthropic.com/api/oauth/usage")!

    static func fetch(completion: @escaping (Result) -> Void) {
        guard let token = claudeCodeToken() else {
            completion(.failure("Not logged in to Claude Code"))
            return
        }

        var request = URLRequest(url: endpoint, timeoutInterval: 20)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")

        URLSession.shared.dataTask(with: request) { data, response, error in
            let http = response as? HTTPURLResponse

            if http?.statusCode == 429 {
                let retryAfter = http?.value(forHTTPHeaderField: "retry-after").flatMap(Double.init) ?? 900
                completion(.rateLimited(retryAfter: retryAfter))
                return
            }

            guard http?.statusCode == 200, let data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else {
                completion(.failure(error?.localizedDescription ?? "HTTP \(http?.statusCode ?? 0)"))
                return
            }

            completion(.success(Usage(
                session: window(json["five_hour"]),
                weekly: window(json["seven_day"]),
                updatedAt: Date(),
                source: .api
            )))
        }.resume()
    }

    private static func window(_ value: Any?) -> LimitWindow? {
        guard let raw = value as? [String: Any],
              let used = (raw["utilization"] as? NSNumber)?.doubleValue
        else { return nil }
        return LimitWindow(usedPercent: used, resetsAt: parseDate(raw["resets_at"]))
    }

    private static func parseDate(_ value: Any?) -> Date? {
        if let seconds = value as? NSNumber {
            return Date(timeIntervalSince1970: seconds.doubleValue)
        }
        guard let string = value as? String else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: string) ?? ISO8601DateFormatter().date(from: string)
    }

    /// Claude Code keeps its OAuth credentials in the login keychain. Going through
    /// /usr/bin/security avoids a keychain prompt, since that's how Claude Code wrote it.
    private static func claudeCodeToken() -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        process.arguments = ["find-generic-password", "-s", "Claude Code-credentials", "-w"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return nil
        }
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus == 0,
              let json = try? JSONSerialization.jsonObject(with: output) as? [String: Any],
              let oauth = json["claudeAiOauth"] as? [String: Any]
        else { return nil }
        return oauth["accessToken"] as? String
    }
}
