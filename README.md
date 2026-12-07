# Claude Usage Bar

A tiny macOS menu bar app that shows how much of your Claude limits you've used, and pings you before you run out.

```
✳︎  5h 19%  7d 5%
```

I kept hitting my Claude Code limits in the middle of something, so I wanted a number I could glance at and a heads-up at 75% and 90%.

## What it shows

- **5h**: your current session (the rolling 5 hour window)
- **7d**: your weekly limit across all models

These are the same numbers as on claude.ai under Settings → Usage. They turn yellow at 50%, orange at 75% and red at 90%.

Click it for progress bars, reset times with a countdown, and settings:

- **Notify at**: pick which percentages send a notification (75% and 90% by default). You get one notification per threshold per window, not a stream of them.
- **Also check claude.ai usage**: see [How it gets the data](#how-it-gets-the-data).
- **Launch at login**

## Install

You need macOS 13 or newer, the Xcode Command Line Tools (`xcode-select --install`), `jq` (`brew install jq`) and Claude Code, logged in with a Pro, Max, Team or Enterprise plan.

```sh
git clone https://github.com/MaeseppTarvo/claude-usage-bar.git
cd claude-usage-bar
./build.sh
```

This builds the app into `~/Applications`, starts it and sets up the Claude Code statusline (more on that below). Run `./build.sh` again any time to update.

On first launch macOS asks whether the app can send notifications. Say yes, since that's the whole point. If you miss it, the app reminds you and links to the right settings page.

To remove everything:

```sh
./uninstall.sh
```

## How it gets the data

There's no login of its own. It uses whatever account you're logged into Claude Code with.

**1. Claude Code's statusline (main source)**

After every response, Claude Code runs your [statusline command](https://code.claude.com/docs/en/statusline) and passes it JSON that includes your current `rate_limits`. `build.sh` points the statusline at `scripts/statusline.sh`, which saves that part to `~/.claude/usage-bar/snapshot.json`, and the app picks it up within a few seconds. No extra requests, nothing to rate limit.

**Already have a statusline?** It's kept. The installer remembers your command and our script runs it with the same input, so your statusline looks exactly like before. `uninstall.sh` puts it back.

**2. Usage API (optional fallback, on by default)**

The statusline only updates while Claude Code is working. When it's been idle for 10 minutes, the app asks the same endpoint claude.ai's usage page uses, with Claude Code's login from the Keychain. This also catches usage from claude.ai and the desktop app, which count against the same limits.

Keep in mind:

- The endpoint isn't documented, so it could change or break.
- It rate limits hard. The app checks every 10 minutes at most and backs off when told to.
- macOS may ask once whether the app can read Claude Code's Keychain item.

If you'd rather not, turn off **Also check claude.ai usage** in the menu and it'll only use the statusline.

## Troubleshooting

**The menu bar shows `✳︎ –`**
Claude Code only reports usage after its first response in a session. Send it any message and the numbers show up within a few seconds.

**Notifications show the Script Editor icon**
Notifications are turned off for the app, so it falls back to AppleScript. Turn on "Allow notifications" for Claude Usage Bar in System Settings → Notifications, or click the warning in the menu.

**"API rate limited" in the menu**
The usage endpoint sometimes locks you out for up to an hour. The app waits it out by itself, and the statusline data keeps working in the meantime.

## Project layout

```
Sources/
  AppDelegate.swift     menu bar item, menu, refresh loop
  Notifier.swift        permissions and threshold notifications
  SnapshotReader.swift  reads the file statusline.sh writes
  UsageAPI.swift        optional fallback to the usage endpoint
  Settings.swift        UserDefaults wrapper
  Format.swift          colours, durations, progress bars
  Usage.swift           data model
scripts/
  statusline.sh         Claude Code statusline command
  make-icon.swift       draws the app icon
build.sh                build and install
uninstall.sh            remove everything
```

There's no Xcode project. `build.sh` just runs `swiftc` on `Sources/`.

## Notes

- The app is ad-hoc signed, not notarized. Building from source avoids any Gatekeeper warnings.
- Not affiliated with Anthropic.

## License

MIT
