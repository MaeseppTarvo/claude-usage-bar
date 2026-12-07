#!/bin/bash
# Removes Claude Usage Bar and puts your previous Claude Code statusline back.
set -uo pipefail

APP_NAME="ClaudeUsageBar"
BUNDLE_ID="io.github.maesepptarvo.claude-usage-bar"
SUPPORT_DIR="$HOME/.claude/usage-bar"
SETTINGS="$HOME/.claude/settings.json"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

pkill -x "$APP_NAME" 2>/dev/null
"$LSREGISTER" -u "$HOME/Applications/$APP_NAME.app" 2>/dev/null
rm -rf "$HOME/Applications/$APP_NAME.app"

if [ -f "$SETTINGS" ] && [ "$(jq -r '.statusLine.command // empty' "$SETTINGS")" = "$SUPPORT_DIR/statusline.sh" ]; then
    cp "$SETTINGS" "$SETTINGS.bak"
    if [ -s "$SUPPORT_DIR/original-statusline" ]; then
        jq --arg cmd "$(cat "$SUPPORT_DIR/original-statusline")" '.statusLine.command = $cmd' "$SETTINGS.bak" > "$SETTINGS"
        echo "Restored your original statusline."
    else
        jq 'del(.statusLine)' "$SETTINGS.bak" > "$SETTINGS"
        echo "Removed the statusline from $SETTINGS."
    fi
fi

rm -rf "$SUPPORT_DIR"
defaults delete "$BUNDLE_ID" 2>/dev/null
echo "Claude Usage Bar is uninstalled."
