#!/usr/bin/env bash

bundled="$1"
plugins_dir="$2"
lock="$3"
nix_lock="$4"

emit() {
    local dir="$1" entry="$2" real
    real="$(realpath "$dir" 2>/dev/null)" || real="$dir"
    local manifest_file="$dir/serpantinum-plugin.json"
    local manifest=null error="" catalogue=null i18n
    if [ -f "$manifest_file" ]; then
        if ! manifest="$(jq -ce 'if type == "object" then . else error("not an object") end' "$manifest_file" 2>/dev/null)"; then
            manifest=null
            error="invalid manifest"
        fi
    else
        error="missing manifest"
    fi
    if [ "$manifest" != null ]; then
        i18n="$(jq -r 'if (.i18n | type) == "string" then .i18n else empty end' <<< "$manifest")"
        case "$i18n" in
            ""|/*|*..*) ;;
            *)
                if [ -f "$dir/$i18n/en.json" ]; then
                    catalogue="$(jq -c . "$dir/$i18n/en.json" 2>/dev/null)"
                fi
                ;;
        esac
    fi
    [ -n "$catalogue" ] || catalogue=null
    jq -nc \
        --arg dir "$dir" \
        --arg real "$real" \
        --argjson entry "$entry" \
        --argjson manifest "$manifest" \
        --arg error "$error" \
        --argjson catalogue "$catalogue" \
        '$entry + {dir: $dir, realDir: $real, manifest: $manifest, error: $error, catalogue: $catalogue}'
}

{
    if [ -n "$bundled" ] && [ -d "$bundled" ]; then
        for dir in "$bundled"/*/; do
            [ -f "${dir}serpantinum-plugin.json" ] || continue
            name="$(basename "$dir")"
            case "$name" in
                _*) continue ;;
            esac
            emit "${dir%/}" '{"source":"bundled"}'
        done
    fi
    if [ -n "$lock" ] && [ -f "$lock" ]; then
        while IFS= read -r entry; do
            id="$(jq -r '.id' <<< "$entry")"
            case "$id" in
                ""|*/*|.*) continue ;;
            esac
            [ -f "$plugins_dir/$id/serpantinum-plugin.json" ] || continue
            emit "$plugins_dir/$id" "$entry"
        done < <(jq -c '(.plugins // {}) | to_entries[] | .value + {id: .key}' "$lock" 2>/dev/null)
    fi
    if [ -n "$nix_lock" ] && [ -f "$nix_lock" ]; then
        while IFS= read -r entry; do
            id="$(jq -r '.id' <<< "$entry")"
            case "$id" in
                ""|*/*|.*) continue ;;
            esac
            dir="$(jq -r --arg d "$plugins_dir/$id" '.dir // $d' <<< "$entry")"
            [ -f "$dir/serpantinum-plugin.json" ] || continue
            emit "${dir%/}" "$(jq -c '. + {source: "nix"}' <<< "$entry")"
        done < <(jq -c '(.plugins // {}) | to_entries[] | .value + {id: .key}' "$nix_lock" 2>/dev/null)
    fi
} | jq -cs '{items: .}'
