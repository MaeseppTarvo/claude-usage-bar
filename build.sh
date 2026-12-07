#!/bin/bash
# Builds Claude Usage Bar, installs it to ~/Applications and hooks it into Claude Code's statusline.
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="ClaudeUsageBar"
BUNDLE_ID="io.github.maesepptarvo.claude-usage-bar"
VERSION="1.0.0"

BUILD_DIR="build"
APP="$BUILD_DIR/$APP_NAME.app"
INSTALL_DIR="$HOME/Applications"
SUPPORT_DIR="$HOME/.claude/usage-bar"
SETTINGS="$HOME/.claude/settings.json"

command -v jq >/dev/null || { echo "jq is required (brew install jq)"; exit 1; }

echo "Building..."
rm -rf "$BUILD_DIR"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O Sources/*.swift -o "$APP/Contents/MacOS/$APP_NAME"

swift scripts/make-icon.swift "$BUILD_DIR"
iconutil -c icns "$BUILD_DIR/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>Claude Usage Bar</string>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$VERSION</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
EOF

codesign --force --sign - "$APP"

echo "Installing to $INSTALL_DIR..."
pkill -x "$APP_NAME" 2>/dev/null || true
mkdir -p "$INSTALL_DIR" "$SUPPORT_DIR"
rm -rf "$INSTALL_DIR/$APP_NAME.app"
cp -R "$APP" "$INSTALL_DIR/"
install -m 755 scripts/statusline.sh "$SUPPORT_DIR/statusline.sh"

# Point Claude Code's statusline at our script. If you already had one, we remember
# it and statusline.sh keeps running it, so your statusline looks exactly the same.
OUR_STATUSLINE="$SUPPORT_DIR/statusline.sh"
[ -f "$SETTINGS" ] || echo '{}' > "$SETTINGS"
current=$(jq -r '.statusLine.command // empty' "$SETTINGS")

if [ "$current" != "$OUR_STATUSLINE" ]; then
    cp "$SETTINGS" "$SETTINGS.bak"
    if [ -n "$current" ]; then
        printf '%s' "$current" > "$SUPPORT_DIR/original-statusline"
        echo "Keeping your existing statusline, it now runs through $OUR_STATUSLINE"
    fi
    jq --arg cmd "$OUR_STATUSLINE" '.statusLine = ((.statusLine // {}) + {type: "command", command: $cmd})' \
        "$SETTINGS.bak" > "$SETTINGS"
    echo "Updated $SETTINGS (backup in $SETTINGS.bak)"
fi

open "$INSTALL_DIR/$APP_NAME.app"
echo "Done. Look for ✳︎ in your menu bar."
