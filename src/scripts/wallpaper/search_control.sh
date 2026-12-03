#!/usr/bin/env bash
ACTION="$1"
RUN_DIR="$2"

mkdir -p "$RUN_DIR"
echo "$ACTION" > "$RUN_DIR/ddg_search_control"

if [ "$ACTION" = "stop" ]; then
    pkill -TERM -f "[s]earch_worker.py" 2>/dev/null || true
    pkill -TERM -f "[g]et_(ddg|wallhaven)_links.py" 2>/dev/null || true
fi
