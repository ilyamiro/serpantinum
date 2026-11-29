#!/usr/bin/env bash

QUERY="$1"
SESSION_ID="${2:-0}"
PROVIDER="${3:-ddg}"
SCREEN_W="${4:-1920}"
SCREEN_H="${5:-1080}"
SCRIPT_DIR="$(dirname "$(realpath "$0")")"

source "$SCRIPT_DIR/../caching.sh"
qs_ensure_cache "wallpaper"

exec python3 -u "$SCRIPT_DIR/search_worker.py" \
    --query "$QUERY" \
    --session "$SESSION_ID" \
    --provider "$PROVIDER" \
    --search-dir "$QS_CACHE_WALLPAPER/search_thumbs" \
    --cache-dir "$QS_CACHE_WALLPAPER" \
    --run-dir "$QS_RUN_WALLPAPER" \
    --width "$SCREEN_W" \
    --height "$SCREEN_H"
