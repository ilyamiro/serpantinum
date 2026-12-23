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
source "$SCRIPT_DIR/i18n.sh"

qs_ensure_cache "weather"

export LC_ALL=C

cache_dir="$QS_CACHE_WEATHER"
json_file="${cache_dir}/weather.json"
raw_file="${cache_dir}/forecast_raw.json"
aqi_file="${cache_dir}/air_quality_raw.json"
view_dir="$cache_dir"
if [[ -n "${XDG_RUNTIME_DIR:-}" && -n "${QS_RUN_WEATHER:-}" ]]; then
    view_dir="$QS_RUN_WEATHER"
fi
view_file="${view_dir}/view_id"

VERBOSE=false
ACTION=""
DIRECTION=""
LOC_ARG=""
UNIT_ARG=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --verbose|-v)
            VERBOSE=true
            shift
            ;;
        --location)
            LOC_ARG="$2"
            shift 2 || shift
            ;;
        --unit)
            UNIT_ARG="$2"
            shift 2 || shift
            ;;
        --getdata|--json|--view-listener|--icon|--temp|--hex|--current-icon|--current-temp|--current-hex)
            ACTION="$1"
            shift
            ;;
        --nav)
            ACTION="$1"
            DIRECTION="$2"
            shift 2 || shift
            ;;
        *)
            if [[ -z "$ACTION" ]]; then
                ACTION="$1"
            fi
            shift
            ;;
    esac
done

log_debug() {
    if [[ "$VERBOSE" == "true" ]]; then
        echo -e "\e[1;34m[WEATHER-DEBUG]\e[0m $1" >&2
    fi
}

mkdir -p "${cache_dir}"

STALE_LIMIT=86400

get_weather_i18n_json() {
    local lang_file="${I18N_DIR}/${1}.json"
    [[ -f "$lang_file" ]] || lang_file="${I18N_DIR}/en.json"
    jq -s '((.[0].weather // {}) * (.[1].weather // {})) as $w | ($w.desc // {}) + {days: ($w.days // {}), months: ($w.months // {})}' "${I18N_DIR}/en.json" "$lang_file"
}

keep_mtime() {
    local mtime=""
    [ -f "$json_file" ] && mtime=$(stat -c %Y "$json_file")
    "$@"
    [ -n "$mtime" ] && touch -d "@$mtime" "$json_file"
}

SETTINGS_LOADED=false
SETTINGS_INTERVAL=1800
SETTINGS_LANG=""
SETTINGS_UNIT=""
SETTINGS_LOC_JSON=""
SETTINGS_LOC_LAT=""
SETTINGS_LOC_LON=""
SETTINGS_LOC_TZ=""
SETTINGS_LOC_TS=""

load_general_settings() {
    if [[ "$SETTINGS_LOADED" == "true" ]]; then
        return
    fi
    SETTINGS_LOADED=true
    _config_ensure_settings
    local parsed
    parsed=$(jq -r '
        (.general // {}) as $g |
        ($g.location // null) as $l |
        [
            ((($g.weatherInterval // 30) | tonumber? // 30) * 60 | if . < 60 then 1800 else floor end | tostring),
            ($g.language // ""),
            ($g.weatherUnit // ""),
            (if $l != null then ($l.latitude // "" | tostring) else "" end),
            (if $l != null then ($l.longitude // "" | tostring) else "" end),
            (if $l != null then ($l.timezone // "") else "" end),
            (if $l != null then ($l.updated_at // 0 | tostring) else "" end),
            (if $l != null then ($l | tojson) else "" end)
        ] | join("\u001f")
    ' "$CONFIG_SETTINGS_JSON" 2>/dev/null)
    if [[ -n "$parsed" ]]; then
        IFS=$'\x1f' read -r SETTINGS_INTERVAL SETTINGS_LANG SETTINGS_UNIT SETTINGS_LOC_LAT SETTINGS_LOC_LON SETTINGS_LOC_TZ SETTINGS_LOC_TS SETTINGS_LOC_JSON <<< "$parsed"
    fi
    [[ "$SETTINGS_INTERVAL" =~ ^[0-9]+$ ]] || SETTINGS_INTERVAL=1800
}

UNIT="${UNIT_ARG:-${WEATHER_UNIT:-}}"
if [[ -z "$UNIT" ]]; then
    load_general_settings
    UNIT="${SETTINGS_UNIT:-${OPENWEATHER_UNIT:-metric}}"
fi
log_debug "Using weather unit profile: $UNIT"

case "$UNIT" in
    "imperial") UNIT_SYM="°F" ;;
    "standard") UNIT_SYM="K" ;;
    *) UNIT_SYM="°C" ;;
esac

current_lang() {
    if [[ "${SERPANTINUM_INSTALLER:-0}" == "1" && -n "${_I18N_INSTALLER_LANG:-}" ]]; then
        printf '%s' "$_I18N_INSTALLER_LANG"
        return
    fi
    load_general_settings
    if [[ -n "$SETTINGS_LANG" && "$SETTINGS_LANG" != "null" && -f "${I18N_DIR}/${SETTINGS_LANG}.json" ]]; then
        printf '%s' "$SETTINGS_LANG"
        return
    fi
    detect_system_language
}

write_if_changed() {
    local dst="$1" tmp="$2"
    if [[ -f "$dst" ]] && cmp -s "$tmp" "$dst"; then
        rm -f "$tmp"
        return 0
    fi
    mv -f "$tmp" "$dst"
}

get_location() {
    if [[ -n "$LOC_ARG" && "$LOC_ARG" != "null" && "$LOC_ARG" != "{}" ]]; then
        echo "$LOC_ARG"
        return
    fi
    load_general_settings
    local loc_json="$SETTINGS_LOC_JSON"

    if [[ -z "$loc_json" || "$loc_json" == "null" ]]; then
        if [[ "$VERBOSE" == "true" ]]; then
            loc_json="$("${SCRIPT_DIR}/location.sh" --verbose)"
        else
            loc_json="$("${SCRIPT_DIR}/location.sh")"
        fi
    fi
    echo "$loc_json"
}

write_dummy_data() {
    log_debug "Writing fallback dummy data to $json_file"
    local lang i18n_json today_ymd tmp_out
    lang="$(current_lang)"
    i18n_json="$(get_weather_i18n_json "$lang")"
    today_ymd="$(date +%Y-%m-%d)"
    tmp_out="${json_file}.tmp.$$"
    jq -n \
        --arg today "$today_ymd" \
        --arg lang "$lang" \
        --arg unit "$UNIT" \
        --arg unit_sym "$UNIT_SYM" \
        --argjson i18n "$i18n_json" '
        ($today | strptime("%Y-%m-%d") | mktime) as $base |
        ($i18n.offline // "weather.desc.offline") as $offline_desc |
        {
            latitude: 0.0,
            longitude: 0.0,
            location_updated_at: 0,
            lang: $lang,
            unit: $unit,
            unit_sym: $unit_sym,
            offline: true,
            current_icon: "",
            current_hex: "#cdd6f4",
            forecast: [
                range(0; 5) as $i |
                ($base + ($i * 86400)) as $ts |
                ($ts | strftime("%a") | ascii_downcase) as $wd_short |
                ($ts | strftime("%A") | ascii_downcase) as $wd_full |
                ($ts | strftime("%b") | ascii_downcase) as $mon_short |
                {
                    id: ($i | tostring),
                    day: ($i18n.days[$wd_short] // $wd_short),
                    day_full: ($i18n.days[$wd_full] // $wd_full),
                    date: (($ts | strftime("%d")) + " " + ($i18n.months[$mon_short] // $mon_short)),
                    icon: "",
                    hex: "#cdd6f4",
                    desc: $offline_desc,
                    hourly: []
                }
            ]
        }
    ' > "$tmp_out" && write_if_changed "$json_file" "$tmp_out" || rm -f "$tmp_out"
}

mark_offline_if_stale() {
    if [ ! -f "$json_file" ]; then
        write_dummy_data
        return
    fi
    local fetched_at age
    fetched_at=$(jq -r '.fetched_at // 0' "$json_file" 2>/dev/null)
    [[ -z "$fetched_at" || "$fetched_at" == "null" ]] && fetched_at=0
    age=$(( $(date +%s) - fetched_at ))
    if [ $age -ge $STALE_LIMIT ]; then
        log_debug "Cached forecast is older than $STALE_LIMIT seconds. Switching to offline data."
        write_dummy_data
    fi
}

curl_meteo() {
    local url="$1" host response status
    host="${url#https://}"
    host="${host%%/*}"
    response=$(curl -s --fail-with-body --connect-timeout 5 --max-time 15 "$url")
    status=$?
    if [[ $status -ne 0 && $status -ne 22 ]]; then
        log_debug "Direct request to ${host} failed with curl exit ${status}, retrying through open-meteo.com..."
        response=$(curl -s --fail-with-body --connect-timeout 5 --max-time 15 --connect-to "${host}:443:open-meteo.com:443" "$url")
        status=$?
    fi
    printf '%s' "$response"
    return $status
}

get_data() {
    log_debug "Entering get_data routine..."
    if [[ -z "$LOC_ARG" || "$LOC_ARG" == "null" || "$LOC_ARG" == "{}" ]]; then
        load_general_settings
    fi
    if [[ ( -z "$LOC_ARG" || "$LOC_ARG" == "null" || "$LOC_ARG" == "{}" ) && -n "$SETTINGS_LOC_JSON" && "$SETTINGS_LOC_JSON" != "null" ]]; then
        lat="$SETTINGS_LOC_LAT"
        lon="$SETTINGS_LOC_LON"
        tz="$SETTINGS_LOC_TZ"
        loc_ts="$SETTINGS_LOC_TS"
    else
        loc_json=$(get_location)
        local loc_fields
        loc_fields=$(printf '%s' "$loc_json" | jq -r '[(.latitude // "" | tostring), (.longitude // "" | tostring), (.timezone // ""), (.updated_at // 0 | tostring)] | join("\u001f")' 2>/dev/null)
        IFS=$'\x1f' read -r lat lon tz loc_ts <<< "$loc_fields"
    fi

    [[ -z "$lat" || "$lat" == "null" ]] && lat="0.0"
    [[ -z "$lon" || "$lon" == "null" ]] && lon="0.0"
    [[ -z "$tz" || "$tz" == "null" ]] && tz="auto"
    [[ -z "$loc_ts" || "$loc_ts" == "null" ]] && loc_ts=0

    log_debug "Resolved coordinates -> Lat: $lat, Lon: $lon, Timezone: $tz"

    case "$UNIT" in
        "imperial")
            OM_TEMP_UNIT="&temperature_unit=fahrenheit"
            OM_WIND_UNIT="&wind_speed_unit=mph"
            ;;
        *)
            OM_TEMP_UNIT=""
            OM_WIND_UNIT=""
            ;;
    esac

    forecast_url="https://api.open-meteo.com/v1/forecast?latitude=${lat}&longitude=${lon}&timezone=${tz}&current=temperature_2m,weather_code,is_day&hourly=temperature_2m,apparent_temperature,precipitation_probability,weather_code,relative_humidity_2m,wind_speed_10m,precipitation,snowfall,visibility,wind_gusts_10m,uv_index&daily=sunrise,sunset&past_days=1${OM_TEMP_UNIT}${OM_WIND_UNIT}"
    aqi_url="https://air-quality-api.open-meteo.com/v1/air-quality?latitude=${lat}&longitude=${lon}&timezone=${tz}&current=us_aqi&hourly=us_aqi"
    log_debug "Constructed Open-Meteo Target URL: $forecast_url"

    local f_tmp="${raw_file}.tmp.$$"
    local a_tmp="${aqi_file}.tmp.$$"
    local f_pid a_pid curl_status=0 aqi_status=0

    log_debug "Executing parallel curl payload fetches..."
    ( curl_meteo "$forecast_url" > "$f_tmp" ) &
    f_pid=$!
    ( curl_meteo "$aqi_url" > "$a_tmp" ) &
    a_pid=$!

    wait "$f_pid" || curl_status=$?
    wait "$a_pid" || aqi_status=$?
    log_debug "Curl exit status code: $curl_status (aqi: $aqi_status)"

    local forecast_ok=true
    if [[ ! -s "$f_tmp" ]]; then
        forecast_ok=false
    elif [ $curl_status -eq 22 ] && jq -e '.error' "$f_tmp" >/dev/null 2>&1; then
        log_debug "Open-Meteo explicitly returned an API validation error: $(jq -c '.reason // .' "$f_tmp")"
        forecast_ok=false
    elif [ $curl_status -ne 0 ]; then
        log_debug "Network error during forecast download."
        forecast_ok=false
    fi

    if [[ "$forecast_ok" != "true" ]]; then
        rm -f "$f_tmp" "$a_tmp"
        log_debug "Raw API data is empty. Reverting to dummy data structures."
        mark_offline_if_stale
        return
    fi

    printf '\n' >> "$f_tmp"
    write_if_changed "$raw_file" "$f_tmp"

    if [[ $aqi_status -eq 0 && -s "$a_tmp" ]] && jq -e '.hourly.us_aqi' "$a_tmp" >/dev/null 2>&1; then
        printf '\n' >> "$a_tmp"
        write_if_changed "$aqi_file" "$a_tmp"
    else
        rm -f "$a_tmp" "$aqi_file"
    fi

    fetched_at=$(date +%s)
    process_forecast
}

process_forecast() {
    local lang i18n_json is_kelvin=false processed_json tmp_out
    [[ "$UNIT" == "standard" ]] && is_kelvin=true
    lang="$(current_lang)"
    i18n_json="$(get_weather_i18n_json "$lang")"

    jq_filter='
      def wmo_map(code; is_day):
        if code == 0 then
          if is_day == 1 then {icon: "", hex: "#f9e2af", desc: $i18n.sunny}
          else {icon: "", hex: "#cba6f7", desc: $i18n.clear} end
        elif code >= 1 and code <= 3 then {icon: "", hex: "#bac2de", desc: $i18n.cloudy}
        elif code == 45 or code == 48 then {icon: "󰖑", hex: "#84afdb", desc: $i18n.mist}
        elif (code >= 51 and code <= 57) or (code >= 61 and code <= 67) or (code >= 80 and code <= 82) then {icon: "󰖗", hex: "#74c7ec", desc: $i18n.rainy}
        elif (code >= 71 and code <= 77) or code == 85 or code == 86 then {icon: "", hex: "#cdd6f4", desc: $i18n.snow}
        elif code == 95 or code == 96 or code == 99 then {icon: "", hex: "#f9e2af", desc: $i18n.storm}
        else {icon: "", hex: "#cdd6f4", desc: $i18n.unknown} end;

      def fmt_t(t):
        if t == null then "0.0" else
          ((if $is_kelvin then t + 273.15 else t end * 10 | round) / 10) |
          (if . == 0 then 0 else . end) | tostring | 
          (if contains(".") then . else . + ".0" end)
        end;

      (.) as $root |
      ($root.current.weather_code) as $c_code |
      ($root.current.is_day) as $c_day |
      wmo_map($c_code; $c_day) as $c_map |

      ($root.current.time | split("T")[0]) as $today |

      (
        [
          range(0; $root.hourly.time | length) as $idx |
          select(($root.hourly.time[$idx] | split("T")[0]) >= $today) | {
            time_raw: $root.hourly.time[$idx],
            temp: $root.hourly.temperature_2m[$idx],
            feels_like: $root.hourly.apparent_temperature[$idx],
            pop: $root.hourly.precipitation_probability[$idx],
            humidity: $root.hourly.relative_humidity_2m[$idx],
            wind: $root.hourly.wind_speed_10m[$idx],
            code: $root.hourly.weather_code[$idx]
          }
        ] | group_by(.time_raw | split("T")[0]) | .[0:5] | 
        [
          range(0; length) as $day_idx | .[$day_idx] as $day_hours |
          ($day_hours[0].time_raw | split("T")[0] | strptime("%Y-%m-%d") | mktime) as $day_ts |
          ($day_ts | strftime("%a") | ascii_downcase) as $wd_short |
          ($day_ts | strftime("%A") | ascii_downcase) as $wd_full |
          ($day_ts | strftime("%b") | ascii_downcase) as $mon_short |
          
          ([$day_hours[].temp] | max) as $max_t |
          ([$day_hours[].temp] | min) as $min_t |
          ([$day_hours[].feels_like] | max) as $feels_t |
          ([$day_hours[].pop] | max) as $pop_max |
          ($day_hours[0].time_raw | split("T")[0]) as $day_key |
          (($root.daily.time // []) | index($day_key)) as $d_idx |
          (if $d_idx == null then null else ($root.daily.sunrise[$d_idx] // null) end) as $sunrise_raw |
          (if $d_idx == null then null else ($root.daily.sunset[$d_idx] // null) end) as $sunset_raw |
          ([$day_hours[].wind] | max | round) as $wind_max |
          (([$day_hours[].humidity] | add / length) | round) as $humidity_avg |
          
          ($day_hours[12].code // $day_hours[0].code) as $d_code |
          wmo_map($d_code; 1) as $d_map |
          
          [
            range(0; $day_hours | length) | select(. % 3 == 0) as $h_idx |
            $day_hours[$h_idx] |
            (.time_raw | split("T")[1]) as $t_str |
            ($t_str | split(":")[0] | tonumber) as $hour_num |
            (if $hour_num >= 6 and $hour_num <= 18 then 1 else 0 end) as $slot_day |
            wmo_map(.code; $slot_day) as $s_map |
            {
              time: $t_str,
              pop: (.pop // 0),
              temp: fmt_t(.temp),
              icon: $s_map.icon,
              hex: $s_map.hex,
              code: .code,
              is_day: $slot_day
            }
          ] as $hourly_slots |

          {
            id: ($day_idx | tostring),
            day: ($i18n.days[$wd_short] // $wd_short),
            day_full: ($i18n.days[$wd_full] // $wd_full),
            date: (($day_ts | strftime("%d")) + " " + ($i18n.months[$mon_short] // $mon_short)),
            max: fmt_t($max_t),
            min: fmt_t($min_t),
            feels_like: fmt_t($feels_t),
            wind: ($wind_max | tostring),
            humidity: ($humidity_avg | tostring),
            pop: ($pop_max | tostring),
            sunrise: ($sunrise_raw | if . == null then null else split("T")[1] end),
            sunset: ($sunset_raw | if . == null then null else split("T")[1] end),
            icon: $d_map.icon,
            hex: $d_map.hex,
            code: $d_code,
            desc: $d_map.desc,
            hourly: $hourly_slots
          }
        ]
      ) as $forecast |

      {
        latitude: ($lat | tonumber),
        longitude: ($lon | tonumber),
        location_updated_at: ($loc_ts | tonumber),
        fetched_at: ($fetched_at | tonumber),
        lang: $lang,
        unit: $unit,
        unit_sym: $unit_sym,
        current_temp: fmt_t($root.current.temperature_2m),
        current_temp_formatted: (fmt_t($root.current.temperature_2m) + $unit_sym),
        current_icon: $c_map.icon,
        current_hex: $c_map.hex,
        current_code: $c_code,
        current_is_day: $c_day,
        forecast: $forecast
      }
    '

    if [[ "$VERBOSE" == "true" ]]; then
        processed_json=$(jq --arg lat "$lat" --arg lon "$lon" --arg loc_ts "$loc_ts" --arg fetched_at "$fetched_at" --arg lang "$lang" --arg unit "$UNIT" --arg unit_sym "$UNIT_SYM" --argjson is_kelvin "$is_kelvin" --argjson i18n "$i18n_json" "$jq_filter" "$raw_file" 2>&1)
        jq_status=$?
        log_debug "jq computation exit status code: $jq_status"
        if [ $jq_status -ne 0 ]; then
            log_debug "jq compiler encountered an error processing data: $processed_json"
            processed_json=""
        fi
    else
        processed_json=$(jq --arg lat "$lat" --arg lon "$lon" --arg loc_ts "$loc_ts" --arg fetched_at "$fetched_at" --arg lang "$lang" --arg unit "$UNIT" --arg unit_sym "$UNIT_SYM" --argjson is_kelvin "$is_kelvin" --argjson i18n "$i18n_json" "$jq_filter" "$raw_file" 2>/dev/null)
    fi

    if [ ! -z "$processed_json" ]; then
        log_debug "Successfully completed dataset restructuring. Committing payload to disk: $json_file"
        tmp_out="${json_file}.tmp.$$"
        printf '%s\n' "$processed_json" > "$tmp_out"
        write_if_changed "${json_file}" "$tmp_out"
    else
        log_debug "Data filtering phase returned an empty payload. Retaining dummy block."
        mark_offline_if_stale
    fi
}

if [[ "$ACTION" == "--getdata" ]]; then
    get_data

elif [[ "$ACTION" == "--json" ]]; then
    load_general_settings
    CACHE_LIMIT="$SETTINGS_INTERVAL"
    PENDING_RETRY_LIMIT=3600

    if [[ ( -z "$LOC_ARG" || "$LOC_ARG" == "null" || "$LOC_ARG" == "{}" ) && -n "$SETTINGS_LOC_JSON" && "$SETTINGS_LOC_JSON" != "null" ]]; then
        cur_lat="$SETTINGS_LOC_LAT"
        cur_lon="$SETTINGS_LOC_LON"
        cur_loc_updated="$SETTINGS_LOC_TS"
    else
        loc_json=$(get_location)
        cur_loc_fields=$(printf '%s' "$loc_json" | jq -r '[(.latitude // "" | tostring), (.longitude // "" | tostring), (.updated_at // 0 | tostring)] | join("\u001f")' 2>/dev/null)
        IFS=$'\x1f' read -r cur_lat cur_lon cur_loc_updated <<< "$cur_loc_fields"
    fi

    [[ -z "$cur_lat" || "$cur_lat" == "null" ]] && cur_lat="0.0"
    [[ -z "$cur_lon" || "$cur_lon" == "null" ]] && cur_lon="0.0"
    [[ -z "$cur_loc_updated" || "$cur_loc_updated" == "null" ]] && cur_loc_updated=0

    if [ -f "$json_file" ]; then
        cached_fields=$(jq -r '[
            (.unit // ""),
            (.location_updated_at // 0 | tostring),
            (.latitude // "" | tostring),
            (.longitude // "" | tostring),
            (.lang // ""),
            ((.offline // false) | tostring),
            (.fetched_at // 0 | tostring)
        ] | join("\u001f")' "$json_file" 2>/dev/null)
        IFS=$'\x1f' read -r cached_unit cached_loc_updated cached_lat cached_lon cached_lang cached_offline cached_fetched_at <<< "$cached_fields"

        if [[ "$cached_unit" != "$UNIT" || "$cached_loc_updated" != "$cur_loc_updated" || "$cached_lat" != "$cur_lat" || "$cached_lon" != "$cur_lon" ]]; then
            log_debug "Location or unit mismatch. Refreshing immediately..."
            get_data
            cat "$json_file"
            exit 0
        fi

        active_lang="$(current_lang)"
        if [[ "$cached_lang" != "$active_lang" ]]; then
            if [[ "$cached_offline" == "true" ]]; then
                log_debug "Language changed. Rewriting offline data..."
                keep_mtime write_dummy_data
            elif [ -f "$raw_file" ]; then
                log_debug "Language changed. Translating cached forecast..."
                lat="$cached_lat"
                lon="$cached_lon"
                loc_ts="$cached_loc_updated"
                fetched_at="${cached_fetched_at:-0}"
                keep_mtime process_forecast
            else
                log_debug "Language changed and no cached forecast. Refreshing immediately..."
                get_data
            fi
        fi

        file_time=$(stat -c %Y "$json_file")
        current_time=$(date +%s)
        diff=$((current_time - file_time))
        log_debug "JSON cache file age: $diff seconds (Limit: $CACHE_LIMIT)"
        if [[ "$cached_offline" == "true" ]]; then
            log_debug "Cache contains offline dummy data. Retry limit check: $diff vs $PENDING_RETRY_LIMIT"
            if [ $diff -gt $PENDING_RETRY_LIMIT ]; then
                log_debug "Wiping and updating background cache due to stale offline marker."
                touch "$json_file"
                get_data &
            fi
        else
            if [ $diff -ge $((CACHE_LIMIT - 60)) ]; then
                log_debug "Cache exceeded normal limit. Launching background fetch..."
                touch "$json_file"
                get_data &
            fi
        fi
        cat "$json_file"
    else
        log_debug "Cache file not found. Running foreground get_data..."
        get_data
        cat "$json_file"
    fi

elif [[ "$ACTION" == "--view-listener" ]]; then
    mkdir -p "$view_dir"
    if [ ! -f "$view_file" ]; then echo "0" > "$view_file"; fi
    tail -F "$view_file"

elif [[ "$ACTION" == "--nav" ]]; then
    mkdir -p "$view_dir"
    if [ ! -f "$view_file" ]; then echo "0" > "$view_file"; fi
    current=$(cat "$view_file")
    direction="$DIRECTION"
    max_idx=4
    if [[ "$direction" == "next" ]]; then
        if [ "$current" -lt "$max_idx" ]; then
            new=$((current + 1))
            echo "$new" > "$view_file"
        fi
    elif [[ "$direction" == "prev" ]]; then
        if [ "$current" -gt 0 ]; then
            new=$((current - 1))
            echo "$new" > "$view_file"
        fi
    fi

elif [[ "$ACTION" == "--icon" ]]; then
    jq -r '.forecast[0].icon' "$json_file"

elif [[ "$ACTION" == "--temp" ]]; then
    t=$(jq -r '.forecast[0].max // empty' "$json_file" 2>/dev/null)
    echo "${t:---}${UNIT_SYM}"

elif [[ "$ACTION" == "--hex" ]]; then
    jq -r '.forecast[0].hex' "$json_file"

elif [[ "$ACTION" == "--current-icon" ]]; then
    icon=$(jq -r '.current_icon // empty' "$json_file" 2>/dev/null)
    if [[ -z "$icon" || "$icon" == "null" ]]; then
        get_data
        icon=$(jq -r '.current_icon' "$json_file")
    fi
    echo "$icon"

elif [[ "$ACTION" == "--current-temp" ]]; then
    t=$(jq -r '.current_temp // empty' "$json_file" 2>/dev/null)
    if [[ -z "$t" || "$t" == "null" ]]; then
        get_data
        t=$(jq -r '.current_temp // "--"' "$json_file")
    fi
    echo "${t}${UNIT_SYM}"

elif [[ "$ACTION" == "--current-hex" ]]; then
    hex=$(jq -r '.current_hex // empty' "$json_file" 2>/dev/null)
    if [[ -z "$hex" || "$hex" == "null" ]]; then
        get_data
        hex=$(jq -r '.current_hex' "$json_file")
    fi
    echo "$hex"
fi
