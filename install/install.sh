#!/usr/bin/env bash

set -e

setterm -blank 0 -powerdown 0 2>/dev/null || true
printf '\033[9;0]' 2>/dev/null || true

SELF_UPDATE_MODE=false
STAGED_ID=""
while [ "$#" -gt 0 ]; do
    case "$1" in
        --self-update)
            SELF_UPDATE_MODE=true
            shift
            ;;
        --staged)
            STAGED_ID="${2:-}"
            shift 2
            ;;
        *)
            shift
            ;;
    esac
done

RAW_SLUG="${REPO_SLUG:-ilyamiro/serpantinum}"
REPO_SLUG="$(printf '%s' "$RAW_SLUG" | tr -d '\r\n\t ' | sed 's/[^a-zA-Z0-9_\/-]//g')"
CACHE_BASE="${XDG_CACHE_HOME:-$HOME/.cache}/serpantinum-installer"
export REPO_SLUG
export SERPANTINUM_INSTALLER=1

if [ -n "${BASH_SOURCE[0]}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
    INSTALL_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
    PROJECT_ROOT="$(dirname "$INSTALL_DIR")"
else
    INSTALL_DIR=""
    PROJECT_ROOT=""
fi

if [[ -z "$PROJECT_ROOT" || ! -f "$PROJECT_ROOT/install/modules/deps.sh" || ! -d "$PROJECT_ROOT/src" ]]; then
    if ! command -v git &>/dev/null; then
        if [ -n "${OS_RELEASE_FILE+x}" ]; then
            _os_release="$OS_RELEASE_FILE"
        elif [ -f /etc/os-release ]; then
            _os_release="/etc/os-release"
        elif [ -f /usr/lib/os-release ]; then
            _os_release="/usr/lib/os-release"
        else
            _os_release=""
        fi
        _os_id=""
        _os_like=""
        if [ -n "$_os_release" ] && [ -f "$_os_release" ]; then
            while IFS= read -r _line || [ -n "$_line" ]; do
                _line="${_line%$'\r'}"
                _line="${_line#"${_line%%[![:space:]]*}"}"
                case "$_line" in
                    ID=*|ID_LIKE=*)
                        _key="${_line%%=*}"
                        _val="${_line#*=}"
                        _val="${_val%"${_val##*[![:space:]]}"}"
                        if [ "${#_val}" -ge 2 ] && { { [ "${_val:0:1}" = '"' ] && [ "${_val: -1}" = '"' ]; } || { [ "${_val:0:1}" = "'" ] && [ "${_val: -1}" = "'" ]; }; }; then
                            _val="${_val:1:${#_val}-2}"
                        fi
                        if [ "$_key" = "ID" ]; then
                            _os_id="$_val"
                        else
                            _os_like="$_val"
                        fi
                        ;;
                esac
            done < "$_os_release"
        fi
        OS_IDS=" ${_os_id,,} ${_os_like,,} "
        if [[ "$OS_IDS" == *" fedora "* ]] && command -v dnf &>/dev/null; then
            sudo dnf install -y git
        elif [[ "$OS_IDS" == *" void "* ]] && command -v xbps-install &>/dev/null; then
            sudo xbps-install -Suy xbps || true
            sudo xbps-install -Sy git
        elif [[ "$OS_IDS" == *" gentoo "* || "$OS_IDS" == *" funtoo "* || "$OS_IDS" == *" calculate "* || "$OS_IDS" == *" redcore "* ]] && command -v emerge &>/dev/null; then
            sudo emerge --ask=n --noreplace --quiet-build=y dev-vcs/git
        elif command -v pacman &>/dev/null; then
            sudo pacman -Sy --noconfirm --needed git
        elif command -v dnf &>/dev/null; then
            sudo dnf install -y git
        elif command -v xbps-install &>/dev/null; then
            sudo xbps-install -Suy xbps || true
            sudo xbps-install -Sy git
        elif command -v emerge &>/dev/null; then
            sudo emerge --ask=n --noreplace --quiet-build=y dev-vcs/git
        fi
    fi
    if [ ! -d "$CACHE_BASE/.git" ]; then
        rm -rf "$CACHE_BASE"
        mkdir -p "$CACHE_BASE"
        _clone_args=(--depth 1 --single-branch)
        if [ -n "${SERPANTINUM_BRANCH:-}" ]; then
            _clone_args+=(--branch "$SERPANTINUM_BRANCH")
        fi
        git clone "${_clone_args[@]}" "https://github.com/${REPO_SLUG}.git" "$CACHE_BASE"
    else
        git -C "$CACHE_BASE" remote set-url origin "https://github.com/${REPO_SLUG}.git" 2>/dev/null || true
        if [ -n "${SERPANTINUM_BRANCH:-}" ]; then
            git -C "$CACHE_BASE" fetch --depth 1 origin "$SERPANTINUM_BRANCH" 2>/dev/null || true
            git -C "$CACHE_BASE" reset --hard FETCH_HEAD 2>/dev/null || true
        else
            git -C "$CACHE_BASE" fetch --depth 1 origin HEAD 2>/dev/null || true
            git -C "$CACHE_BASE" reset --hard FETCH_HEAD 2>/dev/null || git -C "$CACHE_BASE" reset --hard origin/HEAD 2>/dev/null || git -C "$CACHE_BASE" reset --hard origin/main 2>/dev/null || git -C "$CACHE_BASE" reset --hard origin/master 2>/dev/null || true
        fi
    fi
    INSTALL_DIR="$CACHE_BASE/install"
    PROJECT_ROOT="$CACHE_BASE"
fi

export SERPANTINUM_DIR="$PROJECT_ROOT/src"
export I18N_DIR="$PROJECT_ROOT/src/assets/languages"

MODULES_DIR="$INSTALL_DIR/modules"

source "$PROJECT_ROOT/src/scripts/i18n.sh"
source "$MODULES_DIR/os_release.sh"
source "$MODULES_DIR/pm.sh"
[ -f "$MODULES_DIR/prefetch.sh" ] && source "$MODULES_DIR/prefetch.sh"
source "$MODULES_DIR/deps.sh"
source "$MODULES_DIR/ski.sh"
source "$MODULES_DIR/daemons.sh"
source "$MODULES_DIR/audio.sh"
source "$MODULES_DIR/gamma.sh"
source "$MODULES_DIR/core.sh"
source "$MODULES_DIR/state.sh"
source "$MODULES_DIR/migrate.sh"
source "$MODULES_DIR/deploy.sh"
source "$MODULES_DIR/version.sh"
source "$MODULES_DIR/config.sh"
source "$MODULES_DIR/service.sh"
source "$MODULES_DIR/ui.sh"
source "$MODULES_DIR/uninstall.sh"

TELEMETRY_ID=$(get_telemetry_id)
ENABLE_TELEMETRY=$(get_telemetry_enabled)
OPT_SDDM=$(get_saved_preference OPT_SDDM "$OPT_SDDM")
SDDM_WAYLAND=$(get_saved_preference SDDM_WAYLAND "$SDDM_WAYLAND")
INSTALL_FULL_WALLPAPERS=$(get_saved_preference INSTALL_FULL_WALLPAPERS "$INSTALL_FULL_WALLPAPERS")

run_self_update_system_steps() {
    local staged_root="$PROJECT_ROOT"
    local base_dir
    base_dir="$(dirname "$(dirname "$staged_root")")"
    local state_dir="${QS_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum}"
    local update_state_dir="$state_dir/update"
    mkdir -p "$update_state_dir"

    local saved_comps=""
    if [ -f "$state_dir/version" ]; then
        saved_comps="$(awk -F= '/^SELECTED_COMPOSITORS=/{gsub(/"/, "", $2); print $2}' "$state_dir/version" 2>/dev/null || true)"
    fi
    SELECTED_COMPOSITORS=()
    if [ -n "$saved_comps" ]; then
        read -r -a SELECTED_COMPOSITORS <<< "$saved_comps"
    fi
    INSTALL_STATE="current"
    IS_REINSTALL=false
    FAILED_PKGS=()

    if [ "${SERPANTINUM_SELF_UPDATE_TEST_HOOK:-}" != "" ] && [ -f "$SERPANTINUM_SELF_UPDATE_TEST_HOOK" ]; then
        source "$SERPANTINUM_SELF_UPDATE_TEST_HOOK"
    fi

    echo -e "\e[36m[ INFO ]\e[0m $(t "installer.self_update.sudo_prompt")"
    if ! sudo -v; then
        echo -e "\e[31m[ FAILED ]\e[0m $(t "installer.self_update.sudo_cancelled")" >&2
        exit 4
    fi

    local keepalive_pid=""
    if [ "${SERPANTINUM_SKIP_SUDO_KEEPALIVE:-0}" != "1" ]; then
        (
            while true; do
                sleep 45
                sudo -n -v 2>/dev/null || exit 0
            done
        ) &
        keepalive_pid=$!
        trap '[ -n "$keepalive_pid" ] && kill "$keepalive_pid" 2>/dev/null || true' EXIT
    fi

    exec 8>"$update_state_dir/lock"
    if ! flock -w 600 8; then
        echo -e "\e[31m[ FAILED ]\e[0m $(t "installer.self_update.lock_failed")" >&2
        exit 1
    fi

    record_self_update_error() {
        local code="$1" msg="$2"
        python3 - "$update_state_dir/status.json" "$code" "$msg" <<'PY'
import json, sys
from datetime import datetime, timezone
from pathlib import Path
p = Path(sys.argv[1])
data = {}
if p.is_file():
    try:
        data = json.loads(p.read_text(encoding="utf-8"))
    except ValueError:
        data = {}
data["state"] = "error"
data["error_code"] = sys.argv[2]
data["error_message"] = sys.argv[3]
data["updated_at"] = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
p.parent.mkdir(parents=True, exist_ok=True)
tmp = p.with_suffix(".tmp")
tmp.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n", encoding="utf-8")
tmp.replace(p)
PY
    }

    echo -e "\e[36m[ INFO ]\e[0m $(t "installer.steps.deps")"
    if ! install_dependencies "current" "false" "${SELECTED_COMPOSITORS[@]}"; then
        record_self_update_error "system_step" "install_dependencies failed"
        exit 1
    fi

    if ! ensure_quickshell_version; then
        record_self_update_error "system_step" "ensure_quickshell_version failed"
        exit 1
    fi

    local req_ski="" cur_ski=""
    if [ -f "$staged_root/install/requirements.json" ]; then
        req_ski="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1])).get("ski", ""))' "$staged_root/install/requirements.json" 2>/dev/null || true)"
    fi
    cur_ski="$(ski_installed_version)"
    if [ -n "$req_ski" ]; then
        if [ -z "$cur_ski" ] || [ "$(printf '%s\n%s\n' "$req_ski" "$cur_ski" | sort -V | head -n 1)" != "$req_ski" ]; then
            install_ski
        fi
    fi

    local libexec_dir="$staged_root/libexec"
    mkdir -p "$libexec_dir"
    if [ ! -f "$libexec_dir/serpantinum-audio" ]; then
        local audio_pin audio_json audio_work
        audio_pin="$(pinned_daemon_version audio "$staged_root")"
        audio_work="$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/serpantinum-audio.XXXXXX")"
        if [ -n "$audio_pin" ] && audio_json="$(audio_release_json "v$audio_pin")" && audio_build_from_source "$audio_json" "$audio_work" "$libexec_dir"; then
            rm -rf "$audio_work"
        else
            rm -rf "$audio_work"
            record_self_update_error "build_failed" "failed to build serpantinum-audio from source"
            exit 1
        fi
    fi
    if [ ! -f "$libexec_dir/serpantinum-core" ]; then
        echo -e "\e[31m[ FAILED ]\e[0m $(t "installer.core.unsupported_arch")" >&2
        record_self_update_error "unsupported_arch" "serpantinum-core has no prebuilt binary for $(uname -m)"
        exit 1
    fi
    if [ ! -f "$libexec_dir/serpantinum-gamma" ]; then
        echo -e "\e[31m[ FAILED ]\e[0m $(t "installer.gamma.unsupported_arch")" >&2
        record_self_update_error "unsupported_arch" "serpantinum-gamma has no prebuilt binary for $(uname -m)"
        exit 1
    fi

    if [ "$OPT_SDDM" = true ]; then
        if ! setup_sddm "$staged_root" "current" "false"; then
            record_self_update_error "system_step" "setup_sddm failed"
            exit 1
        fi
    fi

    if ! setup_services; then
        record_self_update_error "system_step" "setup_services failed"
        exit 1
    fi

    if ! setup_pam_service; then
        record_self_update_error "system_step" "setup_pam_service failed"
        exit 1
    fi

    if ! python3 -I "$staged_root/src/scripts/update/engine.py" migrations --scope system --tree "$staged_root" --base "$base_dir" --state "$state_dir"; then
        record_self_update_error "migration" "system migration failed"
        exit 1
    fi

    if [ ${#FAILED_PKGS[@]} -gt 0 ]; then
        record_self_update_error "system_step" "failed packages: ${FAILED_PKGS[*]}"
        exit 1
    fi

    local new_sys_rev
    new_sys_rev="$(get_system_rev "$staged_root")"
    python3 -I - "$staged_root/src/scripts/update" "$state_dir/version" "$new_sys_rev" <<'PY'
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
from activation import update_version_state_file
update_version_state_file(Path(sys.argv[2]), system_rev=int(sys.argv[3]))
PY
    echo -e "\e[32m[ OK ]\e[0m $(t "installer.self_update.system_done")"
    exit 0
}

if [ "$SELF_UPDATE_MODE" = true ]; then
    run_self_update_system_steps
fi

mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}"
export SERPANTINUM_STAGE_LIBEXEC_DIR="$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/serpantinum-libexec.XXXXXX")"
trap 'declare -f stop_install_prefetch >/dev/null && stop_install_prefetch; [ -n "${SERPANTINUM_STAGE_LIBEXEC_DIR:-}" ] && rm -rf "$SERPANTINUM_STAGE_LIBEXEC_DIR" 2>/dev/null || true' EXIT

check_supported_os
bootstrap_installer_deps

INSTALL_STATE=$(detect_install_state)
OLD_VERSION=$(get_installed_version)
TARGET_VERSION=$(get_target_version "$PROJECT_ROOT" "$REPO_SLUG")
TARGET_COMMIT=$(get_target_commit "$PROJECT_ROOT" "$REPO_SLUG")
OLD_COMMIT=$(get_installed_commit)

init_compositor_detection
run_installer_ui

if [ "${TUI_HANDLED:-false}" = true ]; then
    exit 0
fi

if [ "$DO_UNINSTALL" = true ]; then
    uninstall_serpantinum "$PROJECT_ROOT"
    exit 0
fi

TARGET_VERSION=$(get_target_version "$PROJECT_ROOT" "$REPO_SLUG")
TARGET_COMMIT=$(get_target_commit "$PROJECT_ROOT" "$REPO_SLUG")

if [ "$ENABLE_TELEMETRY" = true ] && [ -f "$MODULES_DIR/telemetry.sh" ]; then
    bash "$MODULES_DIR/telemetry.sh" --mode init --version "$TARGET_VERSION" --id "$TELEMETRY_ID" --enabled "$ENABLE_TELEMETRY"
fi

if [[ "$INSTALL_STATE" == "legacy" ]]; then
    migrate_legacy "${SELECTED_COMPOSITORS[@]}"
elif [[ "$INSTALL_STATE" == "fresh" || "$IS_REINSTALL" == true ]]; then
    backup_compositors "${SELECTED_COMPOSITORS[@]}"
fi

declare -f start_install_prefetch >/dev/null && start_install_prefetch

install_dependencies "$INSTALL_STATE" "$IS_REINSTALL" "${SELECTED_COMPOSITORS[@]}"
if [[ "$INSTALL_STATE" == "current" && "$IS_REINSTALL" != "true" ]]; then
    python3 -I "$PROJECT_ROOT/src/scripts/update/engine.py" migrations --scope system --tree "$PROJECT_ROOT" || FAILED_PKGS+=("migrations")
fi
install_ski
install_audio_daemon
install_gamma_daemon
install_core_daemon

deploy_package "$PROJECT_ROOT" "$OLD_COMMIT" "$TARGET_COMMIT" "$IS_REINSTALL" "$INSTALL_STATE" "${SELECTED_COMPOSITORS[@]}"
setup_sddm "$PROJECT_ROOT" "$INSTALL_STATE" "$IS_REINSTALL"
install_wallpapers "$INSTALL_FULL_WALLPAPERS"

WALLPAPER_DIR=$(get_wallpaper_dir)
init_serpantinum_config "$PROJECT_ROOT" "$WALLPAPER_DIR" "$INSTALL_STATE" "$IS_REINSTALL"
configure_ski_defaults

setup_services
hand_over_from_easyeffects
hand_over_from_cliphist
FINAL_SYS_REV=""
if [ ${#FAILED_PKGS[@]} -eq 0 ]; then
    FINAL_SYS_REV="$(get_system_rev "$PROJECT_ROOT")"
fi
write_version_state "$TARGET_VERSION" "$TARGET_COMMIT" "$TELEMETRY_ID" "$ENABLE_TELEMETRY" "${SELECTED_COMPOSITORS[*]}" "$OPT_SDDM" "$SDDM_WAYLAND" "$INSTALL_FULL_WALLPAPERS" "$FINAL_SYS_REV"

if [[ "$INSTALL_STATE" == "legacy" || "$INSTALL_STATE" == "fresh" || "$IS_REINSTALL" == true ]]; then
    rm -f "${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum/first_launch.done" "$HOME/.local/state/serpantinum/first_launch.done" "$HOME/.local/state/quickshell/first_launch.done"
    touch "${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum/first-launch-checked"
fi

if [ "$ENABLE_TELEMETRY" = true ] && [ -f "$MODULES_DIR/telemetry.sh" ]; then
    bash "$MODULES_DIR/telemetry.sh" --mode done --version "$TARGET_VERSION" --old-version "$OLD_VERSION" --install-state "$INSTALL_STATE" --compositor "${SELECTED_COMPOSITORS[*]}" --id "$TELEMETRY_ID" --enabled "$ENABLE_TELEMETRY" --failed "${FAILED_PKGS[*]}" --method installer
fi

draw_completion_screen "$TARGET_VERSION" "$TARGET_COMMIT"
