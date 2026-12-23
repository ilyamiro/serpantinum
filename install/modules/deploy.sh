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
    local full_bar="=============================="
    local empty_bar="                              "
    local bar_fill="${full_bar:0:filled}"
    local bar_empty="${empty_bar:0:empty}"
    printf "\r\e[36m[ INFO ]\e[0m %s \e[32m[%s%s]\e[0m %3d%% (%d/%d)" "$label" "$bar_fill" "$bar_empty" "$percent" "$current" "$total"
}

get_wallpaper_dir() {
    local settings="${XDG_CONFIG_HOME:-$HOME/.config}/serpantinum/settings.json"
    local saved=""
    if [ -s "$settings" ] && command -v jq &>/dev/null; then
        saved="$(jq -r '[.wallpaperDir, .wallpaper_dir] | map(select(type == "string" and length > 0)) | .[0] // ""' "$settings" 2>/dev/null || true)"
    fi
    if [ -n "$saved" ]; then
        echo "$saved"
        return 0
    fi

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
    tag=""
    tarball_url=""
    manifest_url=""
    sums_url=""

    local cache="${XDG_CACHE_HOME:-$HOME/.cache}"
    mkdir -p "$cache"
    local work=""
    local progress_label
    progress_label="$(t "installer.wallpapers.installing")"

    local archive=""
    local downloaded=false
    local used_release_tag=false

    if [ "$full_pack" = true ] && declare -f prefetch_wait >/dev/null; then
        local pdir
        if pdir="$(prefetch_dir)" && { [ -f "$pdir/wallpapers.pid" ] || [ -f "$pdir/wallpapers.done" ]; }; then
            if ! prefetch_wait wallpapers wallpapers && [ "$(cat "$pdir/wallpapers.current" 2>/dev/null)" = "$current" ] && [ -n "$current" ] && wallpapers_dir_has_images "$wallpaper_dir"; then
                echo -e "\e[32m  $(t "installer.wallpapers.up_to_date" "version=$current")\e[0m"
                return 0
            fi
            if [ -d "$pdir/wallpapers.ready" ]; then
                local ready_dir="$pdir/wallpapers.ready"
                local archive_name
                tag="$(cat "$ready_dir/tag" 2>/dev/null || true)"
                archive_name="$(cat "$ready_dir/archive_name" 2>/dev/null || true)"
                if [ -n "$archive_name" ] && [ -f "$ready_dir/$archive_name" ] && { [ ! -s "$ready_dir/SHA256SUMS" ] || (cd "$ready_dir" && grep -F " $archive_name" SHA256SUMS | sha256sum -c --quiet - >/dev/null 2>&1); }; then
                    echo -e "\n\e[36m[ INFO ]\e[0m $(t "installer.wallpapers.downloading")"
                    work="$ready_dir"
                    archive="$ready_dir/$archive_name"
                    downloaded=true
                    if [ "$(cat "$ready_dir/used_release_tag" 2>/dev/null || true)" = "true" ]; then
                        used_release_tag=true
                    fi
                else
                    rm -rf "$ready_dir"
                    tag=""
                fi
            fi
        fi
    fi

    if [ "$downloaded" != true ]; then
        json="$(wallpapers_release_json 2>/dev/null || true)"

        if [ -n "$json" ]; then
            {
                IFS= read -r tag
                IFS= read -r tarball_url
                IFS= read -r manifest_url
                IFS= read -r sums_url
            } < <(
                jq -r '
                    (.tag_name // ""),
                    (([.assets[]? | select(.name == "wallpapers.tar.gz")][0] // [.assets[]? | select(.name | test("\\.tar\\.gz$"))][0]).browser_download_url // ""),
                    ([.assets[]? | select(.name == "manifest.txt")][0].browser_download_url // ""),
                    ([.assets[]? | select(.name == "SHA256SUMS")][0].browser_download_url // "")
                ' <<< "$json" 2>/dev/null || true
            ) || true
        fi

        if [ "$full_pack" = true ] && [ -n "$tag" ] && [ -n "$current" ] && [ "${tag#v}" = "$current" ] && wallpapers_dir_has_images "$wallpaper_dir"; then
            echo -e "\e[32m  $(t "installer.wallpapers.up_to_date" "version=$current")\e[0m"
            return 0
        fi

        work="$(mktemp -d "$cache/serpantinum-wallpapers.XXXXXX")"
        echo -e "\n\e[36m[ INFO ]\e[0m $(t "installer.wallpapers.downloading")"

        if [ "$full_pack" != true ]; then
            if install_random_wallpapers_from_manifest "$wallpaper_dir" "$work" "$tag" "$manifest_url" "$sums_url" "$progress_label"; then
                rm -rf "$work" "$cache/serpantinum-wallpapers"
                return 0
            fi
        fi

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
                mv -f "$file" "$wallpaper_dir/" 2>/dev/null || cp "$file" "$wallpaper_dir/" 2>/dev/null || continue
                count=$((count + 1))
                render_wallpaper_progress "$count" "$total" "$progress_label"
            done
            echo ""
            if [ "$used_release_tag" = true ] && [ -n "$tag" ] && [ "$count" -eq "$total" ]; then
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
                mv -f "$pic" "$wallpaper_dir/" 2>/dev/null || cp "$pic" "$wallpaper_dir/" 2>/dev/null || continue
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
        wayland_cmd="$bin --shell=kiosk --config=/usr/share/sddm/themes/material-you/weston.ini"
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
    sudo rm -f /etc/X11/xorg.conf.d/*material-you*.conf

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
            sudo fc-cache /usr/share/fonts/TTF >/dev/null 2>&1 || fc-cache /usr/share/fonts/TTF >/dev/null 2>&1 || true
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
        if [ -f "$sddm_theme_dest/xorg.conf.d/30-material-you-touchpad.conf" ]; then
            sudo mkdir -p /etc/X11/xorg.conf.d
            sudo cp "$sddm_theme_dest/xorg.conf.d/30-material-you-touchpad.conf" /etc/X11/xorg.conf.d/
            sudo chmod 644 /etc/X11/xorg.conf.d/30-material-you-touchpad.conf
        fi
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

ensure_bin_symlink() {
    local link_path="$1"
    local target="$2"
    local use_sudo="${3:-0}"

    if [ -L "$link_path" ] && [ "$(readlink "$link_path" 2>/dev/null || true)" = "$target" ]; then
        return 0
    fi

    if [ "$use_sudo" = "1" ]; then
        sudo mkdir -p "$(dirname "$link_path")" 2>/dev/null || true
        sudo ln -sfn "$target" "$link_path"
    else
        mkdir -p "$(dirname "$link_path")"
        ln -sfn "$target" "$link_path"
    fi
}

copy_config_tree() {
    local src_dir="${1%/}"
    local target_dir="${2%/}"

    local src_sub rel_sub dest_sub
    while IFS= read -r -d '' src_sub; do
        rel_sub="${src_sub#$src_dir/}"
        dest_sub="$target_dir/$rel_sub"
        if [ -L "$dest_sub" ]; then
            if [ ! -d "$dest_sub" ] || [ ! -w "$dest_sub" ]; then
                rm -f "$dest_sub"
                mkdir -p "$dest_sub"
            fi
        elif [ -e "$dest_sub" ] && [ ! -d "$dest_sub" ]; then
            rm -f "$dest_sub"
            mkdir -p "$dest_sub"
        else
            mkdir -p "$dest_sub"
        fi
    done < <(find -H "$src_dir" -mindepth 1 -type d -print0)

    local src_file rel_file dest_file
    while IFS= read -r -d '' src_file; do
        rel_file="${src_file#$src_dir/}"
        dest_file="$target_dir/$rel_file"
        if [ -d "$dest_file" ] && [ ! -L "$dest_file" ]; then
            rm -rf "$dest_file"
        fi
        cp -P --remove-destination "$src_file" "$dest_file"
    done < <(find -H "$src_dir" -mindepth 1 \( -type f -o -type l \) -print0)
}

deploy_extra_config() {
    local src_cfg="${1%/}"
    local dest_cfg="${2%/}"

    if [ -d "$src_cfg" ]; then
        if [ -L "$dest_cfg" ]; then
            if [ ! -d "$dest_cfg" ] || [ ! -w "$dest_cfg" ]; then
                rm -f "$dest_cfg"
                mkdir -p "$dest_cfg"
            fi
        elif [ -e "$dest_cfg" ] && [ ! -d "$dest_cfg" ]; then
            rm -f "$dest_cfg"
            mkdir -p "$dest_cfg"
        else
            mkdir -p "$dest_cfg"
        fi
        copy_config_tree "$src_cfg" "$dest_cfg"
    elif [ -f "$src_cfg" ]; then
        mkdir -p "$(dirname "$dest_cfg")"
        if [ -d "$dest_cfg" ] && [ ! -L "$dest_cfg" ]; then
            rm -rf "$dest_cfg"
        fi
        cp -P --remove-destination "$src_cfg" "$dest_cfg"
    fi
}

deploy_compositor_config() {
    local src_dir="${1%/}"
    local target_dir="${2%/}"
    local backup_dir="${3%/}"

    if [ -d "$target_dir" ] && [ -n "$(ls -A "$target_dir" 2>/dev/null)" ]; then
        mkdir -p "$backup_dir"
        cp -a "$target_dir/." "$backup_dir/" 2>/dev/null || true
        chmod -R u+w "$backup_dir" 2>/dev/null || true
    elif [ -f "$target_dir" ]; then
        mkdir -p "$backup_dir"
        cp -aL "$target_dir" "$backup_dir/" 2>/dev/null || true
        chmod -R u+w "$backup_dir" 2>/dev/null || true
    fi

    local is_symlink_root=false
    if [ -L "$target_dir" ]; then
        if [ -d "$target_dir" ] && [ -w "$target_dir" ]; then
            is_symlink_root=true
        else
            rm -f "$target_dir"
        fi
    elif [ -e "$target_dir" ] && [ ! -d "$target_dir" ]; then
        rm -f "$target_dir"
    fi

    if [ "$is_symlink_root" != true ]; then
        mkdir -p "$target_dir"
    fi

    copy_config_tree "$src_dir" "$target_dir"

    if [ "$is_symlink_root" != true ]; then
        local dest_file rel_path
        while IFS= read -r -d '' dest_file; do
            rel_path="${dest_file#$target_dir/}"
            if [ ! -e "$src_dir/$rel_path" ] && [ ! -L "$src_dir/$rel_path" ]; then
                rm -f "$dest_file"
            fi
        done < <(find "$target_dir" -mindepth 1 \( -type f -o -type l \) -print0)

        find "$target_dir" -mindepth 1 -depth -type d -empty -delete 2>/dev/null || true
    fi
}

read_keyboard_layout() {
    local core="$1" json
    KEYBOARD_LAYOUT=()
    [ -x "$core" ] || core="$(command -v serpantinum-core)" || return 0
    json="$("$core" keymap 2>/dev/null)" || return 0
    jq -e '[.layout, .variant, .options] | all(test("^[A-Za-z0-9_,:/()+.-]*$")) and .[0] != ""' <<< "$json" >/dev/null 2>&1 || return 0
    mapfile -t KEYBOARD_LAYOUT < <(jq -r '.layout, .variant, .options, (.unmatched | join(", "))' <<< "$json")
}

write_keyboard_layout() {
    local comp="$1" config_dir="$2"
    local layout="${KEYBOARD_LAYOUT[0]:-}" variant="${KEYBOARD_LAYOUT[1]:-}" options="${KEYBOARD_LAYOUT[2]:-}"
    [ -n "$layout" ] || return 0

    local file prefix=""
    case "$comp" in
        hyprland) file="config/settings.lua"; prefix="kb_" ;;
        niri) file="config/input.kdl" ;;
        sway) file="configDir/input"; prefix="xkb_" ;;
        mango) file="config/input.conf"; prefix="xkb_rules_" ;;
        umbriel) file="config/input.toml" ;;
        *) return 0 ;;
    esac

    [[ ",$options" == *",grp:"* ]] || options="${options:+$options,}grp:alt_shift_toggle"

    local line="^([[:space:]]*)${prefix}layout([[:space:]=]+\"?)us(\"?,?)\$"
    local written="\\1${prefix}layout\\2${layout}\\3"
    [ -z "$variant" ] || written+="\\n\\1${prefix}variant\\2${variant}\\3"
    sed -i -E \
        -e "s|$line|$written|" \
        -e "s|^([[:space:]]*${prefix}options[[:space:]=]+\"?)grp:alt_shift_toggle(\"?,?)\$|\\1${options}\\2|" \
        "$config_dir/$file"
}

deploy_package() {
    local REPO_ROOT="$1"
    local OLD_COMMIT="$2"
    local NEW_COMMIT="$3"
    local IS_REINSTALL="$4"
    local INSTALL_STATE="$5"
    shift 5
    local COMPOSITORS=("$@")

    local TARGET_BASE="${XDG_DATA_HOME:-$HOME/.local/share}/serpantinum"
    local CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
    CONFIG_HOME="${CONFIG_HOME%/}"
    local STATE_DIR="${QS_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/serpantinum}"
    local BIN_DIR="$HOME/.local/bin"
    local SYS_BIN="${SERPANTINUM_SYSTEM_PREFIX:-/usr/local}/bin"

    local is_update=false
    if [[ "$INSTALL_STATE" == "current" && "$IS_REINSTALL" != "true" ]]; then
        is_update=true
    fi

    local target_ver
    target_ver="${TARGET_VERSION:-$(cat "$REPO_ROOT/version.txt" 2>/dev/null | xargs)}"
    [ -n "$target_ver" ] || target_ver="2.0.0"

    local libexec_dir
    libexec_dir="$(daemon_libexec_dir)"

    local deploy_args=(
        deploy-local
        --root "$REPO_ROOT"
        --version "$target_ver"
        --commit "$NEW_COMMIT"
        --libexec "$libexec_dir"
        --base "$TARGET_BASE"
        --state "$STATE_DIR"
        --wait-message "$(t "installer.deploy.waiting_lock")"
        --activate
    )
    if [[ "$INSTALL_STATE" == "fresh" ]]; then
        deploy_args+=(--fresh)
    fi

    if [ "$is_update" != "true" ]; then
        read_keyboard_layout "$libexec_dir/serpantinum-core"
    fi

    python3 -I "$REPO_ROOT/src/scripts/update/engine.py" "${deploy_args[@]}" >/dev/null

    if [ "$is_update" != "true" ]; then
        for cfg in "${EXTRA_CONFIGS[@]}"; do
            deploy_extra_config "$REPO_ROOT/config/$cfg" "$CONFIG_HOME/$cfg"
        done

        for comp in "${COMPOSITORS[@]}"; do
            local target_config_name
            case "$comp" in
                hyprland) target_config_name="hypr" ;;
                niri) target_config_name="niri" ;;
                sway) target_config_name="sway" ;;
                *) target_config_name="$comp" ;;
            esac

            local TARGET_CONFIG_DIR="$CONFIG_HOME/$target_config_name"
            local BACKUP_BASE="$CONFIG_HOME/${target_config_name}_backup"
            local BACKUP_DIR="$BACKUP_BASE/backup_$(date +%Y%m%d_%H%M%S)"

            local SRC_COMP_DIR=""
            if [ -d "$REPO_ROOT/compositors/$comp" ] && [ "$(ls -A "$REPO_ROOT/compositors/$comp" 2>/dev/null)" ]; then
                SRC_COMP_DIR="$REPO_ROOT/compositors/$comp"
            elif [ -d "$REPO_ROOT/compositor/$comp" ] && [ "$(ls -A "$REPO_ROOT/compositor/$comp" 2>/dev/null)" ]; then
                SRC_COMP_DIR="$REPO_ROOT/compositor/$comp"
            fi

            if [ -n "$SRC_COMP_DIR" ]; then
                deploy_compositor_config "$SRC_COMP_DIR" "$TARGET_CONFIG_DIR" "$BACKUP_DIR"
                write_keyboard_layout "$comp" "$TARGET_CONFIG_DIR"
            fi
        done

        if [ -n "${KEYBOARD_LAYOUT[0]:-}" ]; then
            echo "  $(t "osd.keyboard_layout"): ${KEYBOARD_LAYOUT[0]}${KEYBOARD_LAYOUT[1]:+ (${KEYBOARD_LAYOUT[1]})}"
            if [ -n "${KEYBOARD_LAYOUT[3]:-}" ]; then
                echo -e "\e[33m[ WARN ]\e[0m $(t "installer.deploy.keyboard_options_lost" "options=${KEYBOARD_LAYOUT[3]}")"
            fi
        fi
    fi

    local pair name rel target links_failed=false
    for pair in \
        "serpantinum:bin/serpantinum" \
        "serpantinumd:bin/serpantinumd" \
        "serpantinum-core:libexec/serpantinum-core" \
        "serpantinum-audio:libexec/serpantinum-audio" \
        "serpantinum-gamma:libexec/serpantinum-gamma"
    do
        name="${pair%%:*}"
        rel="${pair#*:}"
        target="$TARGET_BASE/current/$rel"
        ensure_bin_symlink "$BIN_DIR/$name" "$target" 0
        if ! ensure_bin_symlink "$SYS_BIN/$name" "$target" 1 2>/dev/null; then
            links_failed=true
        fi
    done
    if [ "$links_failed" = true ]; then
        echo -e "\e[33m[ WARN ]\e[0m $(t "installer.deploy.links_failed" "dir=$SYS_BIN")"
        FAILED_PKGS+=("serpantinum-links")
    fi

    hash -r
    restart_daemon_if_running serpantinum-core '(^|/)serpantinum-core$' quit
    restart_daemon_if_running serpantinum-audio '(^|/)serpantinum-audio daemon$' ctl quit

    remove_settings_desktop_entry

    setup_pam_service
}
