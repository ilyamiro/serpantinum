#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PASS=0
FAIL=0

assert_contains() {
    local label="$1" needle="$2" haystack="$3"
    if [[ "$haystack" == *"$needle"* ]]; then
        PASS=$((PASS + 1))
    else
        echo "FAIL: $label (missing '$needle' in '$haystack')"
        FAIL=$((FAIL + 1))
    fi
}

assert_not_contains() {
    local label="$1" needle="$2" haystack="$3"
    if [[ "$haystack" != *"$needle"* ]]; then
        PASS=$((PASS + 1))
    else
        echo "FAIL: $label (unexpected '$needle' in '$haystack')"
        FAIL=$((FAIL + 1))
    fi
}

TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

TOOLS_BIN="$TMP_ROOT/tools"
mkdir -p "$TOOLS_BIN"
for tool in bash cat sed grep mkdir rm mv dirname realpath jq touch ln chmod awk wc printf test; do
    if path="$(command -v "$tool" 2>/dev/null)"; then
        ln -sf "$path" "$TOOLS_BIN/$tool"
    fi
done

setup_sandbox() {
    local sb="$TMP_ROOT/$1"
    rm -rf "$sb"
    mkdir -p "$sb/bin" "$sb/nmroot" "$sb/init.d" "$sb/dinit_boot" "$sb/var_service" "$sb/etc_sv"
    : > "$sb/calls.log"
    : > "$sb/systemd_enabled"
    : > "$sb/systemd_static"
    : > "$sb/systemd_active"
    : > "$sb/rc_enabled"
    : > "$sb/rc_active"
    : > "$sb/dinit_started"

    cat > "$sb/bin/sudo" <<'EOF'
#!/usr/bin/env bash
while [[ "${1:-}" == -* ]]; do
    shift
done
exec "$@"
EOF

    cat > "$sb/bin/systemctl" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == "is-enabled" ]]; then
    if grep -qxF "$2" "$MOCK_STATE/systemd_enabled" 2>/dev/null; then
        echo "enabled"
        exit 0
    fi
    if grep -qxF "$2" "$MOCK_STATE/systemd_static" 2>/dev/null; then
        echo "static"
        exit 0
    fi
    exit 1
fi
if [[ "$1" == "is-active" ]]; then
    if grep -qxF "$2" "$MOCK_STATE/systemd_active" 2>/dev/null; then
        echo "active"
        exit 0
    fi
    exit 3
fi
if [[ "$1" == "list-units" ]]; then
    while IFS= read -r u; do
        [ -n "$u" ] && printf '%s loaded active running %s\n' "$u" "$u"
    done < "$MOCK_STATE/systemd_active"
    exit 0
fi
if [[ "$1" == "list-unit-files" ]]; then
    while IFS= read -r u; do
        [ -n "$u" ] && printf '%s enabled disabled\n' "$u"
    done < "$MOCK_STATE/systemd_enabled"
    exit 0
fi
echo "systemctl $*" >> "$MOCK_STATE/calls.log"
EOF

    cat > "$sb/bin/rc-update" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == "show" ]]; then
    cat "$MOCK_STATE/rc_enabled"
    exit 0
fi
echo "rc-update $*" >> "$MOCK_STATE/calls.log"
EOF

    cat > "$sb/bin/rc-service" <<'EOF'
#!/usr/bin/env bash
if [[ "$2" == "status" ]]; then
    grep -qxF "$1" "$MOCK_STATE/rc_active" 2>/dev/null
    exit $?
fi
echo "rc-service $*" >> "$MOCK_STATE/calls.log"
EOF

    cat > "$sb/bin/dinitctl" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == "is-started" ]]; then
    grep -qxF "$2" "$MOCK_STATE/dinit_started" 2>/dev/null
    exit $?
fi
echo "dinitctl $*" >> "$MOCK_STATE/calls.log"
EOF

    chmod +x "$sb/bin/"*
    echo "$sb"
}

run_setup_services() {
    local sb="$1"
    local init_override="${2:-}"
    PATH="$sb/bin:$TOOLS_BIN" MOCK_STATE="$sb" NM_CONFIG_ROOT="$sb/nmroot" \
    OPENRC_INIT_D_DIR="$sb/init.d" DINIT_BOOT_DIR="$sb/dinit_boot" \
    RUNIT_SERVICE_DIR="$sb/var_service" RUNIT_SV_DIR="$sb/etc_sv" \
    I18N_DIR="$REPO_ROOT/src/assets/languages" SERPANTINUM_DIR="$REPO_ROOT/src" LANG=C \
    bash -c '
        source "'"$REPO_ROOT"'/src/scripts/i18n.sh"
        source "'"$REPO_ROOT"'/install/modules/service.sh"
        if [ -n "'"$init_override"'" ]; then
            detect_init_system() { echo "'"$init_override"'"; }
        fi
        setup_services
    '
}

SB="$(setup_sandbox systemd_clean)"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_contains "systemd clean enables NetworkManager" "systemctl enable --now NetworkManager.service" "$CALLS"
assert_contains "systemd clean enables power-profiles-daemon" "systemctl enable --now power-profiles-daemon.service" "$CALLS"
assert_not_contains "systemd clean emits no warning" "[ WARN ]" "$OUT"

SB="$(setup_sandbox systemd_networkd_active)"
echo "systemd-networkd.service" > "$SB/systemd_active"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_not_contains "systemd skips NetworkManager when systemd-networkd active" "NetworkManager" "$CALLS"
assert_contains "systemd still enables power-profiles-daemon when networkd active" "systemctl enable --now power-profiles-daemon.service" "$CALLS"
assert_contains "systemd warns about active systemd-networkd" "systemd-networkd.service" "$OUT"

SB="$(setup_sandbox systemd_networkd_enabled)"
echo "systemd-networkd.service" > "$SB/systemd_enabled"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_not_contains "systemd skips NetworkManager when systemd-networkd enabled" "NetworkManager" "$CALLS"
assert_contains "systemd warns about enabled systemd-networkd" "systemd-networkd.service" "$OUT"

SB="$(setup_sandbox systemd_networkd_static)"
echo "systemd-networkd.service" > "$SB/systemd_static"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_contains "systemd static unit does not block NetworkManager" "systemctl enable --now NetworkManager.service" "$CALLS"
assert_not_contains "systemd static unit emits no warning" "[ WARN ]" "$OUT"

SB="$(setup_sandbox systemd_iwd_standalone)"
echo "iwd.service" > "$SB/systemd_active"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_not_contains "systemd skips NetworkManager when standalone iwd active" "NetworkManager" "$CALLS"
assert_contains "systemd warns about standalone iwd" "iwd.service" "$OUT"

SB="$(setup_sandbox systemd_nm_with_iwd_backend)"
printf 'NetworkManager.service\niwd.service\n' > "$SB/systemd_active"
mkdir -p "$SB/nmroot/etc/NetworkManager/conf.d"
printf '[device]\nwifi.backend=iwd\n' > "$SB/nmroot/etc/NetworkManager/conf.d/wifi-backend.conf"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_contains "systemd allows NetworkManager when iwd is configured as NM backend" "systemctl enable --now NetworkManager.service" "$CALLS"
assert_not_contains "systemd emits no warning when iwd is NM backend" "[ WARN ]" "$OUT"

SB="$(setup_sandbox systemd_nm_with_iwd_unconfigured)"
printf 'NetworkManager.service\niwd.service\n' > "$SB/systemd_active"
mkdir -p "$SB/nmroot/etc/NetworkManager/conf.d"
printf '[device]\n# wifi.backend=iwd\n' > "$SB/nmroot/etc/NetworkManager/conf.d/wifi-backend.conf"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_not_contains "systemd flags iwd conflict when wifi.backend=iwd is commented out" "NetworkManager" "$CALLS"
assert_contains "systemd warns about unconfigured iwd alongside NM" "iwd.service" "$OUT"

SB="$(setup_sandbox systemd_nm_with_iwd_overridden)"
printf 'NetworkManager.service\niwd.service\n' > "$SB/systemd_active"
mkdir -p "$SB/nmroot/usr/lib/NetworkManager/conf.d" "$SB/nmroot/etc/NetworkManager/conf.d"
printf '[device]\nwifi.backend=iwd\n' > "$SB/nmroot/usr/lib/NetworkManager/conf.d/10-iwd.conf"
printf '[device]\nwifi.backend=wpa_supplicant\n' > "$SB/nmroot/etc/NetworkManager/conf.d/99-wpa.conf"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_not_contains "systemd respects higher-priority wifi.backend override" "NetworkManager" "$CALLS"
assert_contains "systemd warns when iwd backend was overridden" "iwd.service" "$OUT"

SB="$(setup_sandbox systemd_dhcpcd_active)"
echo "dhcpcd.service" > "$SB/systemd_active"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_not_contains "systemd skips NetworkManager when dhcpcd active" "NetworkManager" "$CALLS"
assert_contains "systemd warns about dhcpcd" "dhcpcd.service" "$OUT"

SB="$(setup_sandbox systemd_dhcpcd_template)"
echo "dhcpcd@enp3s0.service" > "$SB/systemd_active"
echo "dhcpcd@.service" > "$SB/systemd_enabled"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_not_contains "systemd skips NetworkManager when dhcpcd template active" "NetworkManager" "$CALLS"
assert_contains "systemd warns about dhcpcd template instance" "dhcpcd@enp3s0.service" "$OUT"
assert_not_contains "systemd does not duplicate generic dhcpcd template when instance recorded" "dhcpcd@.service" "$OUT"

SB="$(setup_sandbox systemd_netctl_auto)"
echo "netctl-auto@wlan0.service" > "$SB/systemd_active"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_not_contains "systemd skips NetworkManager when netctl-auto active" "NetworkManager" "$CALLS"
assert_contains "systemd warns about netctl-auto" "netctl-auto@wlan0.service" "$OUT"

SB="$(setup_sandbox systemd_connman)"
echo "connman.service" > "$SB/systemd_active"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_not_contains "systemd skips NetworkManager when connman active" "NetworkManager" "$CALLS"
assert_contains "systemd warns about connman" "connman.service" "$OUT"

SB="$(setup_sandbox systemd_wpa_standalone)"
echo "wpa_supplicant.service" > "$SB/systemd_active"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_not_contains "systemd skips NetworkManager when standalone wpa_supplicant active" "NetworkManager" "$CALLS"
assert_contains "systemd warns about standalone wpa_supplicant" "wpa_supplicant.service" "$OUT"

SB="$(setup_sandbox systemd_nm_with_wpa_backend)"
printf 'NetworkManager.service\nwpa_supplicant.service\n' > "$SB/systemd_active"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_contains "systemd allows NetworkManager when wpa_supplicant is NM backend" "systemctl enable --now NetworkManager.service" "$CALLS"
assert_not_contains "systemd emits no warning for NM wpa_supplicant backend" "[ WARN ]" "$OUT"

SB="$(setup_sandbox systemd_nm_with_wpa_template)"
printf 'NetworkManager.service\nwpa_supplicant@wlan0.service\n' > "$SB/systemd_active"
OUT="$(run_setup_services "$SB" systemd)"
CALLS="$(cat "$SB/calls.log")"
assert_not_contains "systemd flags wpa_supplicant template instance even with NM active" "NetworkManager" "$CALLS"
assert_contains "systemd warns about wpa_supplicant template instance" "wpa_supplicant@wlan0.service" "$OUT"

SB="$(setup_sandbox openrc_generic_conflict)"
echo "dhcpcd" > "$SB/rc_active"
OUT="$(run_setup_services "$SB" openrc)"
CALLS="$(cat "$SB/calls.log")"
assert_not_contains "generic openrc skips NetworkManager when dhcpcd active" "NetworkManager" "$CALLS"
assert_contains "generic openrc still enables power-profiles-daemon" "rc-update add power-profiles-daemon default" "$CALLS"
assert_contains "generic openrc warns about dhcpcd" "dhcpcd" "$OUT"

SB="$(setup_sandbox openrc_generic_clean)"
OUT="$(run_setup_services "$SB" openrc)"
CALLS="$(cat "$SB/calls.log")"
assert_contains "generic openrc enables NetworkManager when clean" "rc-update add NetworkManager default" "$CALLS"
assert_not_contains "generic openrc emits no warning when clean" "[ WARN ]" "$OUT"

SB="$(setup_sandbox dinit_conflict)"
echo "iwd" > "$SB/dinit_started"
OUT="$(run_setup_services "$SB" dinit)"
CALLS="$(cat "$SB/calls.log")"
assert_not_contains "dinit skips NetworkManager when iwd started" "NetworkManager" "$CALLS"
assert_contains "dinit still enables power-profiles-daemon" "dinitctl enable power-profiles-daemon" "$CALLS"
assert_contains "dinit warns about iwd" "iwd" "$OUT"

echo "Passed: $PASS, Failed: $FAIL"
[ "$FAIL" -eq 0 ]
