#!/usr/bin/env bash

detect_init_system() {
    if [[ -d /run/systemd/system ]] || command -v systemctl &>/dev/null; then
        echo "systemd"
    elif command -v openrc-init &>/dev/null || [[ -d /run/openrc ]]; then
        echo "openrc"
    elif command -v dinit &>/dev/null || [[ -d /etc/dinit.d ]]; then
        echo "dinit"
    elif command -v runit &>/dev/null || [[ -d /run/runit ]]; then
        echo "runit"
    elif command -v s6-svscan &>/dev/null; then
        echo "s6"
    else
        echo "generic"
    fi
}

enable_system_service() {
    local svc="$1"
    local init_sys="$2"

    case "$init_sys" in
        systemd)
            sudo systemctl enable --now "$svc.service" 2>/dev/null || sudo systemctl enable -f "$svc.service" 2>/dev/null || sudo systemctl enable "$svc.service" 2>/dev/null || true
            ;;
        openrc)
            sudo rc-update add "$svc" default 2>/dev/null || true
            sudo rc-service "$svc" start 2>/dev/null || true
            ;;
        dinit)
            sudo dinitctl enable "$svc" 2>/dev/null || sudo dinitctl start "$svc" 2>/dev/null || true
            ;;
        runit)
            if [ -d "/etc/sv/$svc" ]; then
                sudo ln -sf "/etc/sv/$svc" /var/service/ 2>/dev/null || true
            fi
            ;;
        s6)
            sudo s6-rc-bundle-update -b add default "$svc" 2>/dev/null || true
            ;;
        *)
            true
            ;;
    esac
}

disable_system_service() {
    local svc="$1"
    local init_sys="$2"

    case "$init_sys" in
        systemd)
            sudo systemctl disable --now "$svc.service" 2>/dev/null || sudo systemctl disable "$svc.service" 2>/dev/null || sudo systemctl disable "$svc" 2>/dev/null || true
            ;;
        openrc)
            sudo rc-service "$svc" stop 2>/dev/null || true
            sudo rc-update del "$svc" default 2>/dev/null || true
            ;;
        dinit)
            sudo dinitctl stop "$svc" 2>/dev/null || true
            sudo dinitctl disable "$svc" 2>/dev/null || true
            ;;
        runit)
            if [ -L "/var/service/$svc" ] || [ -d "/var/service/$svc" ]; then
                sudo rm -f "/var/service/$svc" 2>/dev/null || true
            fi
            ;;
        s6)
            sudo s6-rc-bundle-update -b del default "$svc" 2>/dev/null || true
            ;;
        *)
            true
            ;;
    esac
}

enable_user_service() {
    local svc="$1"
    local init_sys="$2"

    case "$init_sys" in
        systemd)
            systemctl --user daemon-reload 2>/dev/null || true
            systemctl --user enable --now "$svc.service" 2>/dev/null || systemctl --user enable "$svc.service" 2>/dev/null || true
            ;;
        dinit)
            dinitctl --user enable "$svc" 2>/dev/null || dinitctl --user start "$svc" 2>/dev/null || true
            ;;
        *)
            true
            ;;
    esac
}

nm_uses_iwd_backend() {
    local root="${NM_CONFIG_ROOT:-}"
    local backend="" file line val

    for file in \
        "$root/usr/lib/NetworkManager/conf.d"/*.conf \
        "$root/run/NetworkManager/conf.d"/*.conf \
        "$root/etc/NetworkManager/NetworkManager.conf" \
        "$root/etc/NetworkManager/conf.d"/*.conf; do
        [ -f "$file" ] && [ -r "$file" ] || continue
        while IFS= read -r line || [ -n "$line" ]; do
            line="${line%%[#;]*}"
            if [[ "$line" =~ ^[[:space:]]*wifi\.backend[[:space:]]*=[[:space:]]*([^[:space:]]+) ]]; then
                val="${BASH_REMATCH[1]}"
                backend="${val,,}"
            fi
        done < "$file"
    done

    [ "$backend" = "iwd" ]
}

systemd_unit_enabled() {
    local out
    out="$(systemctl is-enabled "$1" 2>/dev/null)" || return 1
    case "$out" in
        enabled|enabled-runtime|"") return 0 ;;
        *) return 1 ;;
    esac
}

systemd_unit_active_or_enabled() {
    systemctl is-active "$1" &>/dev/null || systemd_unit_enabled "$1"
}

systemd_is_conflicting_network_unit() {
    local unit="$1"
    local nm_present="$2"
    local nm_iwd="$3"

    case "$unit" in
        systemd-networkd.service|dhcpcd.service|dhcpcd@*.service|netctl.service|netctl@*.service|netctl-auto@*.service|netctl-ifplugd@*.service|connman.service|wpa_supplicant@*.service|wpa_supplicant-nl80211@*.service|wpa_supplicant-wired@*.service)
            return 0
            ;;
        iwd.service)
            [ "$nm_iwd" != true ]
            return
            ;;
        wpa_supplicant.service)
            [ "$nm_present" != true ]
            return
            ;;
        *)
            return 1
            ;;
    esac
}

systemd_conflicting_network_managers() {
    command -v systemctl &>/dev/null || return 0

    local nm_present=false
    if systemd_unit_active_or_enabled "NetworkManager.service"; then
        nm_present=true
    fi

    local nm_iwd=false
    if [ "$nm_present" = true ] && nm_uses_iwd_backend; then
        nm_iwd=true
    fi

    local -A seen=()
    local -a conflicts=()
    local unit existing prefix skip

    for unit in systemd-networkd.service dhcpcd.service iwd.service netctl.service connman.service wpa_supplicant.service; do
        if systemd_unit_active_or_enabled "$unit" && systemd_is_conflicting_network_unit "$unit" "$nm_present" "$nm_iwd"; then
            if [ -z "${seen[$unit]:-}" ]; then
                seen["$unit"]=1
                conflicts+=("$unit")
            fi
        fi
    done

    while IFS= read -r unit; do
        [ -n "$unit" ] || continue
        if systemd_is_conflicting_network_unit "$unit" "$nm_present" "$nm_iwd"; then
            if [ -z "${seen[$unit]:-}" ]; then
                seen["$unit"]=1
                conflicts+=("$unit")
            fi
        fi
    done < <(systemctl list-units --type=service --state=active,activating --plain --no-legend --no-pager 2>/dev/null | awk '{print $1}')

    while IFS= read -r unit; do
        [ -n "$unit" ] || continue
        if systemd_is_conflicting_network_unit "$unit" "$nm_present" "$nm_iwd"; then
            if [ -n "${seen[$unit]:-}" ]; then
                continue
            fi
            skip=false
            if [[ "$unit" == *@.service ]]; then
                prefix="${unit%@.service}@"
                for existing in "${conflicts[@]}"; do
                    if [[ "$existing" == "${prefix}"*.service ]]; then
                        skip=true
                        break
                    fi
                done
            fi
            if [ "$skip" != true ]; then
                seen["$unit"]=1
                conflicts+=("$unit")
            fi
        fi
    done < <(systemctl list-unit-files --type=service --state=enabled,enabled-runtime --no-legend --no-pager \
        'systemd-networkd.service' 'dhcpcd.service' 'dhcpcd@*.service' 'iwd.service' \
        'netctl.service' 'netctl@*.service' 'netctl-auto@*.service' 'netctl-ifplugd@*.service' \
        'connman.service' 'wpa_supplicant.service' 'wpa_supplicant@*.service' \
        'wpa_supplicant-nl80211@*.service' 'wpa_supplicant-wired@*.service' 2>/dev/null | awk '{print $1}')

    if [ ${#conflicts[@]} -gt 0 ]; then
        printf '%s\n' "${conflicts[@]}"
    fi
}

openrc_unit_present() {
    local svc="$1"
    if command -v rc-service &>/dev/null && rc-service "$svc" status &>/dev/null; then
        return 0
    fi
    if command -v rc-update &>/dev/null && rc-update show 2>/dev/null | grep -Eq "^[[:space:]]*${svc}[[:space:]]*\|"; then
        return 0
    fi
    return 1
}

openrc_conflicting_network_managers() {
    local init_d_dir="${OPENRC_INIT_D_DIR:-/etc/init.d}"
    local nm_present=false
    if openrc_unit_present "NetworkManager"; then
        nm_present=true
    fi

    local nm_iwd=false
    if [ "$nm_present" = true ] && nm_uses_iwd_backend; then
        nm_iwd=true
    fi

    local -A seen=()
    local -a conflicts=()
    local svc

    for svc in dhcpcd connmand connman; do
        if openrc_unit_present "$svc" && [ -z "${seen[$svc]:-}" ]; then
            seen["$svc"]=1
            conflicts+=("$svc")
        fi
    done

    if [ "$nm_iwd" != true ] && openrc_unit_present "iwd" && [ -z "${seen[iwd]:-}" ]; then
        seen["iwd"]=1
        conflicts+=("iwd")
    fi

    if [ "$nm_present" != true ] && openrc_unit_present "wpa_supplicant" && [ -z "${seen[wpa_supplicant]:-}" ]; then
        seen["wpa_supplicant"]=1
        conflicts+=("wpa_supplicant")
    fi

    for svc in "$init_d_dir"/net.*; do
        [ -e "$svc" ] || continue
        svc="${svc##*/}"
        [ "$svc" = "net.lo" ] && continue
        if openrc_unit_present "$svc" && [ -z "${seen[$svc]:-}" ]; then
            seen["$svc"]=1
            conflicts+=("$svc")
        fi
    done

    if command -v rc-update &>/dev/null; then
        while IFS= read -r svc; do
            [ -n "$svc" ] || continue
            [ "$svc" = "net.lo" ] && continue
            if [[ "$svc" == net.* ]] && [ -z "${seen[$svc]:-}" ]; then
                seen["$svc"]=1
                conflicts+=("$svc")
            fi
        done < <(rc-update show 2>/dev/null | awk -F'|' '{gsub(/^[[:space:]]+|[[:space:]]+$/, "", $1); print $1}')
    fi

    if [ ${#conflicts[@]} -gt 0 ]; then
        printf '%s\n' "${conflicts[@]}"
    fi
}

dinit_unit_present() {
    local svc="$1"
    local boot_dir="${DINIT_BOOT_DIR:-/etc/dinit.d/boot.d}"
    if command -v dinitctl &>/dev/null && dinitctl is-started "$svc" &>/dev/null; then
        return 0
    fi
    [ -e "$boot_dir/$svc" ] || [ -L "$boot_dir/$svc" ]
}

dinit_conflicting_network_managers() {
    local nm_present=false
    if dinit_unit_present "NetworkManager"; then
        nm_present=true
    fi

    local nm_iwd=false
    if [ "$nm_present" = true ] && nm_uses_iwd_backend; then
        nm_iwd=true
    fi

    local -a conflicts=()
    local svc

    for svc in dhcpcd connmand connman; do
        dinit_unit_present "$svc" && conflicts+=("$svc")
    done

    if [ "$nm_iwd" != true ] && dinit_unit_present "iwd"; then
        conflicts+=("iwd")
    fi

    if [ "$nm_present" != true ] && dinit_unit_present "wpa_supplicant"; then
        conflicts+=("wpa_supplicant")
    fi

    if [ ${#conflicts[@]} -gt 0 ]; then
        printf '%s\n' "${conflicts[@]}"
    fi
}

runit_unit_present() {
    local svc="$1"
    local sv_dir="${RUNIT_SERVICE_DIR:-/var/service}"
    local etc_sv="${RUNIT_SV_DIR:-/etc/sv}"
    if [ -e "$sv_dir/$svc" ] || [ -L "$sv_dir/$svc" ]; then
        [ ! -e "$etc_sv/$svc/down" ] && [ ! -e "$sv_dir/$svc/down" ] && return 0
    fi
    return 1
}

runit_conflicting_network_managers() {
    local nm_present=false
    if runit_unit_present "NetworkManager"; then
        nm_present=true
    fi

    local nm_iwd=false
    if [ "$nm_present" = true ] && nm_uses_iwd_backend; then
        nm_iwd=true
    fi

    local -a conflicts=()
    local svc

    for svc in dhcpcd connmand connman; do
        runit_unit_present "$svc" && conflicts+=("$svc")
    done

    if [ "$nm_iwd" != true ] && runit_unit_present "iwd"; then
        conflicts+=("iwd")
    fi

    if [ "$nm_present" != true ] && runit_unit_present "wpa_supplicant"; then
        conflicts+=("wpa_supplicant")
    fi

    if [ ${#conflicts[@]} -gt 0 ]; then
        printf '%s\n' "${conflicts[@]}"
    fi
}

s6_conflicting_network_managers() {
    command -v s6-rc &>/dev/null || return 0
    local active
    active="$(s6-rc -a list 2>/dev/null || true)"
    [ -n "$active" ] || return 0

    local nm_present=false
    if printf '%s\n' "$active" | grep -qxF "NetworkManager"; then
        nm_present=true
    fi

    local nm_iwd=false
    if [ "$nm_present" = true ] && nm_uses_iwd_backend; then
        nm_iwd=true
    fi

    local -a conflicts=()
    local svc

    for svc in dhcpcd connmand connman; do
        printf '%s\n' "$active" | grep -qxF "$svc" && conflicts+=("$svc")
    done

    if [ "$nm_iwd" != true ] && printf '%s\n' "$active" | grep -qxF "iwd"; then
        conflicts+=("iwd")
    fi

    if [ "$nm_present" != true ] && printf '%s\n' "$active" | grep -qxF "wpa_supplicant"; then
        conflicts+=("wpa_supplicant")
    fi

    if [ ${#conflicts[@]} -gt 0 ]; then
        printf '%s\n' "${conflicts[@]}"
    fi
}

detect_conflicting_network_managers() {
    local init_sys="$1"
    case "$init_sys" in
        systemd) systemd_conflicting_network_managers ;;
        openrc) openrc_conflicting_network_managers ;;
        dinit) dinit_conflicting_network_managers ;;
        runit) runit_conflicting_network_managers ;;
        s6) s6_conflicting_network_managers ;;
        *) return 0 ;;
    esac
}

setup_network_manager() {
    local init_sys="$1"
    local conflicts=()
    local line

    while IFS= read -r line; do
        [ -n "$line" ] && conflicts+=("$line")
    done < <(detect_conflicting_network_managers "$init_sys")

    if [ ${#conflicts[@]} -gt 0 ]; then
        local list="" item
        for item in "${conflicts[@]}"; do
            list="${list:+$list, }$item"
        done
        echo -e "\e[33m[ WARN ]\e[0m $(t "installer.service.network_conflict" "services=$list")"
        return 0
    fi

    enable_system_service "NetworkManager" "$init_sys"
}

setup_services() {
    local init_sys
    init_sys=$(detect_init_system)

    if declare -f pm_setup_services >/dev/null; then
        pm_setup_services "$init_sys"
        return 0
    fi

    if [[ "$init_sys" == "systemd" ]]; then
        systemctl --user enable pipewire.socket pipewire-pulse.socket wireplumber.service 2>/dev/null || true
        systemctl --user start pipewire.socket pipewire-pulse.socket wireplumber.service 2>/dev/null || true
    fi

    setup_network_manager "$init_sys"
    enable_system_service "power-profiles-daemon" "$init_sys"
}
