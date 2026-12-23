#!/usr/bin/env bash
# Puts the Goal desktop widget into the installed serpantinum version.
# Run again after every serpantinum update: the installer replaces the version folder.
#   apply.sh           install the widget
#   apply.sh --revert  remove it
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
patch_file="$here/goal-widget.patch"
current="$(readlink -f "${XDG_DATA_HOME:-$HOME/.local/share}/serpantinum/current")"

if [ ! -d "$current/src/quickshell" ]; then
    echo "serpantinum install not found at $current" >&2
    exit 1
fi

registry="$current/src/quickshell/widgets/WidgetRegistry.qml"
installed=0
grep -q 'faces/goal/GoalFace.qml' "$registry" && installed=1

# Installed files are hardlinks into a content-addressed store. GNU patch writes a new
# file and renames it over the old one, so the store copy stays untouched.
if [ "${1:-}" = "--revert" ]; then
    [ "$installed" = 1 ] || { echo "Goal widget is not installed in $(basename "$current")"; exit 0; }
    patch -d "$current" -p1 -R --dry-run -s < "$patch_file" >/dev/null 2>&1
    patch -d "$current" -p1 -R -s < "$patch_file" 2>&1 | { grep -v "is read-only" || true; }
    rmdir "$current/src/quickshell/widgets/faces/goal" 2>/dev/null || true
    echo "Goal widget removed from $(basename "$current")"
else
    [ "$installed" = 0 ] || { echo "Goal widget is already installed in $(basename "$current")"; exit 0; }
    if ! patch -d "$current" -p1 --dry-run -s < "$patch_file" >/dev/null 2>&1; then
        echo "The patch does not fit this serpantinum version ($(basename "$current"))." >&2
        echo "Nothing was changed. The upstream files moved; the patch needs updating." >&2
        exit 1
    fi
    patch -d "$current" -p1 -s < "$patch_file" 2>&1 | { grep -v "is read-only" || true; }
    echo "Goal widget installed into $(basename "$current")"
fi

command -v serpantinum >/dev/null && serpantinum reload >/dev/null 2>&1 || true
