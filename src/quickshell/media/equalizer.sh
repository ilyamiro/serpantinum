#!/usr/bin/env bash

_eq_dir="${BASH_SOURCE[0]%/*}"
[ "$_eq_dir" = "${BASH_SOURCE[0]}" ] && _eq_dir="."
QS_CACHE_FAST=1 source "$_eq_dir/../../scripts/caching.sh"
qs_ensure_cache "music"

STATE_FILE="$QS_RUN_MUSIC/eq_state.json"
SINK_NAME="serpantinum_sink"
DAEMON_STATE="${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum/audio.state"
TEST_FILE="$QS_RUN_MUSIC/channel_test.wav"
TEST_PID_FILE="$QS_RUN_MUSIC/channel_test.pid"

declare -A PRESETS=(
    [Flat]="0 0 0 0 0 0 0 0 0 0"
    [Bass]="5 7 5 2 1 0 0 0 1 2"
    [Treble]="-2 -1 0 1 2 3 4 5 6 6"
    [Vocal]="-2 -1 1 3 5 5 4 2 1 0"
    [Pop]="2 4 2 0 1 2 4 2 1 2"
    [Rock]="5 4 2 -1 -2 -1 2 4 5 6"
    [Jazz]="3 3 1 1 1 1 2 1 2 3"
    [Classic]="0 1 2 2 2 2 1 2 3 4"
)

seed_from_daemon() {
    local line fields
    [ -r "$DAEMON_STATE" ] || return 1
    read -r line < "$DAEMON_STATE" || return 1
    read -ra fields <<< "$line"
    [ "${fields[0]}" = "set" ] && [ "${#fields[@]}" -ge 16 ] || return 1

    jq -n -c \
        --arg g1 "${fields[1]}" --arg g2 "${fields[2]}" --arg g3 "${fields[3]}" --arg g4 "${fields[4]}" --arg g5 "${fields[5]}" \
        --arg g6 "${fields[6]}" --arg g7 "${fields[7]}" --arg g8 "${fields[8]}" --arg g9 "${fields[9]}" --arg g10 "${fields[10]}" \
        --argjson balance "${fields[11]}" \
        --arg mono "${fields[12]}" \
        --arg swap "${fields[13]}" \
        --arg dynamics "${fields[14]}" \
        --arg dyneq "${fields[16]:-0}" \
        '
        def norm(v): (v | tonumber) as $n | ((if ($n == ($n | floor)) then ($n | floor) else $n end) | tostring);
        [norm($g1), norm($g2), norm($g3), norm($g4), norm($g5), norm($g6), norm($g7), norm($g8), norm($g9), norm($g10)] as $g |
        ($g | join(" ")) as $key |
        ({
            "0 0 0 0 0 0 0 0 0 0": "Flat",
            "5 7 5 2 1 0 0 0 1 2": "Bass",
            "-2 -1 0 1 2 3 4 5 6 6": "Treble",
            "-2 -1 1 3 5 5 4 2 1 0": "Vocal",
            "2 4 2 0 1 2 4 2 1 2": "Pop",
            "5 4 2 -1 -2 -1 2 4 5 6": "Rock",
            "3 3 1 1 1 1 2 1 2 3": "Jazz",
            "0 1 2 2 2 2 1 2 3 4": "Classic"
        }[$key] // "Custom") as $preset |
        {
            "b1": $g[0], "b2": $g[1], "b3": $g[2], "b4": $g[3], "b5": $g[4],
            "b6": $g[5], "b7": $g[6], "b8": $g[7], "b9": $g[8], "b10": $g[9],
            "preset": $preset, "pending": false, "balance": $balance,
            "mono": ($mono == "1"), "swap": ($swap == "1"),
            "dynamics": (if ($dynamics | IN("off", "balanced", "night")) then $dynamics else "off" end),
            "dyneq": ($dyneq == "1")
        }' > "$STATE_FILE.tmp.$$" 2>/dev/null && mv -f "$STATE_FILE.tmp.$$" "$STATE_FILE"
}

if [ ! -s "$STATE_FILE" ] && ! seed_from_daemon; then
    rm -f "$STATE_FILE.tmp.$$"
    printf '{"b1":0,"b2":0,"b3":0,"b4":0,"b5":0,"b6":0,"b7":0,"b8":0,"b9":0,"b10":0,"preset":"Flat","pending":false,"balance":0,"mono":false,"swap":false,"dynamics":"off","dyneq":false}\n' > "$STATE_FILE"
fi

audio_ctl() {
    command -v serpantinum-audio >/dev/null 2>&1 || return 1
    serpantinum-audio ctl "$@" >/dev/null 2>&1 && return 0
    serpantinum-audio start >/dev/null 2>&1 || return 1
    serpantinum-audio ctl "$@" >/dev/null 2>&1
}

JQ_DEFAULTS='.balance //= 0 | .mono //= false | .swap //= false | .dynamics //= "off" | .dyneq //= false'
JQ_APPLY_ARGS='[(.b1, .b2, .b3, .b4, .b5, .b6, .b7, .b8, .b9, .b10 | tonumber), (.balance // 0), (if .mono then 1 else 0 end), (if .swap then 1 else 0 end), (.dynamics // "off"), 0, (if .dyneq then 1 else 0 end)] | map(tostring) | join(" ")'

mutate_and_apply() {
    local filter="$1"
    shift
    local out json_line args_line
    out=$(jq -r "$@" "($JQ_DEFAULTS | $filter) as \$s | (\$s | tojson), (\$s | $JQ_APPLY_ARGS)" "$STATE_FILE" 2>/dev/null) || return 1
    {
        IFS= read -r json_line
        IFS= read -r args_line
    } <<< "$out"
    [ -n "$json_line" ] || return 1
    printf '%s\n' "$json_line" > "$STATE_FILE.tmp.$$" && mv -f "$STATE_FILE.tmp.$$" "$STATE_FILE"
    [ -n "$args_line" ] && audio_ctl set $args_line
    return 0
}

mutate_only() {
    local filter="$1"
    shift
    jq -c "$@" "$JQ_DEFAULTS | $filter" "$STATE_FILE" > "$STATE_FILE.tmp.$$" 2>/dev/null && mv -f "$STATE_FILE.tmp.$$" "$STATE_FILE"
}

proc_start_time() {
    local stat fields
    read -r stat 2>/dev/null < "/proc/$1/stat" || return 1
    read -ra fields <<< "${stat##*) }"
    printf '%s\n' "${fields[19]}"
}

stop_test() {
    if [ -f "$TEST_PID_FILE" ]; then
        local pid="" start=""
        read -r pid start 2>/dev/null < "$TEST_PID_FILE" || true
        if [[ "$pid" =~ ^[0-9]+$ ]] && [ -n "$start" ] &&
           [ "$(proc_start_time "$pid")" = "$start" ]; then
            kill "$pid" >/dev/null 2>&1 || true
        fi
        rm -f "$TEST_PID_FILE"
    fi
}

play_test() {
    stop_test

    if [ ! -s "$TEST_FILE" ]; then
        python3 - "$TEST_FILE" <<'PY'
import array, math, sys, wave

path = sys.argv[1]
rate = 48000
fade_len = rate * 0.015
two_pi_over_rate = 2.0 * math.pi / rate
segments = [(0.75, 660, 0), (0.18, 0, 0), (0.75, 0, 880),
            (0.18, 0, 0), (1.0, 770, 770)]
buf = array.array('h')
for duration, left_hz, right_hz in segments:
    n = int(duration * rate)
    l_step = two_pi_over_rate * left_hz
    r_step = two_pi_over_rate * right_hz
    for i in range(n):
        fade = min(1.0, i / fade_len, (n - i) / fade_len)
        amp = 9000.0 * fade
        buf.append(int(amp * math.sin(l_step * i)) if left_hz else 0)
        buf.append(int(amp * math.sin(r_step * i)) if right_hz else 0)
with wave.open(path, 'wb') as out:
    out.setnchannels(2)
    out.setsampwidth(2)
    out.setframerate(rate)
    out.writeframesraw(buf.tobytes())
PY
    fi

    command -v serpantinum-audio >/dev/null 2>&1 && serpantinum-audio start >/dev/null 2>&1
    local target=()
    if command -v pw-dump >/dev/null 2>&1 &&
       pw-dump Node 2>/dev/null | grep -Fq "\"node.name\": \"$SINK_NAME\""; then
        target=(--target="$SINK_NAME")
    fi

    (
        player_pid=""
        cleanup_test() {
            [ -n "$player_pid" ] && kill "$player_pid" >/dev/null 2>&1 || true
            local cur_pid=""
            read -r cur_pid _ 2>/dev/null < "$TEST_PID_FILE" || true
            if [ "$cur_pid" = "$BASHPID" ]; then
                rm -f "$TEST_PID_FILE"
            fi
        }
        trap cleanup_test EXIT TERM INT
        pw-play "${target[@]}" \
            -P '{"application.id":"serpantinum-audio-test","application.name":"Serpantinum audio test","media.role":"music"}' \
            "$TEST_FILE" >/dev/null 2>&1 &
        player_pid=$!
        wait "$player_pid"
        player_pid=""
    ) &
    printf '%s %s\n' "$!" "$(proc_start_time "$!")" > "$TEST_PID_FILE"
}

cmd=$1
arg1=$2
arg2=$3

case $cmd in
    "get")
        raw="$(<"$STATE_FILE")"
        if [[ "$raw" != *'"balance"'* || "$raw" != *'"dyneq"'* ]]; then
            mutate_only '.'
            raw="$(<"$STATE_FILE")"
        fi
        printf '%s\n' "$raw"
        ;;

    "set_band")
        [[ "$arg1" =~ ^([1-9]|10)$ ]] || exit 1
        mutate_only ".b$arg1 = \$val | .preset = \"Custom\" | .pending = true" --arg val "$arg2"
        ;;

    "set_bands")
        [ "$#" -ge 11 ] || exit 1
        mutate_and_apply \
            '.b1 = $b1 | .b2 = $b2 | .b3 = $b3 | .b4 = $b4 | .b5 = $b5 | .b6 = $b6 | .b7 = $b7 | .b8 = $b8 | .b9 = $b9 | .b10 = $b10 | .preset = "Custom" | .pending = false' \
            --arg b1 "$2" --arg b2 "$3" --arg b3 "$4" --arg b4 "$5" --arg b5 "$6" \
            --arg b6 "$7" --arg b7 "$8" --arg b8 "$9" --arg b9 "${10}" --arg b10 "${11}"
        ;;

    "apply")
        mutate_and_apply '.pending = false'
        ;;

    "set_balance")
        [[ "$arg1" =~ ^-?([0-9]+([.][0-9]*)?|[.][0-9]+)$ ]] || exit 1
        mutate_and_apply '.balance = (if $val < -1 then -1 elif $val > 1 then 1 else $val end)' --argjson val "$arg1"
        ;;

    "set_dyneq")
        [ "$arg1" = "true" ] || [ "$arg1" = "false" ] || exit 1
        mutate_and_apply '.dyneq = $val' --argjson val "$arg1"
        ;;

    "set_mono"|"set_swap")
        [ "$arg1" = "true" ] || [ "$arg1" = "false" ] || exit 1
        key=${cmd#set_}
        mutate_and_apply '.[$key] = $val' --arg key "$key" --argjson val "$arg1"
        ;;

    "set_dynamics")
        case "$arg1" in off|balanced|night) ;; *) exit 1 ;; esac
        mutate_and_apply '.dynamics = $val' --arg val "$arg1"
        ;;

    "reset_audio")
        stop_test
        mutate_and_apply '.balance = 0 | .mono = false | .swap = false | .dynamics = "off"'
        ;;

    "test")
        play_test
        ;;

    "stop_test")
        stop_test
        ;;

    "preset")
        [ -n "${PRESETS[$arg1]:-}" ] || exit 1
        read -r b1 b2 b3 b4 b5 b6 b7 b8 b9 b10 <<< "${PRESETS[$arg1]}"
        mutate_and_apply \
            '.b1 = $b1 | .b2 = $b2 | .b3 = $b3 | .b4 = $b4 | .b5 = $b5 | .b6 = $b6 | .b7 = $b7 | .b8 = $b8 | .b9 = $b9 | .b10 = $b10 | .preset = $p | .pending = false' \
            --arg b1 "$b1" --arg b2 "$b2" --arg b3 "$b3" --arg b4 "$b4" --arg b5 "$b5" \
            --arg b6 "$b6" --arg b7 "$b7" --arg b8 "$b8" --arg b9 "$b9" --arg b10 "$b10" --arg p "$arg1"
        ;;
esac
