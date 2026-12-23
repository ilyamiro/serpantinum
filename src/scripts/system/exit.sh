#!/usr/bin/env bash

if [ "$1" != --detached ] && systemd-run --user --scope --quiet true &>/dev/null; then
    exec systemd-run --user --scope --quiet bash "$0" --detached
fi

rm -f "${XDG_RUNTIME_DIR:-/tmp}/serpantinumd.lock" "${XDG_RUNTIME_DIR:-/tmp}/serpantinumd.pid" /tmp/serpantinumd.lock /tmp/serpantinumd.pid 2>/dev/null

if command -v systemctl &>/dev/null; then
    systemctl --user stop graphical-session.target 2>/dev/null
    systemctl --user stop graphical-session-pre.target 2>/dev/null
fi

if command -v dinitctl &>/dev/null; then
    dinitctl --user stop graphical-session 2>/dev/null
fi

sleep 0.2

session=""
if [ -S "$NIRI_SOCKET" ]; then session=niri
elif [ -S "$MANGO_INSTANCE_SIGNATURE" ]; then session=mango
elif [ -n "$UMBRIEL_SOCKET" ]; then session=umbriel
elif [ -S "$SWAYSOCK" ]; then session=sway
elif [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then session=Hyprland
elif [ -n "$WAYFIRE_SOCKET" ]; then session=wayfire
elif [ -n "$RIVER_SOCKET" ]; then session=river
else
    for name in Hyprland niri sway mango wayfire river; do
        if pgrep -u "$UID" -x "$name" &>/dev/null; then
            session="$name"
            break
        fi
    done
fi

pid=""
case "$session" in
    niri) pid="${NIRI_SOCKET%.sock}"; pid="${pid##*.}" ;;
    sway) pid="${SWAYSOCK%.sock}"; pid="${pid##*.}" ;;
    Hyprland) read -r pid < "$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/hyprland.lock" ;;
esac 2>/dev/null

terminate() {
    if [[ "$pid" =~ ^[0-9]+$ ]]; then
        kill -TERM "$pid" 2>/dev/null
    else
        pkill -u "$UID" -SIGTERM -x "$session" 2>/dev/null
    fi
}

case "$session" in
    umbriel)
        umbriel msg session-quit skip-confirmation 2>/dev/null || \
        umbriel msg session-quit 2>/dev/null
        ;;
    Hyprland)
        [ "$(hyprctl dispatch 'hl.dsp.exit()' 2>/dev/null)" = ok ] || \
        [ "$(hyprctl dispatch exit 2>/dev/null)" = ok ] || \
        terminate
        ;;
    niri)
        niri msg action quit --skip-confirmation 2>/dev/null || \
        niri msg action quit 2>/dev/null || \
        terminate
        ;;
    sway)
        swaymsg exit 2>/dev/null || \
        terminate
        ;;
    mango)
        mmsg dispatch quit 2>/dev/null || \
        terminate
        ;;
    wayfire)
        wayfire-msg -c exit 2>/dev/null || \
        terminate
        ;;
    river)
        riverctl exit 2>/dev/null || \
        terminate
        ;;
    *)
        if command -v loginctl &>/dev/null; then
            loginctl terminate-session "${XDG_SESSION_ID:-self}" 2>/dev/null || \
            loginctl terminate-user "$USER" 2>/dev/null
        fi
        ;;
esac
