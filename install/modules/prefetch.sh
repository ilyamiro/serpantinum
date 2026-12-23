#!/usr/bin/env bash

prefetch_dir() {
    [ -n "${SERPANTINUM_STAGE_LIBEXEC_DIR:-}" ] && [ -d "$SERPANTINUM_STAGE_LIBEXEC_DIR" ] || return 1
    echo "$SERPANTINUM_STAGE_LIBEXEC_DIR/prefetch"
}

download_iosevka_fonts() {
    local dest_dir="$1"
    mkdir -p "$dest_dir"

    if command -v tar &>/dev/null && command -v xz &>/dev/null; then
        if (
            set -o pipefail
            curl -fsSL --connect-timeout 15 --retry 3 "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Iosevka.tar.xz" \
                | tar -xJ --wildcards --exclude='*Mono*.ttf' -C "$dest_dir" '*.ttf' 2>/dev/null
        ) && compgen -G "$dest_dir/*.ttf" >/dev/null 2>&1; then
            return 0
        fi
        rm -f "$dest_dir"/*.ttf 2>/dev/null || true
    fi

    if command -v unzip &>/dev/null; then
        local zip_path="$dest_dir/Iosevka.zip"
        if curl -fsSL --connect-timeout 15 --retry 3 "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Iosevka.zip" -o "$zip_path"; then
            unzip -qo "$zip_path" '*.ttf' -x '*Mono*.ttf' -d "$dest_dir" 2>/dev/null || true
            rm -f "$zip_path"
            if compgen -G "$dest_dir/*.ttf" >/dev/null 2>&1; then
                return 0
            fi
        fi
        rm -f "$zip_path"
    fi

    return 1
}

prefetch_wait() {
    local worker="$1" item="$2" pdir done_file pid_file pid
    pdir="$(prefetch_dir)" || return 1
    done_file="$pdir/$item.done"
    pid_file="$pdir/$worker.pid"

    if [ ! -f "$done_file" ] && [ -f "$pid_file" ]; then
        pid="$(cat "$pid_file" 2>/dev/null || true)"
        while [ ! -f "$done_file" ] && [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; do
            sleep 0.1
        done
    fi

    [ -d "$pdir/$item.ready" ]
}

start_install_prefetch() {
    local pdir mod_dir
    pdir="$(prefetch_dir)" || return 0
    command -v curl &>/dev/null || return 0
    command -v jq &>/dev/null || return 0
    [ -f "$pdir/started" ] && return 0

    mkdir -p "$pdir"
    : > "$pdir/started"
    mod_dir="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"

    local pid
    if command -v setsid &>/dev/null; then
        setsid bash "$mod_dir/prefetch.sh" worker fast "$pdir" </dev/null >/dev/null 2>&1 &
        pid=$!
    else
        bash "$mod_dir/prefetch.sh" worker fast "$pdir" </dev/null >/dev/null 2>&1 &
        pid=$!
    fi
    printf '%s\n' "$pid" > "$pdir/fast.pid"
    printf '%s\n' "$pid" >> "$pdir/pids"

    if [ "${INSTALL_FULL_WALLPAPERS:-true}" = "true" ]; then
        if command -v setsid &>/dev/null; then
            setsid bash "$mod_dir/prefetch.sh" worker wallpapers "$pdir" </dev/null >/dev/null 2>&1 &
            pid=$!
        else
            bash "$mod_dir/prefetch.sh" worker wallpapers "$pdir" </dev/null >/dev/null 2>&1 &
            pid=$!
        fi
        printf '%s\n' "$pid" > "$pdir/wallpapers.pid"
        printf '%s\n' "$pid" >> "$pdir/pids"
    fi
}

stop_install_prefetch() {
    local pdir pid
    pdir="$(prefetch_dir)" || return 0
    [ -f "$pdir/pids" ] || return 0
    while IFS= read -r pid; do
        [ -n "$pid" ] || continue
        kill -- -"$pid" 2>/dev/null || kill "$pid" 2>/dev/null || true
    done < "$pdir/pids"
    rm -f "$pdir/pids" "$pdir/fast.pid" "$pdir/wallpapers.pid"
}

_prefetch_fonts() {
    local pdir="$1"
    local target_fonts_dir="$HOME/.local/share/fonts/IosevkaNerdFont"
    if [ ! -d "$target_fonts_dir" ] || [ -z "$(ls -A "$target_fonts_dir" 2>/dev/null | grep -i "\.ttf")" ]; then
        local part="$pdir/fonts.part"
        rm -rf "$part"
        if download_iosevka_fonts "$part"; then
            mv "$part" "$pdir/fonts.ready"
        else
            rm -rf "$part"
        fi
    fi
    : > "$pdir/fonts.done"
}

_prefetch_release_tarball() {
    local part="$1" tag="$2" tarball_url="$3" sums_url="$4" speed_args="$5"
    local archive_name="${tarball_url%%\?*}"
    archive_name="${archive_name##*/}"
    mkdir -p "$part"

    local curl_args=(-fsSL --connect-timeout 15 --retry 3)
    if [ "$speed_args" = "1" ]; then
        curl_args+=(--speed-limit 1024 --speed-time 30)
    fi

    if [ -n "$sums_url" ]; then
        if ! curl --fail-early "${curl_args[@]}" "$tarball_url" -o "$part/$archive_name" "$sums_url" -o "$part/SHA256SUMS"; then
            rm -rf "$part"
            return 1
        fi
    else
        if ! curl "${curl_args[@]}" "$tarball_url" -o "$part/$archive_name"; then
            rm -rf "$part"
            return 1
        fi
    fi

    printf '%s\n' "$tag" > "$part/tag"
    printf '%s\n' "$archive_name" > "$part/archive_name"
    return 0
}

_prefetch_ski() {
    local pdir="$1" current json tag tarball_url sums_url part
    if [ "$(uname -m)" = "x86_64" ]; then
        current="$(ski_installed_version)"
        if json="$(ski_release_json 2>/dev/null)" && [ -n "$json" ]; then
            {
                IFS= read -r tag
                IFS= read -r tarball_url
                IFS= read -r sums_url
            } < <(
                jq -r '
                    (.tag_name // ""),
                    ([.assets[]? | select(.name | test("x86_64-linux\\.tar\\.gz$"))][0].browser_download_url // ""),
                    ([.assets[]? | select(.name == "SHA256SUMS")][0].browser_download_url // "")
                ' <<< "$json" 2>/dev/null || true
            )
            if [ -n "$tag" ] && [ -n "$current" ] && [ "${tag#v}" = "$current" ]; then
                printf '%s\n' "$current" > "$pdir/ski.current"
            fi
            if [ -n "$tag" ] && [ -n "$tarball_url" ]; then
                if [ -z "$current" ] || [ "${tag#v}" != "$current" ]; then
                    part="$pdir/ski.part"
                    rm -rf "$part"
                    if _prefetch_release_tarball "$part" "$tag" "$tarball_url" "$sums_url" 0; then
                        mv "$part" "$pdir/ski.ready"
                    fi
                fi
            fi
        fi
    fi
    : > "$pdir/ski.done"
}

_prefetch_audio() {
    local pdir="$1" current pinned arch json tarball_url sums_url part
    current="$(audio_installed_version)"
    pinned="$(pinned_daemon_version audio)"
    if [ -n "$pinned" ] && [ "$pinned" != "$current" ] && arch="$(audio_arch)"; then
        if json="$(audio_release_json "v$pinned" 2>/dev/null)" && [ -n "$json" ]; then
            {
                IFS= read -r tarball_url
                IFS= read -r sums_url
            } < <(
                jq -r --arg re "-${arch}-linux\\.tar\\.gz$" '
                    ([.assets[]? | select(.name | test($re))][0].browser_download_url // ""),
                    ([.assets[]? | select(.name == "SHA256SUMS")][0].browser_download_url // "")
                ' <<< "$json" 2>/dev/null || true
            )
            if [ -n "$tarball_url" ] && [ -n "$sums_url" ]; then
                part="$pdir/audio.part"
                rm -rf "$part"
                if _prefetch_release_tarball "$part" "v$pinned" "$tarball_url" "$sums_url" 0; then
                    mv "$part" "$pdir/audio.ready"
                fi
            fi
        fi
    fi
    : > "$pdir/audio.done"
}

_prefetch_gamma() {
    local pdir="$1" current pinned json tarball_url sums_url part
    if [ "$(uname -m)" = "x86_64" ]; then
        current="$(gamma_installed_version)"
        pinned="$(pinned_daemon_version gamma)"
        if [ -n "$pinned" ] && [ "$pinned" != "$current" ]; then
            if json="$(gamma_release_json "v$pinned" 2>/dev/null)" && [ -n "$json" ]; then
                {
                    IFS= read -r tarball_url
                    IFS= read -r sums_url
                } < <(
                    jq -r '
                        ([.assets[]? | select(.name | test("-x86_64-linux\\.tar\\.gz$"))][0].browser_download_url // ""),
                        ([.assets[]? | select(.name == "SHA256SUMS")][0].browser_download_url // "")
                    ' <<< "$json" 2>/dev/null || true
                )
                if [ -n "$tarball_url" ] && [ -n "$sums_url" ]; then
                    part="$pdir/gamma.part"
                    rm -rf "$part"
                    if _prefetch_release_tarball "$part" "v$pinned" "$tarball_url" "$sums_url" 0; then
                        mv "$part" "$pdir/gamma.ready"
                    fi
                fi
            fi
        fi
    fi
    : > "$pdir/gamma.done"
}

_prefetch_core() {
    local pdir="$1" current pinned json tarball_url sums_url part
    if [ "$(uname -m)" = "x86_64" ]; then
        current="$(core_installed_version)"
        pinned="$(pinned_daemon_version core)"
        if [ -n "$pinned" ] && [ "$pinned" != "$current" ]; then
            if json="$(core_release_json "v$pinned" 2>/dev/null)" && [ -n "$json" ]; then
                {
                    IFS= read -r tarball_url
                    IFS= read -r sums_url
                } < <(
                    jq -r '
                        ([.assets[]? | select(.name | test("-x86_64-linux\\.tar\\.gz$"))][0].browser_download_url // ""),
                        ([.assets[]? | select(.name == "SHA256SUMS")][0].browser_download_url // "")
                    ' <<< "$json" 2>/dev/null || true
                )
                if [ -n "$tarball_url" ] && [ -n "$sums_url" ]; then
                    part="$pdir/core.part"
                    rm -rf "$part"
                    if _prefetch_release_tarball "$part" "v$pinned" "$tarball_url" "$sums_url" 0; then
                        mv "$part" "$pdir/core.ready"
                    fi
                fi
            fi
        fi
    fi
    : > "$pdir/core.done"
}

_prefetch_wallpapers() {
    local pdir="$1" wallpaper_dir current json tag tarball_url sums_url part
    wallpaper_dir="$(get_wallpaper_dir)"
    current="$(wallpapers_installed_version)"
    if json="$(wallpapers_release_json 2>/dev/null)" && [ -n "$json" ]; then
        {
            IFS= read -r tag
            IFS= read -r tarball_url
            IFS= read -r sums_url
        } < <(
            jq -r '
                (.tag_name // ""),
                (([.assets[]? | select(.name == "wallpapers.tar.gz")][0] // [.assets[]? | select(.name | test("\\.tar\\.gz$"))][0]).browser_download_url // ""),
                ([.assets[]? | select(.name == "SHA256SUMS")][0].browser_download_url // "")
            ' <<< "$json" 2>/dev/null || true
        )
        if [ -n "$tag" ] && [ -n "$current" ] && [ "${tag#v}" = "$current" ] && wallpapers_dir_has_images "$wallpaper_dir"; then
            printf '%s\n' "$current" > "$pdir/wallpapers.current"
            : > "$pdir/wallpapers.done"
            return 0
        fi
        if [ -n "$tarball_url" ]; then
            part="$pdir/wallpapers.part"
            rm -rf "$part"
            if _prefetch_release_tarball "$part" "$tag" "$tarball_url" "$sums_url" 1; then
                printf 'true\n' > "$part/used_release_tag"
                mv "$part" "$pdir/wallpapers.ready"
            fi
        fi
    fi
    : > "$pdir/wallpapers.done"
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]] && [ "${1:-}" = "worker" ]; then
    set +e
    _kind="${2:-}"
    _pdir="${3:-}"
    _mod_dir="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
    _proj_root="${PROJECT_ROOT:-$(dirname "$(dirname "$_mod_dir")")}"
    export PROJECT_ROOT="$_proj_root"
    source "$_mod_dir/daemons.sh"
    source "$_mod_dir/ski.sh"
    source "$_mod_dir/audio.sh"
    source "$_mod_dir/gamma.sh"
    source "$_mod_dir/core.sh"
    source "$_mod_dir/deploy.sh"

    case "$_kind" in
        fast)
            _prefetch_fonts "$_pdir"
            _prefetch_ski "$_pdir"
            _prefetch_audio "$_pdir"
            _prefetch_gamma "$_pdir"
            _prefetch_core "$_pdir"
            ;;
        wallpapers)
            _prefetch_wallpapers "$_pdir"
            ;;
    esac
    exit 0
fi
