#!/usr/bin/env bash

if [ -n "${SERPANTINUM_DIR:-}" ] && [ -f "$SERPANTINUM_DIR/scripts/caching.sh" ]; then
    SCRIPT_DIR="$SERPANTINUM_DIR/scripts"
elif [[ "${BASH_SOURCE[0]}" == /* && ! -L "${BASH_SOURCE[0]}" ]]; then
    SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
else
    SCRIPT_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
fi
QS_CACHE_FAST=1 source "$SCRIPT_DIR/caching.sh"
source "$SCRIPT_DIR/config.sh"

export LC_ALL=C

VERBOSE=false
FORCE_REFRESH=false

for arg in "$@"; do
    if [[ "$arg" == "--verbose" || "$arg" == "-v" ]]; then
        VERBOSE=true
    elif [[ "$arg" == "--refresh" || "$arg" == "-r" ]]; then
        FORCE_REFRESH=true
    fi
done

log_debug() {
    if [[ "$VERBOSE" == "true" ]]; then
        echo -e "\e[1;34m[LOCATION-DEBUG]\e[0m $1" >&2
    fi
}

get_existing_location() {
    _config_ensure_settings
    jq -c '.general.location // empty' "$CONFIG_SETTINGS_JSON" 2>/dev/null
}

save_location() {
    local loc_data="$1"
    local gen
    gen="$(get_setting "general" '{}')"
    local updated
    updated="$(echo "$gen" | jq --argjson loc "$loc_data" '.location = $loc')"
    set_setting "general" "$updated"
    "$SCRIPT_DIR/weather.sh" --getdata >/dev/null 2>&1 &
}

try_ipapi() {
    log_debug "Attempting primary provider: ipapi.co..."
    local resp
    resp="$(curl -s --max-time 5 -H "User-Agent: serpantinum-location/1.0" "https://ipapi.co/json/" 2>/dev/null)"
    if echo "$resp" | jq -e '(.error | not) and .latitude != null and .longitude != null' >/dev/null 2>&1; then
        echo "$resp" | jq -c '{
            ip: (.ip // null),
            latitude: .latitude,
            longitude: .longitude,
            city: (.city // null),
            region: (.region // null),
            region_code: (.region_code // null),
            country_name: (.country_name // null),
            country_code: (.country_code // null),
            postal: (.postal // null),
            timezone: (.timezone // "UTC"),
            utc_offset: (.utc_offset // null),
            currency: (.currency // null),
            languages: (.languages // null),
            asn: (.asn // null),
            org: (.org // null),
            source: "ipapi.co"
        }'
        return 0
    fi
    return 1
}

try_ip_api_com() {
    log_debug "ipapi.co failed or rate-limited. Falling back to ip-api.com..."
    local resp
    resp="$(curl -s --max-time 5 "http://ip-api.com/json/?fields=status,message,query,lat,lon,city,regionName,region,country,countryCode,zip,timezone,currency,as,org" 2>/dev/null)"
    if echo "$resp" | jq -e '.status == "success" and .lat != null and .lon != null' >/dev/null 2>&1; then
        echo "$resp" | jq -c '{
            ip: (.query // null),
            latitude: .lat,
            longitude: .lon,
            city: (.city // null),
            region: (.regionName // null),
            region_code: (.region // null),
            country_name: (.country // null),
            country_code: (.countryCode // null),
            postal: (.zip // null),
            timezone: (.timezone // "UTC"),
            utc_offset: null,
            currency: (.currency // null),
            languages: null,
            asn: (.as // null),
            org: (.org // null),
            source: "ip-api.com"
        }'
        return 0
    fi
    return 1
}

try_ipwhois() {
    log_debug "ip-api.com failed. Falling back to ipwho.is..."
    local resp
    resp="$(curl -s --max-time 5 "https://ipwho.is/" 2>/dev/null)"
    if echo "$resp" | jq -e '.success == true and .latitude != null and .longitude != null' >/dev/null 2>&1; then
        echo "$resp" | jq -c '{
            ip: (.ip // null),
            latitude: .latitude,
            longitude: .longitude,
            city: (.city // null),
            region: (.region // null),
            region_code: (.region_code // null),
            country_name: (.country // null),
            country_code: (.country_code // null),
            postal: (.postal // null),
            timezone: (.timezone.id // "UTC"),
            utc_offset: (.timezone.utc // null),
            currency: (.connection.currency // null),
            languages: null,
            asn: ((.connection.asn | tostring) // null),
            org: (.connection.org // null),
            source: "ipwho.is"
        }'
        return 0
    fi
    return 1
}

fetch_ip_location() {
    local res
    if res="$(try_ipapi)" && [[ -n "$res" ]]; then
        echo "$res"
        return 0
    fi
    if res="$(try_ip_api_com)" && [[ -n "$res" ]]; then
        echo "$res"
        return 0
    fi
    if res="$(try_ipwhois)" && [[ -n "$res" ]]; then
        echo "$res"
        return 0
    fi
    return 1
}

resolve_location() {
    local existing=""
    if [[ "$FORCE_REFRESH" == "false" ]]; then
        _config_ensure_settings
        local loc_fields source updated_at
        loc_fields="$(jq -r '(.general.location // empty) | [(.source // ""), (.updated_at // 0 | tostring), tojson] | join("\u001f")' "$CONFIG_SETTINGS_JSON" 2>/dev/null)"
        if [[ -n "$loc_fields" ]]; then
            IFS=$'\x1f' read -r source updated_at existing <<< "$loc_fields"
            if [[ "$source" == "manual" ]]; then
                echo "$existing"
                return
            fi
            if [[ -n "$existing" && "$existing" != "null" ]]; then
                local current_time diff
                current_time=$(date +%s)
                diff=$((current_time - updated_at))
                log_debug "Found location in config. Age: $diff seconds."
                if [ $diff -lt 86400 ]; then
                    log_debug "Config location is fresh. Returning existing data."
                    echo "$existing"
                    return
                fi
            fi
        fi
    fi

    log_debug "Fetching location details..."
    local raw_loc
    raw_loc="$(fetch_ip_location)"

    if [[ -n "$raw_loc" && "$raw_loc" != "null" ]]; then
        log_debug "Geolocation retrieved successfully."
        local now
        now=$(date +%s)
        local final_loc
        final_loc=$(echo "$raw_loc" | jq --argjson ts "$now" '. + {updated_at: $ts}')
        save_location "$final_loc"
        echo "$final_loc"
    else
        [[ "$FORCE_REFRESH" == "true" ]] && existing="$(get_existing_location)"
        if [[ -n "$existing" && "$existing" != "null" ]]; then
            log_debug "All providers failed. Falling back to existing config location."
            echo "$existing"
        else
            log_debug "No location data or config available. Defaulting to fallback payload."
            local fallback
            fallback='{"latitude": 0.0, "longitude": 0.0, "city": "", "region": "", "country_name": "", "timezone": "UTC", "updated_at": 0}'
            save_location "$fallback"
            echo "$fallback"
        fi
    fi
}


resolve_location
