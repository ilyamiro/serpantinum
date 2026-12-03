#!/usr/bin/env bash
QUERY="$1"
SESSION="$2"
SEARCH_DIR="$3"
CACHE_DIR="$4"
RUN_DIR="$5"
LOG_DIR="$6"
DDG_SCRIPT="$7"
PROVIDER="${8:-ddg}"
SCREEN_W="${9:-1920}"
SCREEN_H="${10:-1080}"

mkdir -p "$LOG_DIR" "$RUN_DIR" "$SEARCH_DIR" "$CACHE_DIR"

export PATH=$PATH:/usr/local/bin:/usr/bin:/bin:/run/current-system/sw/bin:$HOME/.nix-profile/bin:$HOME/.local/bin

echo 'stop' > "$RUN_DIR/ddg_search_control"
pkill -TERM -f "[s]earch_worker.py" 2>/dev/null || true
pkill -TERM -f "[g]et_(ddg|wallhaven)_links.py" 2>/dev/null || true

SCRIPT_DIR="$(dirname "$(realpath "$0")")"
if [ -f "$SCRIPT_DIR/search_worker.py" ]; then
    python3 -u "$SCRIPT_DIR/search_worker.py" \
        --query "$QUERY" \
        --session "$SESSION" \
        --provider "$PROVIDER" \
        --search-dir "$SEARCH_DIR" \
        --cache-dir "$CACHE_DIR" \
        --run-dir "$RUN_DIR" \
        --width "$SCREEN_W" \
        --height "$SCREEN_H" >/dev/null 2>&1 &
elif [ -f "$DDG_SCRIPT" ]; then
    bash "$DDG_SCRIPT" "$QUERY" "$SESSION" "$PROVIDER" "$SCREEN_W" "$SCREEN_H" >/dev/null 2>&1 &
fi
