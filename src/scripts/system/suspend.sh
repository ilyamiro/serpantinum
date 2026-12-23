#!/usr/bin/env bash

if [ -n "${SERPANTINUM_DIR:-}" ] && [ -f "$SERPANTINUM_DIR/scripts/lock.sh" ]; then
    LOCK_SCRIPT="$SERPANTINUM_DIR/scripts/lock.sh"
elif [[ "${BASH_SOURCE[0]}" == /* && ! -L "${BASH_SOURCE[0]}" ]]; then
    _sdir="${BASH_SOURCE[0]%/*}"
    LOCK_SCRIPT="${_sdir%/*}/lock.sh"
    unset _sdir
else
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    LOCK_SCRIPT="$(cd "$SCRIPT_DIR/.." && pwd)/lock.sh"
fi

if [ -f "$LOCK_SCRIPT" ]; then
    LOCK_MARKER="${QS_RUN_LOCK:-${QS_RUN_DIR:-${XDG_RUNTIME_DIR:-/tmp}/serpantinum}/lock}/locked"
    if [ ! -f "$LOCK_MARKER" ]; then
        ( source "$LOCK_SCRIPT" ) &
        for _ in {1..30}; do
            [ -f "$LOCK_MARKER" ] && break
            sleep 0.1
        done
        [ -f "$LOCK_MARKER" ] || exit 1
    fi
fi

if command -v systemctl &>/dev/null && [ -d /run/systemd/system ]; then
    systemctl suspend && exit 0
fi

if command -v loginctl &>/dev/null; then
    loginctl suspend && exit 0
fi

if command -v dbus-send &>/dev/null; then
    dbus-send --system --print-reply --dest=org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager.Suspend boolean:true 2>/dev/null && exit 0
fi

if command -v zzz &>/dev/null; then
    zzz && exit 0
fi

if [ -w /sys/power/state ]; then
    echo mem > /sys/power/state
fi
