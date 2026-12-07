import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let notifier = Notifier()
    private var snapshots = SnapshotReader()

    private var usage: Usage?
    private var lastError: String?

    // Only fall back to the API when Claude Code hasn't given us anything for this long.
    private let apiInterval: TimeInterval = 10 * 60
    private var lastAPICall = Date.distantPast
    private var apiBlockedUntil = Date.distantPast

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        statusItem.button?.title = "✳︎ …"

        notifier.requestPermission()

        refresh()
        Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    // MARK: - Updating

    private func refresh(forceAPI: Bool = false) {
        if let snapshot = snapshots.readIfChanged(),
           snapshot.updatedAt >= (usage?.updatedAt ?? .distantPast) {
            update(with: snapshot)
        }

        if shouldCallAPI(force: forceAPI) {
            lastAPICall = Date()
            UsageAPI.fetch { [weak self] result in
                DispatchQueue.main.async { self?.handle(result) }
            }
        }

        updateTitle()
    }

    private func shouldCallAPI(force: Bool) -> Bool {
        guard Settings.apiFallbackEnabled, Date() >= apiBlockedUntil else { return false }
        if force { return true }

        let dataIsOld = usage.map { -$0.updatedAt.timeIntervalSinceNow > apiInterval } ?? true
        let calledRecently = -lastAPICall.timeIntervalSinceNow < apiInterval
        return dataIsOld && !calledRecently
    }

    private func handle(_ result: UsageAPI.Result) {
        switch result {
        case .success(let fresh):
            lastError = nil
            update(with: fresh)
        case .rateLimited(let retryAfter):
            apiBlockedUntil = Date().addingTimeInterval(retryAfter)
            lastError = "API rate limited, retrying in \(Format.duration(until: apiBlockedUntil))"
        case .failure(let message):
            lastError = message
        }
        updateTitle()
    }

    private func update(with newUsage: Usage) {
        usage = newUsage
        notifier.checkThresholds(for: newUsage)
        updateTitle()
    }

    private func updateTitle() {
        guard let button = statusItem.button else { return }

        let session = usage?.session?.current
        let weekly = usage?.weekly?.current
        guard session != nil || weekly != nil else {
            button.title = "✳︎ –"
            return
        }

        let numberFont = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize - 1, weight: .semibold)
        let labelFont = NSFont.systemFont(ofSize: NSFont.systemFontSize - 3)

        let title = NSMutableAttributedString(string: "✳︎", attributes: [
            .font: numberFont,
            .foregroundColor: NSColor.systemOrange,
        ])

        func append(_ label: String, _ window: LimitWindow) {
            title.append(NSAttributedString(string: "  \(label) ", attributes: [.font: labelFont]))
            title.append(NSAttributedString(string: "\(Int(window.usedPercent.rounded()))%", attributes: [
                .font: numberFont,
                .foregroundColor: Format.color(forPercent: window.usedPercent),
            ]))
        }

        if let session { append("5h", session) }
        if let weekly { append("7d", weekly) }

        button.attributedTitle = title
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        notifier.refreshStatus()

        addLimitSection(to: menu, title: "5h · Current session", window: usage?.session?.current)
        addLimitSection(to: menu, title: "7d · Weekly limit, all models", window: usage?.weekly?.current)

        if let usage {
            menu.addItem(label("Updated \(Format.timeAgo(usage.updatedAt)) via \(usage.source.rawValue)"))
        }
        if let lastError {
            menu.addItem(label("⚠︎ \(lastError)"))
        }

        if !notifier.isAllowed {
            menu.addItem(item("⚠︎ Notifications are off, turn on…", #selector(openNotificationSettings)))
        }

        let refreshItem = item("Refresh from API", #selector(refreshFromAPI), key: "r")
        refreshItem.isEnabled = Settings.apiFallbackEnabled && Date() >= apiBlockedUntil
        menu.addItem(refreshItem)

        let fallbackItem = item("Also check claude.ai usage (uses Claude Code login)", #selector(toggleAPIFallback))
        fallbackItem.state = Settings.apiFallbackEnabled ? .on : .off
        fallbackItem.toolTip = """
            When Claude Code has been idle for 10 minutes, ask Anthropic's usage endpoint directly. \
            This also picks up usage from claude.ai and the desktop app.
            """
        menu.addItem(fallbackItem)

        menu.addItem(thresholdsItem())

        let loginItem = item("Launch at login", #selector(toggleLaunchAtLogin))
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(loginItem)

        menu.addItem(item("Open claude.ai usage…", #selector(openUsagePage)))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func addLimitSection(to menu: NSMenu, title: String, window: LimitWindow?) {
        menu.addItem(label(title))
        if let window {
            let bar = "\(Format.progressBar(window.usedPercent)) \(String(format: "%3.0f", window.usedPercent))%"
            menu.addItem(label(bar, monospaced: true))
            if let resetsAt = window.resetsAt {
                menu.addItem(label(Format.resetTime(resetsAt)))
            }
        } else {
            menu.addItem(label("no data yet"))
        }
        menu.addItem(.separator())
    }

    private func thresholdsItem() -> NSMenuItem {
        let submenu = NSMenu()
        for value in Settings.thresholdChoices {
            let entry = item("\(value)%", #selector(toggleThreshold(_:)))
            entry.tag = value
            entry.state = Settings.thresholds.contains(value) ? .on : .off
            submenu.addItem(entry)
        }
        submenu.addItem(.separator())
        submenu.addItem(item("Send test notification", #selector(sendTestNotification)))

        let parent = NSMenuItem(title: "Notify at", action: nil, keyEquivalent: "")
        parent.submenu = submenu
        return parent
    }

    private func label(_ text: String, monospaced: Bool = false) -> NSMenuItem {
        let entry = NSMenuItem(title: text, action: nil, keyEquivalent: "")
        entry.isEnabled = false
        if monospaced {
            entry.attributedTitle = NSAttributedString(string: text, attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
            ])
        }
        return entry
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: key)
        entry.target = self
        return entry
    }

    // MARK: - Actions

    @objc private func refreshFromAPI() {
        refresh(forceAPI: true)
    }

    @objc private func toggleAPIFallback() {
        Settings.apiFallbackEnabled.toggle()
        if !Settings.apiFallbackEnabled {
            lastError = nil
        }
    }

    @objc private func toggleThreshold(_ sender: NSMenuItem) {
        var thresholds = Settings.thresholds
        if let index = thresholds.firstIndex(of: sender.tag) {
            thresholds.remove(at: index)
        } else {
            thresholds.append(sender.tag)
        }
        Settings.thresholds = thresholds
    }

    @objc private func sendTestNotification() {
        notifier.send(title: "Claude Usage Bar", body: "Notifications are working ✓")
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            lastError = "Launch at login: \(error.localizedDescription)"
        }
    }

    @objc private func openNotificationSettings() {
        Notifier.openSystemSettings()
    }

    @objc private func openUsagePage() {
        NSWorkspace.shared.open(URL(string: "https://claude.ai/settings/usage")!)
    }
}
