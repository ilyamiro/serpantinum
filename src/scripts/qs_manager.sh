#!/usr/bin/env bash

if [[ "${BASH_SOURCE[0]}" == */* ]]; then
    SCRIPT_DIR="$(cd -- "${BASH_SOURCE[0]%/*}" 2>/dev/null && pwd -P)"
else
    SCRIPT_DIR="$(pwd -P)"
fi

QS_CACHE_FAST=1 source "$SCRIPT_DIR/caching.sh" 2>/dev/null || true

ACTION="$1"
TARGET="$2"
SUBTARGET="$3"

send_qs_ipc() {
    if [[ -n "$MAIN_QML" ]]; then
        quickshell -p "$MAIN_QML" ipc call main handleCommand "$@" >/dev/null 2>&1
    else
        quickshell ipc call main handleCommand "$@" >/dev/null 2>&1
    fi
}

log_widget_launch() {
    local target="$1"
    [[ -z "$target" ]] && return

    local app_name="$target"
    if command -v serpantinum-core &>/dev/null; then
        case "$target" in
            wallpaper|network|volume|settings|calendar|music|notifications|system)
                if ! command -v t &>/dev/null; then
                    source "$SCRIPT_DIR/config.sh" 2>/dev/null || true
                    source "$SCRIPT_DIR/i18n.sh" 2>/dev/null || true
                fi
                if command -v t &>/dev/null; then
                    case "$target" in
                        wallpaper) app_name="$(t "widgets.wallpaper.name")" ;;
                        network) app_name="$(t "widgets.network.name")" ;;
                        volume) app_name="$(t "widgets.volume.name")" ;;
                        settings) app_name="$(t "widgets.guide.name")" ;;
                        calendar) app_name="$(t "widgets.calendar.name")" ;;
                        music) app_name="$(t "widgets.music.name")" ;;
                        notifications) app_name="$(t "widgets.notifications.name")" ;;
                        system) app_name="$(t "widgets.system.name")" ;;
                    esac
                fi
                ;;
        esac
        serpantinum-core launcher log "$target" >/dev/null 2>&1 &
        if [[ -n "$app_name" && "$app_name" != "$target" && "$app_name" != "widgets."* ]]; then
            serpantinum-core launcher log "$app_name" >/dev/null 2>&1 &
        fi
    fi
}

if [[ "$ACTION" == "workspace" ]]; then
    if [[ "$2" =~ ^[0-9]+$ ]]; then
        ACTION="$2"
        TARGET="$3"
        SUBTARGET="$4"
    elif [[ "$3" =~ ^[0-9]+$ ]]; then
        ACTION="$3"
        TARGET="$2"
        SUBTARGET="$4"
    elif [[ "$4" =~ ^[0-9]+$ ]]; then
        ACTION="$4"
        TARGET="$2"
        SUBTARGET="$3"
    else
        ACTION="$2"
        TARGET="$3"
        SUBTARGET="$4"
    fi
fi

if [[ "$ACTION" =~ ^[0-9]+$ ]]; then
    if (( ACTION < 1 )); then
        exit 0
    fi

    DE="${XDG_CURRENT_DESKTOP:-${DESKTOP_SESSION:-}}"
    DE="${DE,,}"

    if [[ "$DE" == *"niri"* ]] || [[ -n "${NIRI_SOCKET:-}" ]]; then
        if [[ "$TARGET" == "move" ]]; then
            niri msg action move-window-to-workspace "$ACTION" >/dev/null 2>&1 &
        else
            niri msg action focus-workspace "$ACTION" >/dev/null 2>&1 &
        fi
    elif [[ "$DE" == *"mango"* ]] || [[ -n "${MANGO_INSTANCE_SIGNATURE:-}" ]]; then
        if [[ "$TARGET" == "move" ]]; then
            { mmsg dispatch "tag,$ACTION" && mmsg dispatch "view,$ACTION"; } >/dev/null 2>&1 &
        else
            mmsg dispatch "view,$ACTION" >/dev/null 2>&1 &
        fi
    elif [[ "$DE" == *"umbriel"* ]] || [[ -n "${UMBRIEL_SOCKET:-}" ]]; then
        if [[ "$TARGET" == "move" ]]; then
            { umbriel msg window-move-to-workspace --index "$ACTION" 2>/dev/null || umbriel msg window-move-to-workspace "$ACTION" 2>/dev/null || umbriel msg "window-move-to-workspace:$ACTION"; } >/dev/null 2>&1 &
        else
            { umbriel msg workspace-switch --index "$ACTION" 2>/dev/null || umbriel msg workspace-switch "$ACTION" 2>/dev/null || umbriel msg "workspace-switch:$ACTION"; } >/dev/null 2>&1 &
        fi
    elif [[ "$DE" == *"sway"* ]] || [[ -n "${SWAYSOCK:-}" ]]; then
        if [[ "$TARGET" == "move" ]]; then
            swaymsg move container to workspace number "$ACTION" >/dev/null 2>&1 &
        else
            swaymsg workspace number "$ACTION" >/dev/null 2>&1 &
        fi
    else
        if [[ "$TARGET" == "move" ]]; then
            { [ "$(hyprctl dispatch movetoworkspace "$ACTION" 2>/dev/null)" = ok ] || hyprctl dispatch 'hl.dsp.window.move({ workspace = "'"$ACTION"'" })' >/dev/null 2>&1; } &
        else
            { [ "$(hyprctl dispatch workspace "$ACTION" 2>/dev/null)" = ok ] || hyprctl dispatch 'hl.dsp.focus({ workspace = "'"$ACTION"'" })' >/dev/null 2>&1; } &
        fi
    fi

    send_qs_ipc "close" "" "" &

    exit 0
fi

if [ -n "${QS_RUN_NETWORK:-}" ]; then
    QS_NETWORK_RUN="$QS_RUN_NETWORK"
elif [ -n "${XDG_RUNTIME_DIR:-}" ]; then
    QS_NETWORK_RUN="$QS_RUN_DIR/network"
else
    QS_NETWORK_RUN="${QS_CACHE_NETWORK:-$QS_CACHE_DIR/network}"
fi
NETWORK_MODE_FILE="$QS_NETWORK_RUN/mode"

if [[ "$ACTION" == "close" ]]; then
    send_qs_ipc "close" "" ""
    exit 0
fi

if [[ ( "$ACTION" == "open" || "$ACTION" == "toggle" ) && "$TARGET" == "autohide" ]]; then
    echo "qs_manager: 'msg $ACTION autohide' is deprecated, use 'msg bar autohide' instead" >&2
    ACTION="bar"
fi

case "$ACTION $TARGET" in
    "notifications clear"|"network airplane"|"bar autohide")
        send_qs_ipc "$ACTION" "$TARGET" ""
        exit 0
        ;;
esac

if [[ "$ACTION" == "guide" || "$ACTION" == "settings" ]]; then
    [[ "$ACTION" == "guide" ]] && echo "qs_manager: 'guide' is deprecated, use 'settings' instead" >&2
    SUBTARGET="$TARGET"
    TARGET="settings"
    ACTION="open"
fi

if [[ ( "$ACTION" == "open" || "$ACTION" == "toggle" ) && ( "$TARGET" == "settings" || "$TARGET" == "guide" ) ]]; then
    [[ "$TARGET" == "guide" ]] && echo "qs_manager: 'guide' is deprecated, use 'settings' instead" >&2
    log_widget_launch "settings" &
    exec bash "$SCRIPT_DIR/settings.sh" "$ACTION" "$SUBTARGET"
fi

if [[ "$ACTION" == "open" || "$ACTION" == "toggle" ]]; then
    log_widget_launch "$TARGET" &
    case "$TARGET" in
        network)
            [[ -d "$QS_NETWORK_RUN" ]] || mkdir -p "$QS_NETWORK_RUN"
            [[ -n "$SUBTARGET" ]] && echo "$SUBTARGET" > "$NETWORK_MODE_FILE"
            ;;
        wallpaper)
            WP_CACHE="${QS_CACHE_WALLPAPER:-$QS_CACHE_DIR/wallpaper}"
            [[ -n "$WP_CACHE" && -d "$WP_CACHE/thumbs" ]] && rm -rf "$WP_CACHE/thumbs" &
            SUBTARGET=""
            ;;
    esac
    send_qs_ipc "$ACTION" "$TARGET" "$SUBTARGET"
    exit 0
fi
