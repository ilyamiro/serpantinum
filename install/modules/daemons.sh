#!/usr/bin/env bash

pinned_daemon_version() {
    local name="$1"
    local root="${2:-${PROJECT_ROOT:-}}"
    [ -n "$root" ] || return 1
    local nix_file="$root/nix/${name}.nix"
    [ -f "$nix_file" ] || return 1
    sed -nE 's/^[[:space:]]*version[[:space:]]*=[[:space:]]*"([0-9]+\.[0-9]+\.[0-9]+)".*/\1/p' "$nix_file" | head -n 1
}

daemon_libexec_dir() {
    local dir="${SERPANTINUM_STAGE_LIBEXEC_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/serpantinum-installer/libexec}"
    mkdir -p "$dir"
    echo "$dir"
}

restart_daemon_if_running() {
    local name="$1" pattern="$2" pids pid count
    shift 2
    [ "${SERPANTINUM_SKIP_DAEMON_RESTART:-0}" = "1" ] && return 0
    command -v "$name" >/dev/null 2>&1 || return 0
    pids="$(pgrep -u "$(id -u)" -f "$pattern" 2>/dev/null)" || return 0
    "$name" "$@" >/dev/null 2>&1 || true
    for pid in $pids; do
        count=0
        while kill -0 "$pid" 2>/dev/null && [ "$count" -lt 40 ]; do
            sleep 0.05
            count=$((count + 1))
        done
    done
    "$name" start >/dev/null 2>&1 || true
}
