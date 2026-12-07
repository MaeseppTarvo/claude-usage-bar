#!/bin/bash
# Claude Code statusline command for Claude Usage Bar.
#
# Claude Code pipes session info as JSON into this script after every response.
# We save the rate_limits part for the menu bar app, then either run the statusline
# you had before installing (so nothing changes for you) or print a short one of our own.

SUPPORT_DIR="$HOME/.claude/usage-bar"
mkdir -p "$SUPPORT_DIR"
input=$(cat)

limits=$(printf '%s' "$input" | jq -c '.rate_limits // empty' 2>/dev/null)
if [ -n "$limits" ] && [ "$limits" != "{}" ]; then
    tmp="$SUPPORT_DIR/.snapshot.$$"
    printf '%s' "$limits" \
        | jq -c --argjson now "$(date +%s)" '{captured_at: $now, rate_limits: .}' > "$tmp" \
        && mv -f "$tmp" "$SUPPORT_DIR/snapshot.json"
fi

if [ -s "$SUPPORT_DIR/original-statusline" ]; then
    printf '%s' "$input" | /bin/sh -c "$(cat "$SUPPORT_DIR/original-statusline")"
    exit
fi

model=$(printf '%s' "$input" | jq -r '.model.display_name // empty' 2>/dev/null)
session=$(printf '%s' "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty | floor' 2>/dev/null)
weekly=$(printf '%s' "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty | floor' 2>/dev/null)

line="[$model]"
[ -n "$session" ] && line="$line 5h ${session}%"
[ -n "$weekly" ] && line="$line · 7d ${weekly}%"
printf '%s' "$line"
