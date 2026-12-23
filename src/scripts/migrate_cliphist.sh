#!/usr/bin/env bash

MARKER="${QS_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum}/cliphist-migrated"
[ -f "$MARKER" ] && exit 0

SCRIPT_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
QS_CACHE_FAST=1 source "$SCRIPT_DIR/caching.sh"

MARKER="$QS_STATE_DIR/cliphist-migrated"
CORE_VERSION_NEEDED="0.9.0"
[ -f "$MARKER" ] && exit 0
command -v serpantinum-core >/dev/null 2>&1 || exit 0
core_version="$(serpantinum-core --version 2>/dev/null)"
core_version="${core_version##* }"
[ -n "$core_version" ] || exit 0
[ "$(printf '%s\n%s\n' "$CORE_VERSION_NEEDED" "$core_version" | sort -V | head -n 1)" = "$CORE_VERSION_NEEDED" ] || exit 0

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
SHIPPED_AUTOSTART_FILES=(
    hypr/config/autostart.lua
    hypr/config/autostart.conf
    niri/config/autostart.kdl
    sway/configDir/autostart
    mango/config/autostart.conf
    umbriel/config/autostart.toml
)
WATCHER='wl-paste --type (text|image) --watch cliphist store'
AUTOSTART_LINE="^[[:space:]]*(exec $WATCHER|exec[_-]once[[:space:]]*=[[:space:]]*$WATCHER|hl\\.exec_cmd\\(\"$WATCHER\"\\)|spawn-at-startup \"bash\" \"-c\" \"$WATCHER\"|\"$WATCHER\",?)[[:space:]]*$"
OWN_WATCHER="(^|/)$WATCHER\$"
SELF_UID="$(id -u)"

clean_shipped_autostart() {
    local real_config rel file cleaned=1
    real_config="$(realpath "$CONFIG_HOME" 2>/dev/null)" || return 1
    for rel in "${SHIPPED_AUTOSTART_FILES[@]}"; do
        file="$CONFIG_HOME/$rel"
        [ -f "$file" ] && [ -w "$file" ] && [ -w "$(dirname "$file")" ] || continue
        [ "$(realpath "$file" 2>/dev/null)" = "$real_config/$rel" ] || continue
        grep -qE "$AUTOSTART_LINE" "$file" 2>/dev/null || continue
        [ -e "$file.pre-clipboard.bak" ] || cp -p "$file" "$file.pre-clipboard.bak" || continue
        sed -i -E "\\#$AUTOSTART_LINE#d" "$file" && cleaned=0
    done
    return "$cleaned"
}

stop_watchers() {
    local pids
    pids="$(pgrep -u "$SELF_UID" -f "$OWN_WATCHER" 2>/dev/null)" || return 0
    kill -TERM $pids 2>/dev/null
}

if clean_shipped_autostart; then
    stop_watchers
fi

: > "$MARKER"
