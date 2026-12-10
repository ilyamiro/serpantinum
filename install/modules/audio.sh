#!/usr/bin/env bash

AUDIO_REPO="ilyamiro/serpantinum-audio"
AUDIO_PREFIX="${SERPANTINUM_SYSTEM_PREFIX:-/usr/local}"

audio_release_json() {
    local tag="$1"
    local url="${SERPANTINUM_AUDIO_RELEASE_URL:-https://api.github.com/repos/$AUDIO_REPO/releases/tags/$tag}"
    curl -fsSL --connect-timeout 15 --retry 3 "$url"
}

audio_installed_version() {
    command -v serpantinum-audio >/dev/null 2>&1 || return 0
    serpantinum-audio version 2>/dev/null | awk '{print $2}'
}

audio_arch() {
    case "$(uname -m)" in
        x86_64|amd64) echo "x86_64" ;;
        aarch64|arm64) echo "aarch64" ;;
        *) return 1 ;;
    esac
}

audio_install_from_archive() {
    local work="$1" archive="$2" dest_dir="$3"
    if ! (cd "$work" && grep -F " ${archive##*/}" SHA256SUMS | sha256sum -c --quiet -); then
        echo -e "\e[31m[ FAILED ]\e[0m $(t "installer.audio.checksum_failed")"
        return 1
    fi

    mkdir -p "$work/stage"
    tar -xzf "$archive" -C "$work/stage" || return 1
    "$work/stage/usr/bin/serpantinum-audio" version >/dev/null 2>&1 || return 1

    install -Dm755 "$work/stage/usr/bin/serpantinum-audio" "$dest_dir/serpantinum-audio" || return 1
}

audio_install_prebuilt() {
    local json="$1" work="$2" dest_dir="$3" arch tarball_url sums_url archive

    arch="$(audio_arch)" || return 1
    {
        IFS= read -r tarball_url
        IFS= read -r sums_url
    } < <(
        jq -r --arg re "-${arch}-linux\\.tar\\.gz$" '
            ([.assets[]? | select(.name | test($re))][0].browser_download_url // ""),
            ([.assets[]? | select(.name == "SHA256SUMS")][0].browser_download_url // "")
        ' <<< "$json"
    )
    [ -n "$tarball_url" ] && [ -n "$sums_url" ] || return 1

    archive="$work/${tarball_url##*/}"
    curl --fail-early -fsSL --connect-timeout 15 --retry 3 "$tarball_url" -o "$archive" "$sums_url" -o "$work/SHA256SUMS" || return 1
    audio_install_from_archive "$work" "$archive" "$dest_dir"
}

audio_build_tools() {
    [ ${#PM_AUDIO_BUILD_PKGS[@]} -gt 0 ] || return 0
    local missing=() pkg
    mapfile -t missing < <(pm_missing_pkgs "${PM_AUDIO_BUILD_PKGS[@]}")
    for pkg in "${missing[@]}"; do
        [ -n "$pkg" ] || continue
        pm_install_pkg "$pkg" 1 || return 1
    done
}

audio_build_from_source() {
    local json="$1" work="$2" dest_dir="${3:-$(daemon_libexec_dir)}" src_url src_dir

    src_url="$(jq -r '.tarball_url // empty' <<< "$json")"
    [ -n "$src_url" ] || return 1

    echo -e "\e[36m[ INFO ]\e[0m $(t "installer.audio.building")"
    audio_build_tools || return 1

    curl -fsSL --connect-timeout 15 --retry 3 "$src_url" -o "$work/source.tar.gz" || return 1
    mkdir -p "$work/source"
    tar -xzf "$work/source.tar.gz" -C "$work/source" --strip-components=1 || return 1
    src_dir="$work/source"

    make -C "$src_dir" >/dev/null || return 1
    "$src_dir/serpantinum-audio" version >/dev/null 2>&1 || return 1
    install -Dm755 "$src_dir/serpantinum-audio" "$dest_dir/serpantinum-audio"
}

hand_over_from_easyeffects() {
    command -v serpantinum-audio >/dev/null 2>&1 || return 0
    bash "$SERPANTINUM_DIR/scripts/migrate_easyeffects.sh" 2>/dev/null || true
    serpantinum-audio start >/dev/null 2>&1 || true
}

install_audio_daemon() {
    local current pinned json tag work dest_dir existing_bin

    echo -e "\n\e[36m[ INFO ]\e[0m $(t "installer.audio.installing")"
    current="$(audio_installed_version)"
    pinned="$(pinned_daemon_version audio)"
    dest_dir="$(daemon_libexec_dir)"

    if [ -z "$pinned" ]; then
        echo -e "\e[33m[ WARN ]\e[0m $(t "installer.audio.download_failed")"
        [ -n "$current" ] || FAILED_PKGS+=("serpantinum-audio")
        return 0
    fi

    if [ -n "$current" ] && [ "$pinned" = "$current" ]; then
        existing_bin="$(command -v serpantinum-audio 2>/dev/null || true)"
        if [ -n "$existing_bin" ] && [ -f "$existing_bin" ]; then
            install -Dm755 "$(realpath "$existing_bin")" "$dest_dir/serpantinum-audio" 2>/dev/null || true
        fi
        echo -e "\e[32m  $(t "installer.audio.up_to_date" "version=$current")\e[0m"
        return 0
    fi

    tag="v$pinned"
    if declare -f prefetch_wait >/dev/null && prefetch_wait fast audio; then
        local pdir ready_dir ptag archive_name
        pdir="$(prefetch_dir)"
        ready_dir="$pdir/audio.ready"
        ptag="$(cat "$ready_dir/tag" 2>/dev/null || true)"
        archive_name="$(cat "$ready_dir/archive_name" 2>/dev/null || true)"
        if [ "$ptag" = "$tag" ] && [ -n "$archive_name" ] && [ -f "$ready_dir/$archive_name" ] && [ -s "$ready_dir/SHA256SUMS" ] && (cd "$ready_dir" && grep -F " $archive_name" SHA256SUMS | sha256sum -c --quiet - >/dev/null 2>&1); then
            if audio_install_from_archive "$ready_dir" "$ready_dir/$archive_name" "$dest_dir"; then
                echo -e "\e[32m[ OK ] $(t "installer.audio.installed" "version=$pinned")\e[0m"
                rm -rf "$ready_dir"
                return 0
            fi
        fi
        rm -rf "$ready_dir"
    fi

    if ! json="$(audio_release_json "$tag")" || [ -z "$json" ]; then
        echo -e "\e[33m[ WARN ]\e[0m $(t "installer.audio.download_failed")"
        [ -n "$current" ] || FAILED_PKGS+=("serpantinum-audio")
        return 0
    fi

    local cache="${XDG_CACHE_HOME:-$HOME/.cache}"
    mkdir -p "$cache"
    work="$(mktemp -d "$cache/serpantinum-audio.XXXXXX")"

    if audio_install_prebuilt "$json" "$work" "$dest_dir" || audio_build_from_source "$json" "$work" "$dest_dir"; then
        echo -e "\e[32m[ OK ] $(t "installer.audio.installed" "version=$pinned")\e[0m"
    else
        echo -e "\e[31m[ FAILED ] $(t "installer.audio.install_failed")\e[0m"
        FAILED_PKGS+=("serpantinum-audio")
    fi
    rm -rf "$work"
}
