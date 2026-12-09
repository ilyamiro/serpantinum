#!/usr/bin/env bash

source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/config.sh"
source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/i18n.sh"

lat="$1"
lon="$2"

if [[ -z "$lat" || -z "$lon" ]]; then
    exit 1
fi

now=$(date +%s)

geo_lang="$(get_current_language)"
case "$geo_lang" in
    ua) geo_lang="uk" ;;
    zh_tw) geo_lang="zh-TW" ;;
esac

pick_place() {
    jq -r 'def place: strings | split(";")[0] | gsub("^\\s+|\\s+$"; "") | select(. != "" and ascii_downcase != "unknown"); first(('"$2"') | place) // ""' <<<"$1" 2>/dev/null
}

geo_lat="$(awk -v v="$lat" 'BEGIN { printf "%.2f", v }')"
geo_lon="$(awk -v v="$lon" 'BEGIN { printf "%.2f", v }')"

bdc="$(curl -sL --max-time 10 "https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=${geo_lat}&longitude=${geo_lon}&localityLanguage=${geo_lang}")"
city="$(pick_place "$bdc" '.city, .locality')"
region="$(pick_place "$bdc" '.principalSubdivision')"
country="$(pick_place "$bdc" '.countryName')"
code="$(pick_place "$bdc" '.countryCode | strings | ascii_upcase')"

if [[ -z "$city" ]]; then
    nom="$(curl -sL --max-time 10 -A "serpantinum-location/1.0" "https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=10&lat=${geo_lat}&lon=${geo_lon}&accept-language=${geo_lang}")"
    city="$(pick_place "$nom" '.address | .city, .town, .village, .municipality, .hamlet, .county')"
    [[ -z "$region" ]] && region="$(pick_place "$nom" '.address | .state, .region')"
    [[ -z "$country" ]] && country="$(pick_place "$nom" '.address.country')"
    [[ -z "$code" ]] && code="$(pick_place "$nom" '.address.country_code | strings | ascii_upcase')"
fi

[[ -z "$city" ]] && city="$region"

tz_url="https://api.open-meteo.com/v1/forecast?latitude=${lat}&longitude=${lon}&timezone=auto"
tz_req="$(curl -s --max-time 10 "$tz_url")" || tz_req="$(curl -s --max-time 10 --connect-to "api.open-meteo.com:443:open-meteo.com:443" "$tz_url")"
tz="$(echo "$tz_req" | jq -r '.timezone // empty' 2>/dev/null)"
[[ -z "$tz" ]] && tz="$(get_setting "general" '{}' | jq -r '.location.timezone // empty' 2>/dev/null)"
[[ -z "$tz" ]] && tz="UTC"

json="$(jq -n \
    --arg lat "$lat" \
    --arg lon "$lon" \
    --arg city "$city" \
    --arg region "$region" \
    --arg country "$country" \
    --arg code "$code" \
    --arg tz "$tz" \
    --argjson ts "$now" \
    '{
        latitude: ($lat|tonumber),
        longitude: ($lon|tonumber),
        city: $city,
        region: $region,
        country_name: $country,
        country_code: $code,
        timezone: $tz,
        source: "manual",
        updated_at: $ts
    }')"

gen="$(get_setting "general" '{}')"
updated="$(echo "$gen" | jq --argjson loc "$json" '.location = $loc')"
set_setting "general" "$updated"
"$(dirname "$(realpath "${BASH_SOURCE[0]}")")/weather.sh" --getdata >/dev/null 2>&1 &
