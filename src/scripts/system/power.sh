#!/usr/bin/env bash

case "$1" in
    poweroff)
        systemd_args=(poweroff -i); login1_method=PowerOff; openrc_flag=-p; dinit_action=shutdown ;;
    reboot)
        systemd_args=(reboot); login1_method=Reboot; openrc_flag=-r; dinit_action=reboot ;;
    *)
        echo "usage: ${0##*/} poweroff|reboot" >&2; exit 2 ;;
esac
action="$1"

rm -f "${XDG_RUNTIME_DIR:-/tmp}/serpantinumd.lock" "${XDG_RUNTIME_DIR:-/tmp}/serpantinumd.pid" /tmp/serpantinumd.lock /tmp/serpantinumd.pid 2>/dev/null

if command -v systemctl &>/dev/null && [ -d /run/systemd/system ]; then
    systemctl "${systemd_args[@]}" && exit 0
fi

if command -v loginctl &>/dev/null; then
    loginctl "$action" && exit 0
fi

if command -v dbus-send &>/dev/null; then
    dbus-send --system --print-reply --dest=org.freedesktop.login1 /org/freedesktop/login1 "org.freedesktop.login1.Manager.$login1_method" boolean:true 2>/dev/null && exit 0
fi

if command -v openrc-shutdown &>/dev/null; then
    openrc-shutdown "$openrc_flag" now && exit 0
fi

if command -v dinitctl &>/dev/null; then
    dinitctl "$dinit_action" && exit 0
fi

if command -v "$action" &>/dev/null; then
    "$action"
fi
