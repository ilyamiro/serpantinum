#!/usr/bin/env bash

declare -F qs_ensure_cache >/dev/null && return 0

if [ -z "${SERPANTINUM_DIR:-}" ]; then
    _src_path="${BASH_SOURCE[0]}"
    if [[ "$_src_path" == /* && ! -L "$_src_path" ]]; then
        _script_dir="${_src_path%/*}"
        export SERPANTINUM_DIR="${_script_dir%/*}"
    else
        _script_dir="$(dirname "$(realpath "$_src_path")")"
        export SERPANTINUM_DIR="${_script_dir%/*}"
    fi
    unset _src_path _script_dir
fi

export QS_DIR="$SERPANTINUM_DIR/quickshell"
export MAIN_QML="$QS_DIR/Shell.qml"
export IPC_SOCKET="${XDG_RUNTIME_DIR:-/tmp}/serpantinum.sock"

export QS_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/serpantinum"
export QS_STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum"
export QS_RUN_DIR="${QS_RUN_DIR:-${XDG_RUNTIME_DIR:-/tmp}/serpantinum}"
export QS_LOG_DIR="${QS_LOG_DIR:-$QS_RUN_DIR/logs}"
export QS_SETTINGS="${XDG_CONFIG_HOME:-$HOME/.config}/serpantinum/settings.json"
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

if [ "${QS_CACHE_FAST:-0}" = "1" ]; then
    return 0
fi

if [ -d "$QS_DIR" ]; then
    for dir in "$QS_DIR"/*/; do
        [ -d "$dir" ] || continue
        dir_trimmed="${dir%/}"
        WIDGET_NAME="${dir_trimmed##*/}"
        qs_ensure_cache "$WIDGET_NAME"
    done
fi

qs_ensure_cache "focustime"

_versions_dir="${SERPANTINUM_DIR%/*/*}"
if [ -z "${SERPANTINUM_INSTALLER:-}" ] && {
    [[ "$_versions_dir" != */versions ]] ||
    [ ! -e "${_versions_dir%/*}/current" ] ||
    [ "$SERPANTINUM_DIR" -ef "${_versions_dir%/*}/current/src" ]
}; then
    ver=""
    if [ -f "$SERPANTINUM_DIR/version.txt" ]; then
        read -r ver < "$SERPANTINUM_DIR/version.txt" 2>/dev/null
    elif [ -f "${SERPANTINUM_DIR%/*}/version.txt" ]; then
        read -r ver < "${SERPANTINUM_DIR%/*}/version.txt" 2>/dev/null
    fi
    if [ ! -f "$QS_STATE_DIR/version" ]; then
        [ -z "$ver" ] && ver="${SERPANTINUM_VERSION:-2.0.0}"
        printf 'SERPANTINUM_VERSION="%s"\n' "$ver" > "$QS_STATE_DIR/version"
    elif [ -n "$ver" ]; then
        _ver_match=0
        _prev_ver=""
        _target_line="SERPANTINUM_VERSION=\"$ver\""
        while IFS= read -r _line; do
            if [ "$_line" = "$_target_line" ]; then
                _ver_match=1
                break
            elif [[ "$_line" == SERPANTINUM_VERSION=* ]]; then
                _prev_ver="${_line#SERPANTINUM_VERSION=}"
                _prev_ver="${_prev_ver//\"/}"
                _prev_ver="${_prev_ver//\'/}"
                _prev_ver="${_prev_ver// /}"
            fi
        done < "$QS_STATE_DIR/version"
        if [ "$_ver_match" -eq 0 ]; then
            tmp="$QS_STATE_DIR/version.tmp.$$"
            {
                printf 'SERPANTINUM_VERSION="%s"\n' "$ver"
                [ -n "$_prev_ver" ] && printf 'PREVIOUS_VERSION="%s"\n' "$_prev_ver"
                while IFS= read -r _line; do
                    case "$_line" in
                        SERPANTINUM_VERSION=*|PREVIOUS_VERSION=*) ;;
                        *) printf '%s\n' "$_line" ;;
                    esac
                done < "$QS_STATE_DIR/version"
            } > "$tmp"
            mv -f "$tmp" "$QS_STATE_DIR/version"
        fi
        unset _ver_match _prev_ver _target_line _line
    fi
fi
unset _versions_dir

[ -f "$QS_STATE_DIR/quickactions/palettes.json" ] || printf '[]\n' > "$QS_STATE_DIR/quickactions/palettes.json"
