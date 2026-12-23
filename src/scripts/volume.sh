#!/usr/bin/env bash

ACTION=$1

case $ACTION in
    raise)
        wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+
        ;;
    lower)
        wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-
        ;;
    mute-toggle)
        wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle
        ;;
    mic-toggle)
        wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle
        ;;
    mic-raise)
        wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SOURCE@ 5%+
        ;;
    mic-lower)
        wpctl set-volume @DEFAULT_AUDIO_SOURCE@ 5%-
        ;;
    *)
        _help_dir="${SERPANTINUM_DIR:+$SERPANTINUM_DIR/scripts}"
        [ -f "$_help_dir/cli_help.sh" ] || _help_dir="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
        source "$_help_dir/i18n.sh"
        source "$_help_dir/cli_help.sh"
        cli_help volume >&2
        exit 1
        ;;
esac
