#!/usr/bin/env bash

_art_dir="${BASH_SOURCE[0]%/*}"
[ "$_art_dir" = "${BASH_SOURCE[0]}" ] && _art_dir="."
QS_CACHE_FAST=1 source "$_art_dir/../../scripts/caching.sh"
qs_ensure_cache "music"

TMP_DIR="$QS_RUN_MUSIC/covers"
DEVICE_CACHE="$QS_RUN_MUSIC/device_cache.tsv"

[ -d "$TMP_DIR" ] || mkdir -p "$TMP_DIR"

PLAYER_ID="$1"
RAW_URL="$2"
TITLE="$3"
ARTIST="$4"

if command -v magick >/dev/null 2>&1; then
    IM_CMD="magick"
    IDENTIFY_CMD=(magick identify)
else
    IM_CMD="convert"
    IDENTIFY_CMD=(identify)
fi

if [[ "$RAW_URL" == "data:stdin" ]]; then
    data="$(timeout 5 head -n 1 | head -c 20000000)"
    RAW_URL=""
    if [[ "$data" == data:image/*\;base64,* ]]; then
        payload="${data#*,}"
        read -r sum _ < <(printf '%s' "$payload" | md5sum)
        embedded="$TMP_DIR/embedded_${sum}.img"
        if [ -s "$embedded" ]; then
            RAW_URL="$embedded"
        else
            part="$TMP_DIR/embedded_${sum}.part.$$"
            if printf '%s' "$payload" | base64 -d > "$part" 2>/dev/null && [ -s "$part" ] && mv -f "$part" "$embedded"; then
                RAW_URL="$embedded"
                (cd "$TMP_DIR" 2>/dev/null && ls -1t -- embedded_*.img 2>/dev/null | tail -n +6 | while read -r f; do
                    rm -f -- "$f"
                done
                find . -maxdepth 1 -name 'embedded_*.part.*' -mmin +1 -delete) >/dev/null 2>&1
            else
                rm -f "$part"
            fi
        fi
    fi
    unset data payload
fi

CLEAN_URL="$RAW_URL"
if [[ "$RAW_URL" == file://* ]]; then
    CLEAN_URL="${RAW_URL#file://}"
    [[ "$CLEAN_URL" == *%* ]] && CLEAN_URL="$(printf '%b' "${CLEAN_URL//%/\\x}")"
fi

trackHash=""
if [[ "$RAW_URL" == http* ]]; then
    HASH_KEY="$CLEAN_URL"
    if [[ "$HASH_KEY" =~ (googleusercontent\.com|ggpht\.com) ]]; then
        HASH_KEY="${HASH_KEY%%\=*}"
    elif [[ "$HASH_KEY" =~ (vi|vi_webp)/([^/?&#]+) ]]; then
        HASH_KEY="yt_${BASH_REMATCH[2]}"
    elif [[ "$HASH_KEY" =~ ab67([0-9a-f]{4})0000[0-9a-f]{4}([0-9a-f]+) ]]; then
        HASH_KEY="sp_${BASH_REMATCH[2]}"
    else
        HASH_KEY="${TITLE}_${ARTIST}_${CLEAN_URL}"
    fi
    read -r trackHash _ < <(printf '%s' "$HASH_KEY" | md5sum)
elif [ -n "$CLEAN_URL" ] && [ -f "$CLEAN_URL" ]; then
    file_sig=$(stat -c "%Y_%s" "$CLEAN_URL" 2>/dev/null || stat -f "%m_%z" "$CLEAN_URL" 2>/dev/null || echo "0_0")
    read -r trackHash _ < <(printf '%s' "${PLAYER_ID}_${TITLE}_${ARTIST}_${CLEAN_URL}_${file_sig}" | md5sum)
elif [ -n "$TITLE" ] || [ -n "$ARTIST" ]; then
    read -r trackHash _ < <(printf '%s' "${PLAYER_ID}_${TITLE}_${ARTIST}" | md5sum)
elif [ -n "$CLEAN_URL" ]; then
    read -r trackHash _ < <(printf '%s' "${PLAYER_ID}_${CLEAN_URL}" | md5sum)
fi

FINAL_ART=""
META_PATH=""
COLOR_PATH=""
TEXT_PATH=""

if [ -n "$trackHash" ]; then
    FINAL_ART="$TMP_DIR/${trackHash}_art.jpg"
    META_PATH="$TMP_DIR/${trackHash}_meta.tsv"
    COLOR_PATH="$TMP_DIR/${trackHash}_grad.txt"
    TEXT_PATH="$TMP_DIR/${trackHash}_text.txt"
fi

DISPLAY_ART=""
DISPLAY_GRAD="linear-gradient(45deg, #cba6f7, #89b4fa, #f38ba8, #cba6f7)"
DISPLAY_TEXT="#cdd6f4"
IS_PLACEHOLDER=true
ART_WIDTH=0

CACHE_VALID=false
if [ -n "$FINAL_ART" ] && [ -s "$FINAL_ART" ]; then
    DISPLAY_ART="$FINAL_ART"
    IS_PLACEHOLDER=false
    if [ -s "$META_PATH" ]; then
        IFS=$'\t' read -r ART_WIDTH DISPLAY_GRAD DISPLAY_TEXT < "$META_PATH"
        [[ "$ART_WIDTH" =~ ^[0-9]+$ ]] || ART_WIDTH=0
        [ -n "$DISPLAY_GRAD" ] || DISPLAY_GRAD="linear-gradient(45deg, #cba6f7, #89b4fa, #f38ba8, #cba6f7)"
        [ -n "$DISPLAY_TEXT" ] || DISPLAY_TEXT="#cdd6f4"
    else
        [ -s "$COLOR_PATH" ] && read -r DISPLAY_GRAD < "$COLOR_PATH"
        [ -s "$TEXT_PATH" ] && read -r DISPLAY_TEXT < "$TEXT_PATH"
        ART_WIDTH=$("${IDENTIFY_CMD[@]}" -ping -format "%w" "$FINAL_ART" 2>/dev/null)
        [[ "$ART_WIDTH" =~ ^[0-9]+$ ]] || ART_WIDTH=0
        printf '%s\t%s\t%s\n' "$ART_WIDTH" "$DISPLAY_GRAD" "$DISPLAY_TEXT" > "$META_PATH" 2>/dev/null
    fi

    if [[ "$RAW_URL" == http* ]]; then
        if [ "$ART_WIDTH" -ge 400 ]; then
            CACHE_VALID=true
        fi
    else
        CACHE_VALID=true
    fi
fi

if ! $CACHE_VALID && [ -n "$trackHash" ]; then
    tempArt="$TMP_DIR/${trackHash}_temp_art.$$"
    downloadOk=false
    dlWidth=0

    if [[ "$RAW_URL" == http* ]]; then
        declare -a candidates=()
        if [[ "$RAW_URL" =~ (googleusercontent\.com|ggpht\.com) ]]; then
            base="${RAW_URL%%\=*}"
            candidates=(
                "${base}=w1200-h1200-l90-rj"
                "${base}=s1200"
                "${base}=s0"
                "$RAW_URL"
            )
        elif [[ "$RAW_URL" =~ (vi|vi_webp)/([^/?&#]+) ]]; then
            vid="${BASH_REMATCH[2]}"
            candidates=(
                "https://i.ytimg.com/vi/${vid}/maxresdefault.jpg"
                "https://i.ytimg.com/vi/${vid}/sddefault.jpg"
                "https://i.ytimg.com/vi/${vid}/hq720.jpg"
                "https://i.ytimg.com/vi/${vid}/hqdefault.jpg"
                "$RAW_URL"
            )
        elif [[ "$RAW_URL" =~ ytimg\.com ]]; then
            if [[ "$RAW_URL" =~ ^(.*)(default|hqdefault|mqdefault|sddefault|hq720)\.(jpg|webp)(.*)$ ]]; then
                p1="${BASH_REMATCH[1]}"; p4="${BASH_REMATCH[4]}"
                candidates=(
                    "${p1}maxresdefault.jpg${p4}"
                    "${p1}sddefault.jpg${p4}"
                    "${p1}hq720.jpg${p4}"
                    "${p1}hqdefault.jpg${p4}"
                    "$RAW_URL"
                )
            else
                candidates=("$RAW_URL")
            fi
        elif [[ "$RAW_URL" =~ scdn\.co ]]; then
            if [[ "$RAW_URL" =~ ^(.*ab67)([0-9a-f]{4})0000[0-9a-f]{4}(.*)$ ]]; then
                p1="${BASH_REMATCH[1]}${BASH_REMATCH[2]}0000"; p3="${BASH_REMATCH[3]}"
                candidates=("${p1}b273${p3}" "${p1}1e02${p3}")
            else
                candidates=("$RAW_URL")
            fi
        elif [[ "$RAW_URL" =~ sndcdn\.com ]]; then
            if [[ "$RAW_URL" =~ ^(.*)-(large|t[0-9]+x[0-9]+|mini|tiny|small|badge|crop)\.([a-zA-Z0-9]+)$ ]]; then
                p1="${BASH_REMATCH[1]}"; p3="${BASH_REMATCH[3]}"
                candidates=("${p1}-original.${p3}" "${p1}-t500x500.${p3}" "$RAW_URL")
            else
                candidates=("$RAW_URL")
            fi
        elif [[ "$RAW_URL" =~ mzstatic\.com ]]; then
            if [[ "$RAW_URL" =~ ^(.*/)[0-9]+x[0-9]+[a-z0-9-]*\.(jpg|jpeg|png|webp)(.*)$ ]]; then
                p1="${BASH_REMATCH[1]}"; p2="${BASH_REMATCH[2]}"; p3="${BASH_REMATCH[3]}"
                candidates=("${p1}1400x1400bb.${p2}${p3}" "${p1}1000x1000bb.${p2}${p3}" "$RAW_URL")
            else
                candidates=("$RAW_URL")
            fi
        elif [[ "$RAW_URL" =~ dzcdn\.net ]]; then
            if [[ "$RAW_URL" =~ ^(.*/)[0-9]+x[0-9]+-000000(.*)$ ]]; then
                p1="${BASH_REMATCH[1]}"; p2="${BASH_REMATCH[2]}"
                candidates=("${p1}1000x1000-000000${p2}" "${p1}500x500-000000${p2}" "$RAW_URL")
            else
                candidates=("$RAW_URL")
            fi
        elif [[ "$RAW_URL" =~ bcbits\.com ]]; then
            if [[ "$RAW_URL" =~ ^(.*)_[0-9]+\.jpg$ ]]; then
                p1="${BASH_REMATCH[1]}"
                candidates=("${p1}_10.jpg" "${p1}_0.jpg" "$RAW_URL")
            else
                candidates=("$RAW_URL")
            fi
        elif [[ "$RAW_URL" =~ resources\.tidal\.com ]]; then
            if [[ "$RAW_URL" =~ ^(.*/)[0-9]+x[0-9]+\.jpg$ ]]; then
                p1="${BASH_REMATCH[1]}"
                candidates=("${p1}1280x1280.jpg" "${p1}640x640.jpg" "$RAW_URL")
            else
                candidates=("$RAW_URL")
            fi
        elif [[ "$RAW_URL" =~ (amazon\.com|media-amazon\.com|images-amazon\.com) ]]; then
            if [[ "$RAW_URL" =~ ^(.*)\._[A-Z0-9_,]+_\.(.*)$ ]]; then
                candidates=("${BASH_REMATCH[1]}._SL1400_.${BASH_REMATCH[2]}" "$RAW_URL")
            else
                candidates=("$RAW_URL")
            fi
        else
            candidates=("$RAW_URL")
        fi

        for cand in "${candidates[@]}"; do
            [ -z "$cand" ] && continue
            httpCode=$(curl -s -L --max-time 4 -o "$tempArt" -w "%{http_code}" "$cand" 2>/dev/null)
            if [[ "$httpCode" =~ ^2[0-9][0-9]$ ]] && [ -s "$tempArt" ]; then
                dims=$("${IDENTIFY_CMD[@]}" -ping -format "%w %h" "$tempArt" 2>/dev/null)
                if [ -n "$dims" ]; then
                    read -r dw dh <<< "$dims"
                    if [[ "$cand" =~ ytimg\.com ]] && [ "$dw" = "120" ] && [ "$dh" = "90" ]; then
                        rm -f "$tempArt"
                        continue
                    fi
                    [[ "$dw" =~ ^[0-9]+$ ]] && dlWidth="$dw"
                    downloadOk=true
                    break
                fi
            fi
            rm -f "$tempArt"
        done
    elif [ -n "$CLEAN_URL" ] && [ -f "$CLEAN_URL" ]; then
        dims=$("${IDENTIFY_CMD[@]}" -ping -format "%w" "$CLEAN_URL" 2>/dev/null)
        if [[ "$dims" =~ ^[0-9]+$ ]] && [ "$dims" -gt 0 ]; then
            cp "$CLEAN_URL" "$tempArt" 2>/dev/null && { downloadOk=true; dlWidth="$dims"; }
        elif command -v ffmpeg >/dev/null 2>&1; then
            ffmpeg -y -i "$CLEAN_URL" -an -vcodec copy "$tempArt" >/dev/null 2>&1
            if [ -s "$tempArt" ]; then
                dims=$("${IDENTIFY_CMD[@]}" -ping -format "%w" "$tempArt" 2>/dev/null)
                if [[ "$dims" =~ ^[0-9]+$ ]] && [ "$dims" -gt 0 ]; then
                    downloadOk=true
                    dlWidth="$dims"
                else
                    rm -f "$tempArt"
                fi
            fi
        fi

        if ! $downloadOk; then
            dir="${CLEAN_URL%/*}"
            for img in "$dir/cover.jpg" "$dir/cover.png" "$dir/folder.jpg" "$dir/front.jpg" "$dir/album.jpg" "$dir/Cover.jpg" "$dir/Folder.jpg"; do
                if [ -f "$img" ]; then
                    dims=$("${IDENTIFY_CMD[@]}" -ping -format "%w" "$img" 2>/dev/null)
                    if [[ "$dims" =~ ^[0-9]+$ ]] && [ "$dims" -gt 0 ]; then
                        cp "$img" "$tempArt" 2>/dev/null && { downloadOk=true; dlWidth="$dims"; break; }
                    fi
                fi
            done
        fi
    fi

    if $downloadOk && [ -s "$tempArt" ]; then
        hist=$("$IM_CMD" -define jpeg:size=100x100 "$tempArt" -thumbnail 50x50! -alpha off +dither -quantize RGB -colors 3 -depth 8 -format "%c" histogram:info: 2>/dev/null)
        color_array=()
        while IFS= read -r line; do
            if [[ "$line" =~ (#[0-9A-Fa-f]{6}) ]]; then
                color_array+=("${BASH_REMATCH[1]}")
                [ "${#color_array[@]}" -ge 3 ] && break
            fi
        done <<< "$hist"

        c1=${color_array[0]:-#cba6f7}
        c2=${color_array[1]:-$c1}
        c3=${color_array[2]:-$c1}

        DISPLAY_GRAD="linear-gradient(45deg, $c1, $c2, $c3, $c1)"

        hex="${c1#\#}"
        r=$((16#${hex:0:2}))
        g=$((16#${hex:2:2}))
        b=$((16#${hex:4:2}))

        brightness=$(( (299*r + 587*g + 114*b) / 1000 ))

        if [ "$brightness" -lt 70 ]; then
            textColor="#ffffff"
        elif [ "$brightness" -lt 120 ]; then
            textColor="#fafafa"
        elif [ "$brightness" -lt 170 ]; then
            textColor="#f2f2f2"
        elif [ "$brightness" -lt 210 ]; then
            textColor="#e8e8e8"
        elif [ "$brightness" -lt 235 ]; then
            textColor="#444444"
        else
            textColor="#1e1e2e"
        fi

        ART_WIDTH="$dlWidth"
        printf '%s\t%s\t%s\n' "$ART_WIDTH" "$DISPLAY_GRAD" "$textColor" > "$META_PATH"

        mv -f "$tempArt" "$FINAL_ART"

        DISPLAY_ART="$FINAL_ART"
        DISPLAY_TEXT="$textColor"
        IS_PLACEHOLDER=false

        (cd "$TMP_DIR" 2>/dev/null && ls -1t -- *_art.jpg 2>/dev/null | tail -n +35 | while read -r f; do
            h="${f%_art.jpg}"
            rm -f "${h}_art.jpg" "${h}_meta.tsv" "${h}_grad.txt" "${h}_text.txt"
        done) >/dev/null 2>&1
    else
        rm -f "$tempArt"
    fi
fi

printf -v NOW_TS '%(%s)T' -1
DEVICE_CACHE_OK=false
DEV_ICON="󰓃"
DEV_NAME="Speaker"

if [ -s "$DEVICE_CACHE" ]; then
    IFS=$'\t' read -r CACHE_TS C_ICON C_NAME < "$DEVICE_CACHE"
    if [[ "$CACHE_TS" =~ ^[0-9]+$ ]] && [ $((NOW_TS - CACHE_TS)) -lt 5 ]; then
        DEV_ICON="${C_ICON:-󰓃}"
        DEV_NAME="${C_NAME:-Speaker}"
        DEVICE_CACHE_OK=true
    fi
fi

if ! $DEVICE_CACHE_OK; then
    WP_INSPECT=$(timeout 0.4 wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null)
    NODE_NAME=""
    NODE_DESC=""
    while IFS= read -r line; do
        if [ -z "$NODE_NAME" ] && [[ "$line" == *"node.name"*\"*\"* ]]; then
            tmp="${line#*\"}"
            NODE_NAME="${tmp%%\"*}"
        elif [ -z "$NODE_DESC" ] && [[ "$line" == *"node.description"*\"*\"* ]]; then
            tmp="${line#*\"}"
            NODE_DESC="${tmp%%\"*}"
        fi
        [ -n "$NODE_NAME" ] && [ -n "$NODE_DESC" ] && break
    done <<< "$WP_INSPECT"

    if [[ "$NODE_NAME" == *"bluez"* ]]; then
        DEV_ICON="󰂯"
        DEV_NAME="${NODE_DESC:-Bluetooth Audio}"
    elif [[ "$NODE_NAME" == *"usb"* ]]; then
        DEV_NAME="USB Audio"
    elif [[ "$NODE_NAME" == *"pci"* ]]; then
        DEV_NAME="Speaker"
    elif [ -n "$NODE_DESC" ]; then
        DEV_NAME="$NODE_DESC"
    fi

    printf '%s\t%s\t%s\n' "$NOW_TS" "$DEV_ICON" "$DEV_NAME" > "$DEVICE_CACHE" 2>/dev/null
fi

jq -n -c \
    --argjson artWidth "$ART_WIDTH" \
    --arg grad "$DISPLAY_GRAD" \
    --arg txtColor "$DISPLAY_TEXT" \
    --arg devIcon "$DEV_ICON" \
    --arg devName "$DEV_NAME" \
    --arg finalArt "$DISPLAY_ART" \
    --arg trackHash "$trackHash" \
    --arg playerId "$PLAYER_ID" \
    --arg title "$TITLE" \
    --arg artist "$ARTIST" \
    --arg rawUrl "$RAW_URL" \
    --argjson isPlaceholder "$IS_PLACEHOLDER" \
    '{
        grad: $grad,
        textColor: $txtColor,
        deviceIcon: $devIcon,
        deviceName: $devName,
        artUrl: $finalArt,
        artWidth: $artWidth,
        trackHash: $trackHash,
        playerId: $playerId,
        title: $title,
        artist: $artist,
        rawUrl: $rawUrl,
        isPlaceholder: $isPlaceholder
    }'
