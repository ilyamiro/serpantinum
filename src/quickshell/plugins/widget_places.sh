#!/usr/bin/env bash

widgets_dir="$1"
places="$2"
known="$3"

write() {
    printf '%s\n' "$2" > "$1.tmp.$$" && mv "$1.tmp.$$" "$1"
}

for layout in "$widgets_dir"/*/layout.json; do
    [ -f "$layout" ] || continue
    monitor="$(basename "$(dirname "$layout")")"
    stored="$(jq -c 'objects' "$places" 2>/dev/null)"
    [ -n "$stored" ] || stored="{}"
    result="$(jq -c --arg monitor "$monitor" --argjson known "$known" --argjson stored "$stored" '
        def running: .wType as $type | $known | index([$type]) != null;
        def gone: ((.wType // "") | startswith("p:")) and (running | not);
        arrays
        | to_entries as $all
        | ($stored[$monitor] // []) as $old
        | [$all[] | select(.value | gone) | {index: .key, widget: .value}] as $taken
        | [$all[].value | select(gone | not)] as $kept
        | [$old[] | select(.widget | running)] as $back
        | {
            changed: (($taken | length) + ($back | length) > 0),
            layout: (reduce ($back | sort_by(.index))[] as $b ($kept; .[:$b.index] + [$b.widget] + .[$b.index:])),
            stored: ($stored + {($monitor): (($old - $back) + $taken)})
        }' "$layout" 2>/dev/null)"
    [ "$(jq -r '.changed' <<< "$result")" = true ] || continue
    write "$places" "$(jq -c '.stored' <<< "$result")" && write "$layout" "$(jq -c '.layout' <<< "$result")"
done
