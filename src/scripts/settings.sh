#!/usr/bin/env bash

if [ -n "${SERPANTINUM_DIR:-}" ] && [ -f "$SERPANTINUM_DIR/scripts/caching.sh" ]; then
    SCRIPT_DIR="$SERPANTINUM_DIR/scripts"
elif [[ "${BASH_SOURCE[0]}" == /* && ! -L "${BASH_SOURCE[0]}" ]]; then
    SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
elif [[ "${BASH_SOURCE[0]}" == */* ]]; then
    SCRIPT_DIR="$(cd -- "${BASH_SOURCE[0]%/*}" 2>/dev/null && pwd -P)"
else
    SCRIPT_DIR="$(pwd -P)"
fi

QS_CACHE_FAST=1 source "$SCRIPT_DIR/caching.sh" 2>/dev/null || true

ACTION="open"
case "$1" in
    open|toggle|close) ACTION="$1"; shift ;;
esac
TAB="$1"
SUBTAB="$2"

if [[ -n "$MAIN_QML" ]]; then
    quickshell -p "$MAIN_QML" ipc call main embeddedSettings "$ACTION" "${TAB}${SUBTAB:+:$SUBTAB}" >/dev/null 2>&1
else
    quickshell ipc call main embeddedSettings "$ACTION" "${TAB}${SUBTAB:+:$SUBTAB}" >/dev/null 2>&1
fi
