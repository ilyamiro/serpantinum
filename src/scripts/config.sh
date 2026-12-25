#!/usr/bin/env bash

declare -F qs_ensure_cache >/dev/null || {
    if [ -n "${SERPANTINUM_DIR:-}" ] && [ -f "$SERPANTINUM_DIR/scripts/caching.sh" ]; then
        source "$SERPANTINUM_DIR/scripts/caching.sh"
    elif [[ "${BASH_SOURCE[0]}" == /* && ! -L "${BASH_SOURCE[0]}" ]]; then
        source "${BASH_SOURCE[0]%/*}/caching.sh"
    else
        source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/caching.sh"
    fi
}

CONFIG_SETTINGS_JSON="${QS_SETTINGS:-$HOME/.config/serpantinum/settings.json}"

_config_ensure_settings() {
    local dir="."
    if [[ "$CONFIG_SETTINGS_JSON" == */* ]]; then
        dir="${CONFIG_SETTINGS_JSON%/*}"
        : "${dir:=/}"
    fi
    [[ -d "$dir" ]] || mkdir -p "$dir"
    [[ -s "$CONFIG_SETTINGS_JSON" ]] || echo '{}' > "$CONFIG_SETTINGS_JSON"
}

_config_replace() {
    local target="$CONFIG_SETTINGS_JSON"
    if [[ -L "$target" ]]; then
        target="$(readlink -f "$target")"
        [[ -n "$target" && -w "${target%/*}" ]] || target="$CONFIG_SETTINGS_JSON"
    fi
    mv "$1" "$target"
}

_config_apply() {
    _config_ensure_settings
    local tmp="${CONFIG_SETTINGS_JSON}.tmp.$BASHPID"
    (
        flock 9
        if jq "$@" "$CONFIG_SETTINGS_JSON" > "$tmp" 2>/dev/null && [[ -s "$tmp" ]]; then
            _config_replace "$tmp"
        else
            rm -f "$tmp"
            exit 1
        fi
    ) 9>>"$QS_RUN_DIR/settings.lock"
}

get_setting() {
    local key="$1"
    local fallback="${2:-}"
    _config_ensure_settings
    local val
    val="$(jq -r --arg k "$key" 'if has($k) then .[$k] else "__MISSING__" end' "$CONFIG_SETTINGS_JSON" 2>/dev/null)"
    if [[ "$val" == "__MISSING__" || "$val" == "null" ]]; then
        printf '%s' "$fallback"
    else
        printf '%s' "$val"
    fi
}

set_setting() {
    local key="$1"
    local value="$2"

    local json_value
    if echo "$value" | jq -e . > /dev/null 2>&1; then
        json_value="$value"
    else
        json_value="$(jq -Rn --arg v "$value" '$v')"
    fi

    _config_apply --arg k "$key" --argjson v "$json_value" '. + {($k): $v}'
}

update_settings_bulk() {
    _config_apply --argjson patch "$1" '. + $patch'
}
