#!/usr/bin/env bash

SCRIPT_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
SERPANTINUM_DIR="$(dirname "$SCRIPT_DIR")"

STATE_DIR="${QS_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum}"
SEEN_FILE="$STATE_DIR/whats_new.seen"

installed_version() {
    local ver=""
    if [ -f "$SERPANTINUM_DIR/version.txt" ]; then
        read -r ver < "$SERPANTINUM_DIR/version.txt"
    elif [ -f "$(dirname "$SERPANTINUM_DIR")/version.txt" ]; then
        read -r ver < "$(dirname "$SERPANTINUM_DIR")/version.txt"
    fi
    echo "${ver#v}"
}

previous_version() {
    local file="$STATE_DIR/version"
    [ -f "$file" ] || return
    awk -F= '/^PREVIOUS_VERSION=/{gsub(/["'\'' ]/, "", $2); print $2}' "$file"
}

version_at_least() {
    [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n 1)" = "$2" ]
}

check_status() {
    local release="$1"
    local seen=""
    [ -f "$SEEN_FILE" ] && read -r seen < "$SEEN_FILE"
    local installed previous status
    installed="$(installed_version)"
    previous="$(previous_version)"
    previous="${previous#v}"
    [ "$previous" = "$installed" ] && previous=""

    if [ -z "$release" ] || { [ -n "$seen" ] && version_at_least "$seen" "$release"; } || [ -z "$installed" ] || ! version_at_least "$installed" "$release"; then
        status="SKIP"
    else
        status="SHOW"
    fi
    echo "$status|$previous|$installed"
}

mark_seen() {
    [ -n "$1" ] || exit 1
    mkdir -p "$STATE_DIR"
    printf '%s\n' "$1" > "$SEEN_FILE"
}

case "$1" in
    --check)
        check_status "$2"
        ;;
    --mark)
        mark_seen "$2"
        ;;
    --reset)
        rm -f "$SEEN_FILE"
        ;;
    *)
        exit 1
        ;;
esac
