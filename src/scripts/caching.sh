#!/usr/bin/env bash

declare -F qs_ensure_cache >/dev/null && return 0

if [ -z "${SERPANTINUM_DIR:-}" ]; then
    SCRIPT_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
    export SERPANTINUM_DIR="$(dirname "$SCRIPT_DIR")"
fi

export QS_DIR="$SERPANTINUM_DIR/quickshell"
export MAIN_QML="$QS_DIR/Shell.qml"
export IPC_SOCKET="${XDG_RUNTIME_DIR:-/tmp}/serpantinum.sock"

export QS_CACHE_DIR="$HOME/.cache/serpantinum"
export QS_STATE_DIR="$HOME/.local/state/serpantinum"
export QS_RUN_DIR="${XDG_RUNTIME_DIR:-/tmp}/serpantinum"
export QS_LOG_DIR="$QS_RUN_DIR/logs"
export QS_SETTINGS="$HOME/.config/serpantinum/settings.json"
export SERPANTINUM_PLUGINS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/serpantinum/plugins"
export SERPANTINUM_PLUGINS_LOCK="${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum/plugins.lock.json"
export SERPANTINUM_PLUGINS_NIX_LOCK="${XDG_CONFIG_HOME:-$HOME/.config}/serpantinum/plugins.nix.json"
export SERPANTINUM_PLUGINS_STAGING="${XDG_CACHE_HOME:-$HOME/.cache}/serpantinum/plugin-staging"
export SERPANTINUM_PLUGIN_DATA="${XDG_DATA_HOME:-$HOME/.local/share}/serpantinum/plugin-data"
export SERPANTINUM_PLUGIN_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/serpantinum/plugins"
export SERPANTINUM_CORE="${SERPANTINUM_CORE:-serpantinum-core}"

[[ -d "$QS_LOG_DIR" && -d "$QS_CACHE_DIR" && -d "$QS_STATE_DIR" ]] || mkdir -p "$QS_CACHE_DIR" "$QS_STATE_DIR" "$QS_RUN_DIR" "$QS_LOG_DIR"

qs_ensure_cache() {
    local WIDGET_NAME="$1"
    
    local WIDGET_UPPER="${WIDGET_NAME^^}"
    
    local WIDGET_CACHE="$QS_CACHE_DIR/$WIDGET_NAME"
    local WIDGET_STATE="$QS_STATE_DIR/$WIDGET_NAME"
    local WIDGET_RUN="$QS_RUN_DIR/$WIDGET_NAME"
    
    [[ -d "$WIDGET_RUN" && -d "$WIDGET_STATE" && -d "$WIDGET_CACHE" ]] || mkdir -p "$WIDGET_CACHE" "$WIDGET_STATE" "$WIDGET_RUN"
    
    export "QS_CACHE_${WIDGET_UPPER}=$WIDGET_CACHE"
    export "QS_STATE_${WIDGET_UPPER}=$WIDGET_STATE"
    export "QS_RUN_${WIDGET_UPPER}=$WIDGET_RUN"
}

if [ -d "$QS_DIR" ]; then
    for dir in "$QS_DIR"/*/; do
        [ -d "$dir" ] || continue
        
        dir_trimmed="${dir%/}"
        WIDGET_NAME="${dir_trimmed##*/}"
        
        qs_ensure_cache "$WIDGET_NAME"
    done
fi

qs_ensure_cache "focustime"

if [ -z "${SERPANTINUM_INSTALLER:-}" ]; then
    ver=""
    if [ -f "$SERPANTINUM_DIR/version.txt" ]; then
        read -r ver < "$SERPANTINUM_DIR/version.txt" 2>/dev/null
    elif [ -f "$(dirname "$SERPANTINUM_DIR")/version.txt" ]; then
        read -r ver < "$(dirname "$SERPANTINUM_DIR")/version.txt" 2>/dev/null
    fi
    if [ ! -f "$QS_STATE_DIR/version" ]; then
        [ -z "$ver" ] && ver="${SERPANTINUM_VERSION:-2.0.0}"
        echo "SERPANTINUM_VERSION=\"$ver\"" > "$QS_STATE_DIR/version"
    elif [ -n "$ver" ] && ! grep -qxF "SERPANTINUM_VERSION=\"$ver\"" "$QS_STATE_DIR/version"; then
        tmp="$QS_STATE_DIR/version.tmp.$$"
        if grep -q '^SERPANTINUM_VERSION=' "$QS_STATE_DIR/version"; then
            sed "s|^SERPANTINUM_VERSION=.*|SERPANTINUM_VERSION=\"$ver\"|" "$QS_STATE_DIR/version" > "$tmp"
        else
            { echo "SERPANTINUM_VERSION=\"$ver\""; cat "$QS_STATE_DIR/version"; } > "$tmp"
        fi
        mv -f "$tmp" "$QS_STATE_DIR/version"
    fi
fi

[ -f "$QS_STATE_DIR/quickactions/palettes.json" ] || echo "[]" > "$QS_STATE_DIR/quickactions/palettes.json"
