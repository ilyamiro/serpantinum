#!/usr/bin/env bash

cli_help_data() {
    case "$1" in
        launch) cat <<'EOF'
<target> [args...]
cli.launch_desc
start [args...]	cli.help.launch.start
EOF
            ;;
        settings) cat <<'EOF'
[open|toggle|close] [tab] [subtab]
cli.settings_desc
[open] [tab] [subtab]	cli.help.settings.open
toggle [tab] [subtab]	cli.help.settings.toggle
close	cli.help.settings.close
EOF
            ;;
        msg) cat <<'EOF'
<action> [target] [subtarget]
cli.msg_desc
workspace <num> [move]	cli.help.msg.workspace
<num> [move]	cli.help.msg.number
open <target> [subtarget]	cli.help.msg.open
toggle <target> [subtarget]	cli.help.msg.toggle
close	cli.help.msg.close
notifications clear	cli.help.notifications_clear
network airplane	cli.help.msg.airplane
bar autohide	cli.help.msg.bar_autohide
@	cli.help.targets
launcher	cli.help.msg.t_launcher
clipboard, clip	cli.help.msg.t_clipboard
network [wifi|ethernet]	cli.help.msg.t_network
volume	cli.help.msg.t_volume
settings [tab]	cli.help.msg.t_settings
calendar	cli.help.msg.t_calendar
music	cli.help.msg.t_music
wallpaper	cli.help.msg.t_wallpaper
notifications	cli.help.msg.t_notifications
system	cli.help.msg.t_system
EOF
            ;;
        plugin) cat <<'EOF'
<command> [args...]
cli.plugin.help.description
list	cli.plugin.help.list
info <id>	cli.plugin.help.info
install <id|owner/repo[@ref]|url> [--yes]	cli.plugin.help.install
update [<id>...] [--check] [--yes]	cli.plugin.help.update
remove <id> [--purge]	cli.plugin.help.remove
enable <id>	cli.plugin.help.enable
disable <id>	cli.plugin.help.disable
permissions <id> [grant|revoke <perm>]	cli.plugin.help.permissions
ipc <id> [<method> [args...]]	cli.plugin.help.ipc
window <id> <window> <open|close|toggle>	cli.plugin.help.window
popup <id> <popup> <open|close|toggle>	cli.plugin.help.popup
link <dir>	cli.plugin.help.link
unlink <id>	cli.plugin.help.unlink
validate <dir>	cli.plugin.help.validate
new <id> [dir]	cli.plugin.help.new
logs <id> [-f]	cli.plugin.help.logs
search [query]	cli.plugin.help.search
!	cli.plugin.help.unchecked_note
EOF
            ;;
        ipc) cat <<'EOF'
<call|show> [args...]
cli.ipc_desc
call <target> <method> [args...]	cli.help.ipc.call
show	cli.help.ipc.show
EOF
            ;;
        kill) printf '\ncli.kill_desc\n' ;;
        restart) printf '\ncli.restart_desc\n' ;;
        config) cat <<'EOF'
<action> [args]
cli.config_desc
get <key> [fallback]	cli.help.config.get
set <key> <value>	cli.help.config.set
dump	cli.help.config.dump
path	cli.help.config.path
edit	cli.help.config.edit
EOF
            ;;
        info) cat <<'EOF'
<topic> [key]
cli.info_desc
notifications [dnd]	cli.help.info.notifications
idle [key]	cli.help.info.idle
dock [enabled|autohide]	cli.help.info.dock
sfx [mute]	cli.help.info.sfx
theme [preset|matugen|apps|presets]	cli.help.info.theme
lang [current|available]	cli.help.info.lang
wallpaper [screen]	cli.help.info.wallpaper
monitors [--json]	cli.help.info.monitors
updates [--json]	cli.help.info.updates
!	cli.help.info.note
EOF
            ;;
        set) cat <<'EOF'
<topic> [setting] [value]
cli.set_desc
notifications dnd [on|off|toggle]	cli.help.set.dnd
idle caffeine [on|off|toggle]	cli.help.set.caffeine
dock enabled [on|off|toggle]	cli.help.set.dock_enabled
dock autohide [on|off|toggle]	cli.help.set.dock_autohide
sfx mute [on|off|toggle]	cli.help.set.sfx_mute
theme matugen [on|off|toggle]	cli.help.set.matugen
theme preset <name>	cli.help.set.preset
theme app <id> [on|off|toggle]	cli.help.set.app
lang <code>	cli.help.set.lang
wallpaper <path> [screen] [transition]	cli.help.set.wallpaper_path
wallpaper <random|next|prev> [screen]	cli.help.set.wallpaper_pick
wallpaper <play|pause> [screen]	cli.help.set.wallpaper_playback
wallpaper clear [screen]	cli.help.set.wallpaper_clear
!	cli.help.set.note_switch
!	cli.help.set.note_screen
!	cli.help.set.note_transition
EOF
            ;;
        trigger) cat <<'EOF'
<topic> <action> [args]
cli.trigger_desc
idle <dim|dpms|lock|suspend>	cli.help.trigger.idle
notifications clear	cli.help.notifications_clear
firstlaunch <trigger|reset>	cli.help.trigger.firstlaunch
theme reload	cli.help.trigger.theme_reload
theme generate <image> [dark|light] [scheme]	cli.help.trigger.theme_generate
EOF
            ;;
        timer) cat <<'EOF'
<action> [duration]
cli.timer_desc
start [duration]	cli.help.timer.start
pause	cli.help.pause
toggle	cli.help.toggle
reset	cli.help.timer.reset
set <duration>	cli.help.timer.set
status [key]	cli.help.timer.status
<duration>	cli.help.duration
EOF
            ;;
        stopwatch) cat <<'EOF'
<action>
cli.stopwatch_desc
start	cli.help.start
pause	cli.help.pause
toggle	cli.help.toggle
lap	cli.help.stopwatch.lap
reset	cli.help.stopwatch.reset
status [key]	cli.help.stopwatch.status
EOF
            ;;
        pomodoro) cat <<'EOF'
<action> [args]
cli.pomodoro_desc
start	cli.help.pomodoro.start
pause	cli.help.pause
toggle	cli.help.toggle
skip	cli.help.pomodoro.skip
set work <5-60>	cli.help.pomodoro.work
set short <1-15>	cli.help.pomodoro.short
set long <5-45>	cli.help.pomodoro.long
set sessions <1-10>	cli.help.pomodoro.sessions
status [key]	cli.help.pomodoro.status
EOF
            ;;
        exit|suspend|hibernate|reboot|poweroff|reload) printf '\ncli.scripts.%s\n' "$1" ;;
        lock) cat <<'EOF'
[--static|--reauth]
cli.scripts.lock
--static	cli.help.lock.static
--reauth	cli.help.lock.reauth
EOF
            ;;
        redactor) cat <<'EOF'
[monitor] [widget]
cli.scripts.redactor
[monitor] [widget]	cli.help.redactor.open
EOF
            ;;
        lock-redactor) cat <<'EOF'
[toggle|open [monitor]|close]
cli.scripts.lock_redactor
toggle	cli.help.lock_redactor.toggle
open [monitor]	cli.help.lock_redactor.open
close	cli.help.lock_redactor.close
EOF
            ;;
        volume) cat <<'EOF'
<action>
cli.scripts.volume
raise	cli.help.volume.raise
lower	cli.help.volume.lower
mute-toggle	cli.help.volume.mute
mic-raise	cli.help.volume.mic_raise
mic-lower	cli.help.volume.mic_lower
mic-toggle	cli.help.volume.mic_mute
EOF
            ;;
        brightness) cat <<'EOF'
[get|set <0-100>|raise|lower|backend]
cli.scripts.brightness
get	cli.help.brightness.get
set <0-100>	cli.help.brightness.set
raise	cli.help.brightness.raise
lower	cli.help.brightness.lower
backend	cli.help.brightness.backend
EOF
            ;;
        weather) cat <<'EOF'
<option>
cli.scripts.weather
--current-temp	cli.help.weather.current_temp
--current-icon	cli.help.weather.current_icon
--current-hex	cli.help.weather.current_hex
--temp	cli.help.weather.temp
--icon	cli.help.weather.icon
--hex	cli.help.weather.hex
--json	cli.help.weather.json
--getdata	cli.help.weather.getdata
--nav <next|prev>	cli.help.weather.nav
--view-listener	cli.help.weather.view_listener
--unit <metric|imperial|standard>	cli.help.weather.unit
--location <json>	cli.help.weather.location
-v, --verbose	cli.help.verbose
EOF
            ;;
        location) cat <<'EOF'
[-r|--refresh] [-v|--verbose]
cli.scripts.location
-r, --refresh	cli.help.location.refresh
-v, --verbose	cli.help.verbose
EOF
            ;;
        location_manual) cat <<'EOF'
<latitude> <longitude>
cli.scripts.location_manual
<latitude> <longitude>	cli.help.location_manual.coords
EOF
            ;;
        screenshot) cat <<'EOF'
[options]
cli.scripts.screenshot
--full	cli.help.screenshot.full
--edit	cli.help.screenshot.edit
--record	cli.help.screenshot.record
--scan-qr	cli.help.screenshot.scan_qr
--ocr	cli.help.screenshot.ocr
--color-picker	cli.help.screenshot.color_picker
--geometry <X,Y WxH>	cli.help.screenshot.geometry
--monitor <name>	cli.help.monitor
--backend <gpu-screen-recorder|wf-recorder>	cli.help.screenshot.backend
--fps <number>	cli.help.screenshot.fps
--quality <medium|high|very_high|ultra>	cli.help.screenshot.quality
--desk-vol <0.0-1.0>	cli.help.screenshot.desk_vol
--desk-mute <true|false>	cli.help.screenshot.desk_mute
--mic-vol <0.0-1.0>	cli.help.screenshot.mic_vol
--mic-mute <true|false>	cli.help.screenshot.mic_mute
--mic-dev <name>	cli.help.screenshot.mic_dev
--copy-color <value>	cli.help.screenshot.copy_color
--color-hex, --color-rgb, --color-hsl <value>	cli.help.screenshot.color_formats
--quiet	cli.help.screenshot.quiet
--source <image>	cli.help.screenshot.source
--crop <X,Y WxH>	cli.help.screenshot.crop
--logical-size <WxH>	cli.help.screenshot.logical_size
!	cli.help.screenshot.note
EOF
            ;;
        colorpicker) cat <<'EOF'
[--monitor <name>]
cli.scripts.colorpicker
--monitor <name>	cli.help.monitor
EOF
            ;;
        gamma) cat <<'EOF'
<action> [args]
cli.scripts.gamma
set <temperature> [output] [manual|auto] [latitude] [longitude]	cli.help.gamma.set
apply <latitude> <longitude> <[output=]action>...	cli.help.gamma.apply
reset [output]	cli.help.gamma.reset
status [output]	cli.help.gamma.status
start	cli.help.gamma.start
stop	cli.help.gamma.stop
-v, --verbose	cli.help.verbose
!	cli.help.gamma.note_output
!	cli.help.gamma.note_schedule
EOF
            ;;
        *) return 1 ;;
    esac
}

cli_help() {
    local cmd="$1" sub="${2:-}"
    local -a lines rows=() notes=()
    mapfile -t lines < <(cli_help_data "$cmd")
    [ "${#lines[@]}" -ge 2 ] || return 1

    local synopsis="${lines[0]}" desc_key="${lines[1]}" line spec key
    local -a matched=()
    if [[ -n "$sub" && "$sub" != -* ]]; then
        for line in "${lines[@]:2}"; do
            spec="${line%%	*}"
            [[ "$spec" == "$sub" || "$spec" == "$sub "* ]] && matched+=("$line")
        done
    fi

    if [ "${#matched[@]}" -gt 0 ]; then
        rows=("${matched[@]}")
        [ "${#matched[@]}" -eq 1 ] && synopsis="${matched[0]%%	*}" || synopsis="$sub ..."
        for line in "${lines[@]:2}"; do
            [[ "${line%%	*}" == "!" ]] && notes+=("${line#*	}")
        done
    else
        for line in "${lines[@]:2}"; do
            if [[ "${line%%	*}" == "!" ]]; then
                notes+=("${line#*	}")
            else
                rows+=("$line")
            fi
        done
    fi

    echo "$(t "cli.usage_label") serpantinum $cmd${synopsis:+ $synopsis}"
    echo ""
    echo "$(t "$desc_key")"

    local width=10
    for line in "${rows[@]}"; do
        spec="${line%%	*}"
        [[ "$spec" == "@" ]] && continue
        (( ${#spec} > width )) && width=${#spec}
    done

    echo ""
    [ "${#rows[@]}" -gt 0 ] && [[ "${rows[0]%%	*}" != "@" ]] && echo "$(t "cli.help.arguments")"
    for line in "${rows[@]}"; do
        spec="${line%%	*}"
        key="${line#*	}"
        if [[ "$spec" == "@" ]]; then
            echo ""
            echo "$(t "$key")"
        else
            printf '  %-*s  %s\n' "$width" "$spec" "$(t "$key")"
        fi
    done
    [ "${#rows[@]}" -gt 0 ] && echo ""

    for key in "${notes[@]}"; do
        echo "$(t "$key")"
    done
    [ "${#notes[@]}" -gt 0 ] && echo ""

    echo "$(t "cli.options")"
    printf '  %-*s  %s\n' "$width" "-h, --help" "$(t "cli.help_desc")"
    return 0
}
