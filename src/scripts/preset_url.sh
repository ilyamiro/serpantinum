#!/usr/bin/env bash

if [[ "${BASH_SOURCE[0]}" == */* ]]; then
    SCRIPT_DIR="$(cd -- "${BASH_SOURCE[0]%/*}" 2>/dev/null && pwd -P)"
else
    SCRIPT_DIR="$(pwd -P)"
fi

source "$SCRIPT_DIR/caching.sh" 2>/dev/null || true

arg="$1"
qs="${SERPANTINUM_QUICKSHELL:-quickshell}"
command -v "$qs" >/dev/null 2>&1 || exit 1

percent_decode() {
    local escaped="${1//\\/\\\\}"
    printf '%b' "${escaped//%/\\x}"
}

ipc() {
    if [[ -n "$MAIN_QML" ]]; then
        exec "$qs" -p "$MAIN_QML" ipc call presets "$@" >/dev/null 2>&1
    fi
    exec "$qs" ipc call presets "$@" >/dev/null 2>&1
}

if [[ "$arg" == serpantinum://preset/* ]]; then
    id="${arg#serpantinum://preset/}"
    id="${id%%[/?#]*}"
    [[ "$id" =~ ^[a-z0-9]{6,32}$ ]] || exit 1
    ipc install "$id"
fi

path="$arg"
if [[ "$path" == file://* ]]; then
    path="${path#file://}"
    [[ "$path" == /* ]] || path="/${path#*/}"
    path="$(percent_decode "$path"; printf x)"
    path="${path%x}"
fi

[[ "${path,,}" == *.serp.zip ]] || exit 1
path="$(realpath -e -- "$path" 2>/dev/null)" || exit 1
[[ -f "$path" ]] || exit 1
ipc installFile "$path"
