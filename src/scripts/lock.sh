#!/usr/bin/env bash

if [ -n "${SERPANTINUM_DIR:-}" ] && [ -f "$SERPANTINUM_DIR/scripts/caching.sh" ]; then
    SCRIPT_DIR="$SERPANTINUM_DIR/scripts"
elif [[ "${BASH_SOURCE[0]}" == /* && ! -L "${BASH_SOURCE[0]}" ]]; then
    SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
else
    SCRIPT_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
fi
QS_CACHE_FAST=1 source "$SCRIPT_DIR/caching.sh"
qs_ensure_cache "lock"

case "$1" in
    --static) action="activateStatic" ;;
    --reauth) action="restartAuth" ;;
    *) action="activate" ;;
esac

quickshell -p $MAIN_QML ipc call lock "$action"
