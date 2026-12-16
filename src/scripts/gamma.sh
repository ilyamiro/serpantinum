#!/usr/bin/env bash
set -euo pipefail

TEMP_MIN=1000
TEMP_MAX=10000
DAY_TEMP=6500
FALLBACK_DAY_START="06:30"
FALLBACK_NIGHT_START="19:00"
GAMMARELAY_PATTERN='^([^ ]*/)?wl-gammarelay-rs( |$)'

VERBOSE=0
ARGS=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        -v|--verbose)
            VERBOSE=1
            shift
            ;;
        *)
            ARGS+=("$1")
            shift
            ;;
    esac
done

if [[ ${#ARGS[@]} -gt 0 ]]; then
    set -- "${ARGS[@]}"
else
    set --
fi

log() {
    if [[ "$VERBOSE" -eq 1 ]]; then
        echo "[verbose] $*" >&2
    fi
}

usage() {
    local help_dir="${SERPANTINUM_DIR:+$SERPANTINUM_DIR/scripts}"
    [ -f "$help_dir/cli_help.sh" ] || help_dir="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
    set +eu
    source "$help_dir/i18n.sh"
    source "$help_dir/cli_help.sh"
    cli_help gamma >&2
    exit 1
}

gamma() {
    if [[ "$VERBOSE" -eq 1 ]]; then
        serpantinum-gamma "$@"
    else
        serpantinum-gamma "$@" 2>/dev/null
    fi
}

gamma_installed() {
    if ! command -v serpantinum-gamma >/dev/null 2>&1; then
        log "serpantinum-gamma is not installed."
        return 1
    fi
}

gamma_running() {
    gamma_installed 2>/dev/null || return 1
    local rc=0
    serpantinum-gamma running >/dev/null 2>&1 || rc=$?
    if [[ "$rc" -eq 2 ]]; then
        serpantinum-gamma status >/dev/null 2>&1
        return $?
    fi
    return "$rc"
}

is_zero_coords() {
    [[ "$1" =~ ^-?0+(\.0+)?$ && "$2" =~ ^-?0+(\.0+)?$ ]]
}

target_args() {
    local output="${1:-}"
    TARGET=()
    if [[ -n "$output" ]]; then
        TARGET=(--output "$output")
    fi
}

gamma_start() {
    gamma_installed || return 1
    gamma_running && return 0

    if pgrep -f "$GAMMARELAY_PATTERN" >/dev/null 2>&1; then
        log "Stopping wl-gammarelay-rs, which holds the gamma control."
        pkill -TERM -f "$GAMMARELAY_PATTERN" 2>/dev/null || true
        local i=0
        while pgrep -f "$GAMMARELAY_PATTERN" >/dev/null 2>&1 && (( i < 50 )); do
            sleep 0.02
            i=$((i+1))
        done
    fi

    log "Starting serpantinum-gamma."
    gamma start
}

gamma_stop() {
    command -v serpantinum-gamma >/dev/null 2>&1 || return 0
    log "Stopping serpantinum-gamma."
    gamma quit
}

gamma_set_manual() {
    local temp="$1" output="${2:-}"
    gamma_start || return 1
    target_args "$output"

    log "Setting manual temperature $temp on ${output:-every output}."
    gamma set "${TARGET[@]}" --temperature "$temp"
}

gamma_set_auto() {
    local temp="$1" output="${2:-}" lat="${3:-0}" lon="${4:-0}"
    gamma_start || return 1
    target_args "$output"

    if is_zero_coords "$lat" "$lon"; then
        gamma location clear || return 1
    else
        gamma location "$lat" "$lon" || return 1
    fi

    log "Following the schedule on ${output:-every output} (night_temp=$temp lat=$lat lon=$lon)."
    gamma fallback "$FALLBACK_DAY_START" "$FALLBACK_NIGHT_START" &&
        gamma auto on "${TARGET[@]}" --day "$DAY_TEMP" --night "$temp"
}

gamma_apply() {
    local lat="$1" lon="$2"
    shift 2
    local specs=("$@")
    [[ ${#specs[@]} -gt 0 ]] || usage

    local needs_start=0 has_auto=0 spec action
    for spec in "${specs[@]}"; do
        if [[ "$spec" == *=* ]]; then
            action="${spec#*=}"
        else
            action="$spec"
        fi
        if [[ "$action" != "reset" ]]; then
            needs_start=1
        fi
        if [[ "$action" == auto:* ]]; then
            has_auto=1
        fi
    done

    if [[ "$needs_start" -eq 0 ]]; then
        gamma_running || return 0
    else
        gamma_start || return 1
    fi

    local opts=()
    if [[ "$has_auto" -eq 1 ]]; then
        if is_zero_coords "$lat" "$lon"; then
            opts+=(--location clear)
        else
            opts+=(--location "$lat,$lon")
        fi
        opts+=(--fallback "$FALLBACK_DAY_START,$FALLBACK_NIGHT_START")
    fi

    local rc=0
    gamma apply "${opts[@]}" "${specs[@]}" || rc=$?
    if [[ "$rc" -ne 2 ]]; then
        return "$rc"
    fi

    local output rest night
    for spec in "${specs[@]}"; do
        if [[ "$spec" == *=* ]]; then
            output="${spec%%=*}"
            action="${spec#*=}"
        else
            output=""
            action="$spec"
        fi
        if [[ "$action" == "reset" ]]; then
            gamma_reset "$output" || return 1
        elif [[ "$action" == auto:* ]]; then
            rest="${action#auto:}"
            night="${rest##*:}"
            gamma_set_auto "$night" "$output" "$lat" "$lon" || return 1
        else
            gamma_set_manual "$action" "$output" || return 1
        fi
    done
}

gamma_reset() {
    local output="${1:-}"
    gamma_running || return 0
    target_args "$output"

    log "Resetting ${output:-every output} to neutral temperature and full brightness."
    gamma reset "${TARGET[@]}"
}

gamma_status() {
    local output="${1:-}"
    if ! gamma_running; then
        echo "stopped"
        return
    fi

    if [[ "$VERBOSE" -eq 1 ]]; then
        target_args "$output"
        local line
        while IFS= read -r line; do
            [[ "$line" == "running" ]] || log "$line"
        done < <(gamma status "${TARGET[@]}" || true)
    fi

    echo "running"
}

[[ $# -ge 1 ]] || usage

CMD="$1"
shift

case "$CMD" in
    set)
        [[ $# -ge 1 ]] || usage
        temp="$1"
        output="${2:-}"
        mode="${3:-manual}"
        lat="${4:-0}"
        lon="${5:-0}"
        if ! [[ "$temp" =~ ^[0-9]+$ ]] || (( temp < TEMP_MIN || temp > TEMP_MAX )); then
            log "Temperature $temp is outside valid range ($TEMP_MIN-$TEMP_MAX)."
            exit 1
        fi
        if ! [[ "$lat" =~ ^-?[0-9]+(\.[0-9]+)?$ ]] || ! [[ "$lon" =~ ^-?[0-9]+(\.[0-9]+)?$ ]]; then
            log "Latitude '$lat' or longitude '$lon' is not a valid number."
            exit 1
        fi
        if [[ "$mode" == "auto" ]]; then
            gamma_set_auto "$temp" "$output" "$lat" "$lon"
        else
            gamma_set_manual "$temp" "$output"
        fi
        ;;
    apply)
        [[ $# -ge 3 ]] || usage
        lat="$1"
        lon="$2"
        shift 2
        if ! [[ "$lat" =~ ^-?[0-9]+(\.[0-9]+)?$ ]] || ! [[ "$lon" =~ ^-?[0-9]+(\.[0-9]+)?$ ]]; then
            log "Latitude '$lat' or longitude '$lon' is not a valid number."
            exit 1
        fi
        gamma_apply "$lat" "$lon" "$@"
        ;;
    reset)
        gamma_reset "${1:-}"
        ;;
    status)
        gamma_status "${1:-}"
        ;;
    start)
        gamma_start
        ;;
    stop)
        gamma_stop
        ;;
    *)
        usage
        ;;
esac
