#!/usr/bin/env bash

prefix="${1:-}"
close_prompt="${2:-}"
shift 2 2>/dev/null || exit 64
[ "$#" -gt 0 ] || exit 64

inner=(bash -c '"$@"; printf "\n%s " "$0"; read -r _' "$close_prompt" "$@")

launch() {
    setsid -f "$@" >/dev/null 2>&1 </dev/null
}

prefix="${prefix#"${prefix%%[![:space:]]*}"}"
prefix="${prefix%"${prefix##*[![:space:]]}"}"
if [ -n "$prefix" ] && command -v "${prefix%% *}" >/dev/null 2>&1; then
    launch bash -c "$prefix $(printf '%q ' "${inner[@]}")"
    exit $?
fi

if [ -n "${TERMINAL:-}" ] && command -v "$TERMINAL" >/dev/null 2>&1; then
    launch "$TERMINAL" -e "${inner[@]}"
    exit $?
fi

if command -v xdg-terminal-exec >/dev/null 2>&1; then
    launch xdg-terminal-exec "${inner[@]}"
    exit $?
fi

for term in kitty foot alacritty ghostty wezterm konsole gnome-terminal kgx xfce4-terminal xterm; do
    command -v "$term" >/dev/null 2>&1 || continue
    case "$term" in
        kitty|foot) launch "$term" "${inner[@]}" ;;
        wezterm) launch wezterm start -- "${inner[@]}" ;;
        gnome-terminal|kgx) launch "$term" -- "${inner[@]}" ;;
        xfce4-terminal) launch xfce4-terminal -x "${inner[@]}" ;;
        *) launch "$term" -e "${inner[@]}" ;;
    esac
    exit $?
done

exit 127
