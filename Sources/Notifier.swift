import AppKit
import UserNotifications

final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()
    private(set) var isAllowed = true

    override init() {
        super.init()
        center.delegate = self
    }

    /// macOS only shows its permission prompt once. If the user missed it or said no,
    /// the only way back is System Settings, so we show our own dialog pointing there.
    func requestPermission() {
        center.getNotificationSettings { settings in
            DispatchQueue.main.async {
                switch settings.authorizationStatus {
                case .notDetermined:
                    self.center.requestAuthorization(options: [.alert, .sound]) { _, _ in
                        self.refreshStatus()
                    }
                case .denied:
                    self.isAllowed = false
                    self.showTurnOnDialog()
                default:
                    self.isAllowed = true
                }
            }
        }
    }

    func refreshStatus() {
        center.getNotificationSettings { settings in
            let allowed = [.authorized, .provisional].contains(settings.authorizationStatus)
            DispatchQueue.main.async { self.isAllowed = allowed }
        }
    }

    func checkThresholds(for usage: Usage) {
        let limits: [(key: String, name: String, window: LimitWindow?)] = [
            ("session", "Current session", usage.session?.current),
            ("weekly", "Weekly limit", usage.weekly?.current),
        ]

        for limit in limits {
            guard let window = limit.window,
                  let crossed = Settings.thresholds.filter({ window.usedPercent >= Double($0) }).max()
            else { continue }

            let windowID = window.resetsAt.map { String(Int($0.timeIntervalSince1970 / 60)) } ?? "none"
            guard Settings.notifiedThreshold(for: limit.key, window: windowID) < crossed else { continue }

            var body = "Crossed \(crossed)%"
            if let resetsAt = window.resetsAt {
                body += " · \(Format.resetTime(resetsAt))"
            }
            send(title: "Claude \(limit.name): \(Int(window.usedPercent.rounded()))% used", body: body)
            Settings.setNotifiedThreshold(crossed, for: limit.key, window: windowID)
        }
    }

    func send(title: String, body: String) {
        center.getNotificationSettings { settings in
            guard [.authorized, .provisional].contains(settings.authorizationStatus) else {
                // Still better than nothing, though it shows up with Script Editor's icon.
                Self.sendWithAppleScript(title: title, body: body)
                return
            }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            self.center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
        }
    }

    static func openSystemSettings() {
        let id = Bundle.main.bundleIdentifier ?? ""
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)") {
            NSWorkspace.shared.open(url)
        }
    }

    private func showTurnOnDialog() {
        guard !Settings.skipPermissionDialog else { return }

        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Turn on notifications"
        alert.informativeText = """
            Claude Usage Bar warns you before you run into your Claude limits, \
            but notifications are turned off for it.

            Open System Settings and switch on "Allow notifications".
            """
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "Not Now")
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Don't ask again"

        let response = alert.runModal()
        if alert.suppressionButton?.state == .on {
            Settings.skipPermissionDialog = true
        }
        if response == .alertFirstButtonReturn {
            Self.openSystemSettings()
        }
    }

    private static func sendWithAppleScript(title: String, body: String) {
        func escape(_ text: String) -> String {
            text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", "display notification \"\(escape(body))\" with title \"\(escape(title))\" sound name \"Glass\""]
        try? process.run()
    }

    // Menu bar apps are never "frontmost", so without this banners would be silently dropped.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
