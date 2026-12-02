#!/usr/bin/env bash

EXTRA_CONFIGS=(
    "kitty"
)

render_wallpaper_progress() {
    local current="$1"
    local total="$2"
    local label="${3:-Installing wallpapers}"
    local bar_width=30
    local percent=0
    if [ "$total" -gt 0 ]; then
        percent=$(( current * 100 / total ))
    fi
    local filled=0
    if [ "$total" -gt 0 ]; then
        filled=$(( current * bar_width / total ))
    fi
    local empty=$(( bar_width - filled ))
    local bar_fill=""
    local bar_empty=""
    if [ "$filled" -gt 0 ]; then
        bar_fill=$(printf "%*s" "$filled" "" | tr ' ' '=')
    fi
    if [ "$empty" -gt 0 ]; then
        bar_empty=$(printf "%*s" "$empty" "" | tr ' ' ' ')
    fi
    printf "\r\e[36m[ INFO ]\e[0m %s \e[32m[%s%s]\e[0m %3d%% (%d/%d)" "$label" "$bar_fill" "$bar_empty" "$percent" "$current" "$total"
}

get_wallpaper_dir() {
    local user_pics=""
    if [ -f "$HOME/.config/user-dirs.dirs" ]; then
        user_pics=$(grep '^XDG_PICTURES_DIR' "$HOME/.config/user-dirs.dirs" 2>/dev/null | cut -d= -f2 | tr -d '"' | sed "s|\$HOME|$HOME|g")
    fi
    if [[ -z "$user_pics" || "$user_pics" == "$HOME" ]]; then
        if command -v xdg-user-dir &>/dev/null; then
            user_pics="$(xdg-user-dir PICTURES 2>/dev/null || true)"
        fi
    fi
    if [[ -z "$user_pics" || "$user_pics" == "$HOME" ]]; then
        user_pics="$HOME/Pictures"
    fi
    user_pics="${user_pics%/}"
    echo "$user_pics/Wallpapers"
}

WALLPAPERS_REPO="${WALLPAPERS_REPO:-ilyamiro/shell-wallpapers}"

wallpapers_release_json() {
    curl -fsSL --connect-timeout 15 --retry 3 "https://api.github.com/repos/$WALLPAPERS_REPO/releases/latest"
}

wallpapers_version_stamp() {
    echo "${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum/wallpapers-version"
}

wallpapers_installed_version() {
    cat "$(wallpapers_version_stamp)" 2>/dev/null || true
}

wallpapers_dir_has_images() {
    local dir="$1"
    [ -n "$(find "$dir" -maxdepth 1 -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.gif" -o -iname "*.webp" \) -print -quit 2>/dev/null)" ]
}

wallpapers_download_archive() {
    local url="$1" dest="$2"
    curl -fL# --connect-timeout 15 --speed-limit 1024 --speed-time 30 --retry 3 "$url" -o "$dest"
}

wallpapers_download_file() {
    local url="$1" dest="$2"
    curl -fsSL --connect-timeout 15 --speed-limit 1024 --speed-time 30 --retry 3 "$url" -o "$dest"
}

wallpapers_download_sums() {
    local url="$1" dest="$2"
    curl -fsSL --connect-timeout 15 --retry 3 "$url" -o "$dest"
}

install_random_wallpapers_from_manifest() {
    local wallpaper_dir="$1" work="$2" tag="$3" manifest_url="$4" sums_url="$5" progress_label="$6"
    local manifest="$work/manifest.txt"
    local got_manifest=false

    if [ -n "$manifest_url" ] && wallpapers_download_file "$manifest_url" "$manifest"; then
        got_manifest=true
        if [ -n "$sums_url" ] && wallpapers_download_sums "$sums_url" "$work/SHA256SUMS"; then
            if grep -qF " manifest.txt" "$work/SHA256SUMS"; then
                if ! (cd "$work" && grep -F " manifest.txt" SHA256SUMS | sha256sum -c --quiet -); then
                    echo -e "\e[31m[ FAILED ]\e[0m $(t "installer.wallpapers.checksum_failed")"
                    return 1
                fi
            fi
        fi
    fi

    if [ "$got_manifest" != true ]; then
        if wallpapers_download_file "https://github.com/$WALLPAPERS_REPO/releases/latest/download/manifest.txt" "$manifest"; then
            got_manifest=true
        fi
    fi

    [ "$got_manifest" = true ] && [ -s "$manifest" ] || return 1

    local candidates=()
    while IFS= read -r name; do
        [[ -z "$name" || "$name" == */* || "$name" == *..* ]] && continue
        candidates+=("$name")
    done < <(tr -d '\r' < "$manifest" | grep -iE '\.(jpg|jpeg|png|gif|webp)$' | shuf -n 6)

    [ ${#candidates[@]} -gt 0 ] || return 1

    local ref="${tag:-master}"
    local target=3
    if [ "${#candidates[@]}" -lt "$target" ]; then
        target="${#candidates[@]}"
    fi

    mkdir -p "$work/dl"
    local count=0
    local name encoded url dest
    for name in "${candidates[@]}"; do
        [ "$count" -ge "$target" ] && break
        encoded="$(jq -rn --arg s "$name" '$s | @uri')"
        url="https://raw.githubusercontent.com/$WALLPAPERS_REPO/$ref/images/$encoded"
        dest="$work/dl/$name"
        if wallpapers_download_file "$url" "$dest" && [ -s "$dest" ]; then
            mv -f "$dest" "$wallpaper_dir/" 2>/dev/null || cp "$dest" "$wallpaper_dir/" 2>/dev/null || continue
            count=$((count + 1))
            render_wallpaper_progress "$count" "$target" "$progress_label"
        fi
    done

    if [ "$count" -gt 0 ]; then
        echo ""
        return 0
    fi
    return 1
}

install_wallpapers() {
    local full_pack="${1:-true}"
    local wallpaper_dir
    wallpaper_dir=$(get_wallpaper_dir)

    mkdir -p "$wallpaper_dir"

    if [ "$full_pack" != true ] && wallpapers_dir_has_images "$wallpaper_dir"; then
        return 0
    fi

    local current json tag tarball_url manifest_url sums_url
    current="$(wallpapers_installed_version)"
    json="$(wallpapers_release_json 2>/dev/null || true)"
    tag=""
    tarball_url=""
    manifest_url=""
    sums_url=""

    if [ -n "$json" ]; then
        tag="$(jq -r '.tag_name // empty' <<< "$json" 2>/dev/null || true)"
        tarball_url="$(jq -r '([.assets[]? | select(.name == "wallpapers.tar.gz")][0] // [.assets[]? | select(.name | test("\\.tar\\.gz$"))][0]).browser_download_url // empty' <<< "$json" 2>/dev/null || true)"
        manifest_url="$(jq -r '[.assets[]? | select(.name == "manifest.txt")][0].browser_download_url // empty' <<< "$json" 2>/dev/null || true)"
        sums_url="$(jq -r '[.assets[]? | select(.name == "SHA256SUMS")][0].browser_download_url // empty' <<< "$json" 2>/dev/null || true)"
    fi

    if [ "$full_pack" = true ] && [ -n "$tag" ] && [ -n "$current" ] && [ "${tag#v}" = "$current" ] && wallpapers_dir_has_images "$wallpaper_dir"; then
        echo -e "\e[32m  $(t "installer.wallpapers.up_to_date" "version=$current")\e[0m"
        return 0
    fi

    local cache="${XDG_CACHE_HOME:-$HOME/.cache}"
    mkdir -p "$cache"
    local work
    work="$(mktemp -d "$cache/serpantinum-wallpapers.XXXXXX")"
    local progress_label
    progress_label="$(t "installer.wallpapers.installing")"

    echo -e "\n\e[36m[ INFO ]\e[0m $(t "installer.wallpapers.downloading")"

    if [ "$full_pack" != true ]; then
        if install_random_wallpapers_from_manifest "$wallpaper_dir" "$work" "$tag" "$manifest_url" "$sums_url" "$progress_label"; then
            rm -rf "$work" "$cache/serpantinum-wallpapers"
            return 0
        fi
    fi

    local archive=""
    local downloaded=false
    local used_release_tag=false

    if [ -n "$tarball_url" ]; then
        local asset_path="${tarball_url%%\?*}"
        archive="$work/${asset_path##*/}"
        if wallpapers_download_archive "$tarball_url" "$archive"; then
            downloaded=true
            used_release_tag=true
            if [ -n "$sums_url" ] && wallpapers_download_sums "$sums_url" "$work/SHA256SUMS"; then
                if ! (cd "$work" && grep -F " ${archive##*/}" SHA256SUMS | sha256sum -c --quiet -); then
                    echo -e "\e[31m[ FAILED ]\e[0m $(t "installer.wallpapers.checksum_failed")"
                    rm -rf "$work"
                    return 0
                fi
            fi
        fi
    fi

    if [ "$downloaded" != true ]; then
        archive="$work/wallpapers.tar.gz"
        if wallpapers_download_archive "https://github.com/$WALLPAPERS_REPO/releases/latest/download/wallpapers.tar.gz" "$archive"; then
            downloaded=true
        elif wallpapers_download_archive "https://github.com/$WALLPAPERS_REPO/archive/refs/heads/master.tar.gz" "$archive"; then
            downloaded=true
        fi
    fi

    if [ "$downloaded" != true ]; then
        echo -e "\e[33m[ WARN ]\e[0m $(t "installer.wallpapers.download_failed")"
        rm -rf "$work"
        return 0
    fi

    mkdir -p "$work/extract"
    if ! tar -xzf "$archive" -C "$work/extract" 2>/dev/null; then
        echo -e "\e[33m[ WARN ]\e[0m $(t "installer.wallpapers.extract_failed")"
        rm -rf "$work"
        return 0
    fi

    local src_dir="$work/extract"
    local images_dir
    images_dir="$(find "$work/extract" -maxdepth 2 -type d -name "images" -print -quit 2>/dev/null || true)"
    if [ -n "$images_dir" ]; then
        src_dir="$images_dir"
    fi

    if [ "$full_pack" = true ]; then
        local files=()
        while IFS= read -r -d '' f; do
            [[ -n "$f" ]] && files+=("$f")
        done < <(find "$src_dir" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.gif" -o -iname "*.webp" \) -print0 2>/dev/null)

        local total=${#files[@]}
        local count=0

        if [ "$total" -gt 0 ]; then
            for file in "${files[@]}"; do
                mv -f "$file" "$wallpaper_dir/" 2>/dev/null || cp "$file" "$wallpaper_dir/" 2>/dev/null || true
                count=$((count + 1))
                render_wallpaper_progress "$count" "$total" "$progress_label"
            done
            echo ""
            if [ "$used_release_tag" = true ] && [ -n "$tag" ]; then
                mkdir -p "$(dirname "$(wallpapers_version_stamp)")"
                printf '%s\n' "${tag#v}" > "$(wallpapers_version_stamp)"
            fi
        else
            find "$src_dir" -type f ! -name "README.md" ! -name "LICENSE" -exec mv -f {} "$wallpaper_dir/" \; 2>/dev/null || true
        fi
    else
        local random_pics=()
        while IFS= read -r -d '' pic; do
            [[ -n "$pic" ]] && random_pics+=("$pic")
        done < <(find "$src_dir" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.gif" -o -iname "*.webp" \) -print0 2>/dev/null | shuf -z -n 3)

        local total=${#random_pics[@]}
        local count=0

        if [ "$total" -gt 0 ]; then
            for pic in "${random_pics[@]}"; do
                mv -f "$pic" "$wallpaper_dir/" 2>/dev/null || cp "$pic" "$wallpaper_dir/" 2>/dev/null || true
                count=$((count + 1))
                render_wallpaper_progress "$count" "$total" "$progress_label"
            done
            echo ""
        fi
    fi

    rm -rf "$work" "$cache/serpantinum-wallpapers"
}

resolve_sddm_backend() {
    local requested_wayland="${1:-false}"
    local wayland_cmd="" bin

    if bin="$(find_sddm_binary weston)"; then
        wayland_cmd="$bin --shell=kiosk"
    elif bin="$(find_sddm_binary kwin_wayland)"; then
        wayland_cmd="$bin --no-global-shortcuts --no-lockscreen --locale1"
    fi

    local has_xorg=false
    if sddm_has_xorg; then
        has_xorg=true
    fi

    if [ "$requested_wayland" = true ]; then
        if [ -n "$wayland_cmd" ]; then
            printf 'wayland\n%s\n' "$wayland_cmd"
            return 0
        elif [ "$has_xorg" = true ]; then
            echo -e "  \e[33m[ WARN ]\e[0m $(t "installer.deploy.sddm_no_wayland_compositor")" >&2
            echo "x11"
            return 0
        fi
    else
        if [ "$has_xorg" = true ]; then
            echo "x11"
            return 0
        elif [ -n "$wayland_cmd" ]; then
            echo -e "  \e[33m[ WARN ]\e[0m $(t "installer.deploy.sddm_no_xorg" "compositor=${wayland_cmd%% *}")" >&2
            printf 'wayland\n%s\n' "$wayland_cmd"
            return 0
        fi
    fi

    echo -e "  \e[31m[ ERROR ]\e[0m $(t "installer.deploy.sddm_no_backend")" >&2
    return 1
}

configure_sddm_cursor() {
    local conf="$1" theme=""
    if [ -d /usr/share/icons/Adwaita/cursors ]; then
        theme="Adwaita"
    else
        theme="$(find /usr/share/icons -mindepth 2 -maxdepth 2 -type d -name cursors 2>/dev/null | head -n 1 | xargs -r dirname | xargs -r basename)"
    fi
    [ -n "$theme" ] || return 0
    sudo sed -i -e "/^ThemeDir=/a CursorTheme=$theme" -e "/^ThemeDir=/a CursorSize=24" "$conf"
}

setup_sddm() {
    local project_root="$1"
    local install_state="${2:-$INSTALL_STATE}"
    local is_reinstall="${3:-$IS_REINSTALL}"

    if [ "$OPT_SDDM" != true ]; then
        return 0
    fi

    local sddm_display_server=""
    local sddm_compositor_cmd=""
    local backend_output=""
    if ! backend_output=$(resolve_sddm_backend "$SDDM_WAYLAND"); then
        echo -e "  \e[33m[ WARN ]\e[0m $(t "installer.deploy.sddm_skipped")" >&2
        return 0
    fi

    {
        read -r sddm_display_server
        read -r sddm_compositor_cmd || true
    } <<< "$backend_output"

    local is_update=false
    if [[ "$install_state" == "current" && "$is_reinstall" != "true" ]]; then
        is_update=true
    fi

    local init_sys="generic"
    if declare -f detect_init_system >/dev/null; then
        init_sys=$(detect_init_system)
    fi

    echo -e "\n\e[36m[ INFO ]\e[0m $(t "installer.deploy.configuring_sddm")"

    if [ "$is_update" != true ] && [ "$REPLACE_DM" = true ]; then
        local dms=("gdm" "gdm3" "lightdm" "lxdm" "lxdm-gtk3" "ly" "greetd" "emptty")
        for dm in "${dms[@]}"; do
            if declare -f pm_disable_display_manager >/dev/null; then
                pm_disable_display_manager "$dm" "$init_sys"
            elif declare -f disable_system_service >/dev/null; then
                disable_system_service "$dm" "$init_sys"
            fi
            if pm_is_installed "$dm"; then
                echo "  $(t "installer.deploy.disabling_dm" "dm=$dm")"
                pm_remove_pkg "$dm"
            fi
        done
    fi

    sudo rm -rf /usr/share/sddm/themes/matugen-minimal
    sudo rm -rf /usr/share/sddm/themes/material-you
    sudo rm -f /etc/sddm.conf.d/*matugen*.conf
    sudo rm -f /etc/sddm.conf.d/*material-you*.conf

    if [ "$is_update" != true ] && [ -f /etc/sddm.conf ]; then
        sudo cp -a /etc/sddm.conf "/etc/sddm.conf.backup.$(date +%Y%m%d_%H%M%S)" 2>/dev/null || true
        sudo rm -f /etc/sddm.conf
    fi

    local sddm_theme_src="$project_root/config/sddm/themes/material-you"
    local sddm_theme_dest="/usr/share/sddm/themes/material-you"

    if [ -d "$sddm_theme_src" ]; then
        sudo mkdir -p "$sddm_theme_dest"
        sudo cp -r "$sddm_theme_src/." "$sddm_theme_dest/"
        sudo chmod -R 755 "$sddm_theme_dest"
        if [ -d "$sddm_theme_src/font" ]; then
            sudo mkdir -p /usr/share/fonts/TTF
            sudo cp -r "$sddm_theme_src/font/"*.ttf /usr/share/fonts/TTF/ 2>/dev/null || true
            fc-cache -f /usr/share/fonts >/dev/null 2>&1 || true
        fi
    fi

    sudo mkdir -p /etc/sddm.conf.d

    if [ "$sddm_display_server" = "wayland" ]; then
        cat <<EOF | sudo tee /etc/sddm.conf.d/10-material-you.conf > /dev/null
[Theme]
Current=material-you
ThemeDir=/usr/share/sddm/themes

[General]
DisplayServer=wayland
GreeterEnvironment=QT_WAYLAND_DISABLE_WINDOWDECORATION=1
InputMethod=

[Wayland]
CompositorCommand=$sddm_compositor_cmd
EOF
    else
        cat <<EOF | sudo tee /etc/sddm.conf.d/10-material-you.conf > /dev/null
[Theme]
Current=material-you
ThemeDir=/usr/share/sddm/themes

[General]
DisplayServer=x11
InputMethod=
EOF
    fi

    if [ "$PM_SDDM_CURSOR_FIX" = true ]; then
        configure_sddm_cursor /etc/sddm.conf.d/10-material-you.conf
    fi

    if declare -f pm_configure_sddm_session >/dev/null; then
        pm_configure_sddm_session /etc/sddm.conf.d/10-material-you.conf
    fi

    if declare -f pm_enable_display_manager >/dev/null; then
        pm_enable_display_manager "sddm" "$init_sys"
    elif declare -f enable_system_service >/dev/null; then
        enable_system_service "sddm" "$init_sys"
    else
        case "$init_sys" in
            systemd)
                sudo systemctl enable --now sddm.service 2>/dev/null || sudo systemctl enable -f sddm.service 2>/dev/null || sudo systemctl enable sddm 2>/dev/null || true
                ;;
            openrc)
                sudo rc-update add sddm default 2>/dev/null || true
                sudo rc-service sddm start 2>/dev/null || true
                ;;
            dinit)
                sudo dinitctl enable sddm 2>/dev/null || sudo dinitctl start sddm 2>/dev/null || true
                ;;
            runit)
                if [ -d "/etc/sv/sddm" ]; then
                    sudo ln -sf "/etc/sv/sddm" /var/service/ 2>/dev/null || true
                fi
                ;;
            s6)
                sudo s6-rc-bundle-update -b add default sddm 2>/dev/null || true
                ;;
            *)
                sudo systemctl enable sddm.service -f 2>/dev/null || true
                ;;
        esac
    fi

    echo -e "  \e[32m$(t "installer.deploy.sddm_success")\e[0m"
}

setup_pam_service() {
    local pam_dir="/etc/pam.d"
    local target="$pam_dir/serpantinum"
    local base=""

    [ -d "$pam_dir" ] || return 0
    [ -e /etc/NIXOS ] && return 0

    for candidate in system-auth login; do
        if [ -f "$pam_dir/$candidate" ]; then
            base="$candidate"
            break
        fi
    done
    [ -n "$base" ] || return 0

    local content=""
    if ! grep -qs "pam_fprintd" "$pam_dir/$base"; then
        content+="-auth       sufficient   pam_fprintd.so"$'\n'
    fi
    content+="auth        include      $base"$'\n'
    content+="account     include      $base"$'\n'

    if [ -f "$target" ] && [ "$(cat "$target" 2>/dev/null)" = "${content%$'\n'}" ]; then
        return 0
    fi

    printf '%s' "$content" | sudo tee "$target" >/dev/null 2>&1 || true
    sudo chmod 644 "$target" 2>/dev/null || true
}

remove_settings_desktop_entry() {
    local data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
    local apps_dir="$data_home/applications"
    local icons_dir="$data_home/icons/hicolor"

    if [ -f "$apps_dir/serpantinum-settings.desktop" ]; then
        rm -f "$apps_dir/serpantinum-settings.desktop"
        if command -v update-desktop-database >/dev/null 2>&1; then
            update-desktop-database "$apps_dir" >/dev/null 2>&1 || true
        fi
    fi

    if [ -f "$icons_dir/scalable/apps/serpantinum-settings.svg" ]; then
        rm -f "$icons_dir/scalable/apps/serpantinum-settings.svg"
        if command -v gtk-update-icon-cache >/dev/null 2>&1; then
            gtk-update-icon-cache -qf "$icons_dir" >/dev/null 2>&1 || true
        fi
    fi
}

deploy_package() {
    local REPO_ROOT="$1"
    local OLD_COMMIT="$2"
    local NEW_COMMIT="$3"
    local IS_REINSTALL="$4"
    local INSTALL_STATE="$5"
    shift 5
    local COMPOSITORS=("$@")

    local TARGET_BASE="$HOME/.local/share/serpantinum"
    local BIN_DIR="$HOME/.local/bin"

    local is_update=false
    if [[ "$INSTALL_STATE" == "current" && "$IS_REINSTALL" != "true" ]]; then
        is_update=true
    fi

    local do_full_deploy=true

    if [ "$IS_REINSTALL" != "true" ] && [ -n "$OLD_COMMIT" ] && [ "$OLD_COMMIT" != "unknown" ] && [ -d "$REPO_ROOT/.git" ]; then
        if git -C "$REPO_ROOT" cat-file -e "$OLD_COMMIT" 2>/dev/null; then
            do_full_deploy=false
        fi
    fi

    if [ "$do_full_deploy" = true ]; then
        rm -rf "$TARGET_BASE"
        mkdir -p "$TARGET_BASE/bin" "$TARGET_BASE/src" "$BIN_DIR"

        if [ -d "$REPO_ROOT/bin" ] && [ "$(ls -A "$REPO_ROOT/bin" 2>/dev/null)" ]; then
            cp -r "$REPO_ROOT/bin/." "$TARGET_BASE/bin/"
            chmod +x "$TARGET_BASE/bin/"* 2>/dev/null || true
        fi

        if [ -d "$REPO_ROOT/src" ] && [ "$(ls -A "$REPO_ROOT/src" 2>/dev/null)" ]; then
            cp -r "$REPO_ROOT/src/." "$TARGET_BASE/src/"
            find "$TARGET_BASE/src/scripts" -type f -name "*.sh" -exec chmod +x {} + 2>/dev/null || true
        fi

        if [ "$is_update" != "true" ]; then
            for cfg in "${EXTRA_CONFIGS[@]}"; do
                local src_cfg="$REPO_ROOT/config/$cfg"
                local dest_cfg="$HOME/.config/$cfg"
                if [ -d "$src_cfg" ]; then
                    mkdir -p "$dest_cfg"
                    cp -r "$src_cfg/." "$dest_cfg/"
                elif [ -f "$src_cfg" ]; then
                    mkdir -p "$(dirname "$dest_cfg")"
                    cp "$src_cfg" "$dest_cfg"
                fi
            done
        fi

        if [ "$is_update" != "true" ]; then
            for comp in "${COMPOSITORS[@]}"; do
                local target_config_name
                case "$comp" in
                    hyprland) target_config_name="hypr" ;;
                    niri) target_config_name="niri" ;;
                    sway) target_config_name="sway" ;;
                    *) target_config_name="$comp" ;;
                esac

                local TARGET_CONFIG_DIR="$HOME/.config/$target_config_name"
                local BACKUP_BASE="$HOME/.config/${target_config_name}_backup"
                local BACKUP_DIR="$BACKUP_BASE/backup_$(date +%Y%m%d_%H%M%S)"

                local SRC_COMP_DIR=""
                if [ -d "$REPO_ROOT/compositors/$comp" ] && [ "$(ls -A "$REPO_ROOT/compositors/$comp" 2>/dev/null)" ]; then
                    SRC_COMP_DIR="$REPO_ROOT/compositors/$comp"
                elif [ -d "$REPO_ROOT/compositor/$comp" ] && [ "$(ls -A "$REPO_ROOT/compositor/$comp" 2>/dev/null)" ]; then
                    SRC_COMP_DIR="$REPO_ROOT/compositor/$comp"
                fi

                if [ -n "$SRC_COMP_DIR" ]; then
                    if [ -d "$TARGET_CONFIG_DIR" ] && [ "$(ls -A "$TARGET_CONFIG_DIR" 2>/dev/null)" ]; then
                        mkdir -p "$BACKUP_DIR"
                        cp -a "$TARGET_CONFIG_DIR/." "$BACKUP_DIR/" 2>/dev/null || true
                    fi

                    mkdir -p "$TARGET_CONFIG_DIR"
                    cp -r "$SRC_COMP_DIR/." "$TARGET_CONFIG_DIR/"

                    find "$TARGET_CONFIG_DIR" -type f -o -type l | while IFS= read -r dest_file; do
                        local rel_path="${dest_file#$TARGET_CONFIG_DIR/}"
                        if [ ! -e "$SRC_COMP_DIR/$rel_path" ] && [ ! -L "$SRC_COMP_DIR/$rel_path" ]; then
                            rm -f "$dest_file"
                        fi
                    done

                    find "$TARGET_CONFIG_DIR" -depth -type d -empty ! -path "$TARGET_CONFIG_DIR" -delete 2>/dev/null || true
                fi
            done
        fi
    else
        mkdir -p "$TARGET_BASE/bin" "$TARGET_BASE/src" "$BIN_DIR"

        local changed_files=""
        local deleted_files=""

        if [ "$OLD_COMMIT" != "$NEW_COMMIT" ]; then
            changed_files=$(git -C "$REPO_ROOT" diff --name-only --no-renames --diff-filter=AM "$OLD_COMMIT" "$NEW_COMMIT" 2>/dev/null || true)
            deleted_files=$(git -C "$REPO_ROOT" diff --name-only --no-renames --diff-filter=D "$OLD_COMMIT" "$NEW_COMMIT" 2>/dev/null || true)
        fi

        if [ -n "$deleted_files" ]; then
            while IFS= read -r file; do
                [[ -z "$file" ]] && continue
                if [[ "$file" == bin/* ]]; then
                    rm -f "$TARGET_BASE/$file"
                elif [[ "$file" == src/* ]]; then
                    rm -f "$TARGET_BASE/$file"
                elif [[ "$file" == config/* ]]; then
                    if [ "$is_update" != "true" ]; then
                        local rel_cfg="${file#config/}"
                        local cfg_name="${rel_cfg%%/*}"
                        for cfg in "${EXTRA_CONFIGS[@]}"; do
                            if [[ "$cfg" == "$cfg_name" ]]; then
                                rm -f "$HOME/.config/$rel_cfg"
                            fi
                        done
                    fi
                elif [[ "$file" == compositors/* || "$file" == compositor/* ]]; then
                    if [ "$is_update" != "true" ]; then
                        local comp_part="${file#compositor*/}"
                        local comp_name="${comp_part%%/*}"
                        local comp_file="${comp_part#*/}"
                        for comp in "${COMPOSITORS[@]}"; do
                            if [[ "$comp" == "$comp_name" ]]; then
                                local target_config_name
                                case "$comp" in
                                    hyprland) target_config_name="hypr" ;;
                                    niri) target_config_name="niri" ;;
                                    sway) target_config_name="sway" ;;
                                    *) target_config_name="$comp" ;;
                                esac
                                rm -f "$HOME/.config/$target_config_name/$comp_file"
                            fi
                        done
                    fi
                fi
            done <<< "$deleted_files"
        fi

        if [ -n "$changed_files" ]; then
            while IFS= read -r file; do
                [[ -z "$file" ]] && continue
                if [[ "$file" == bin/* ]]; then
                    mkdir -p "$(dirname "$TARGET_BASE/$file")"
                    cp "$REPO_ROOT/$file" "$TARGET_BASE/$file"
                    chmod +x "$TARGET_BASE/$file" 2>/dev/null || true
                elif [[ "$file" == src/* ]]; then
                    mkdir -p "$(dirname "$TARGET_BASE/$file")"
                    cp "$REPO_ROOT/$file" "$TARGET_BASE/$file"
                    if [[ "$file" == *.sh ]]; then
                        chmod +x "$TARGET_BASE/$file" 2>/dev/null || true
                    fi
                elif [[ "$file" == config/* ]]; then
                    if [ "$is_update" != "true" ]; then
                        local rel_cfg="${file#config/}"
                        local cfg_name="${rel_cfg%%/*}"
                        for cfg in "${EXTRA_CONFIGS[@]}"; do
                            if [[ "$cfg" == "$cfg_name" ]]; then
                                mkdir -p "$(dirname "$HOME/.config/$rel_cfg")"
                                cp "$REPO_ROOT/$file" "$HOME/.config/$rel_cfg"
                            fi
                        done
                    fi
                elif [[ "$file" == compositors/* || "$file" == compositor/* ]]; then
                    if [ "$is_update" != "true" ]; then
                        local comp_part="${file#compositor*/}"
                        local comp_name="${comp_part%%/*}"
                        local comp_file="${comp_part#*/}"
                        for comp in "${COMPOSITORS[@]}"; do
                            if [[ "$comp" == "$comp_name" ]]; then
                                local target_config_name
                                case "$comp" in
                                    hyprland) target_config_name="hypr" ;;
                                    niri) target_config_name="niri" ;;
                                    sway) target_config_name="sway" ;;
                                    *) target_config_name="$comp" ;;
                                esac
                                mkdir -p "$(dirname "$HOME/.config/$target_config_name/$comp_file")"
                                cp "$REPO_ROOT/$file" "$HOME/.config/$target_config_name/$comp_file"
                            fi
                        done
                    fi
                fi
            done <<< "$changed_files"
        fi
    fi

    if [ -f "$REPO_ROOT/version.txt" ]; then
        rm -f "$TARGET_BASE/src/version.txt"
        cp "$REPO_ROOT/version.txt" "$TARGET_BASE/src/version.txt"
    fi

    if [ -f "$TARGET_BASE/bin/serpantinum" ]; then
        ln -sf "$TARGET_BASE/bin/serpantinum" "$BIN_DIR/serpantinum"
        sudo ln -sf "$TARGET_BASE/bin/serpantinum" /usr/local/bin/serpantinum 2>/dev/null || true
    fi

    if [ -f "$TARGET_BASE/bin/serpantinumd" ]; then
        ln -sf "$TARGET_BASE/bin/serpantinumd" "$BIN_DIR/serpantinumd"
        sudo ln -sf "$TARGET_BASE/bin/serpantinumd" /usr/local/bin/serpantinumd 2>/dev/null || true
    fi

    if [ -f "$TARGET_BASE/bin/serpantinum-askpass" ]; then
        ln -sf "$TARGET_BASE/bin/serpantinum-askpass" "$BIN_DIR/serpantinum-askpass"
        sudo ln -sf "$TARGET_BASE/bin/serpantinum-askpass" /usr/local/bin/serpantinum-askpass 2>/dev/null || true
    fi

    remove_settings_desktop_entry

    setup_pam_service
}
