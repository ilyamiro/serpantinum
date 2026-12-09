#!/usr/bin/env bash

CORE_REPO="ilyamiro/serpantinum-core"
CORE_PREFIX="${SERPANTINUM_SYSTEM_PREFIX:-/usr/local}"

core_release_json() {
    local tag="$1"
    local url="${SERPANTINUM_CORE_RELEASE_URL:-https://api.github.com/repos/$CORE_REPO/releases/tags/$tag}"
    curl -fsSL --connect-timeout 15 --retry 3 "$url"
}

core_installed_version() {
    command -v serpantinum-core >/dev/null 2>&1 || return 0
    serpantinum-core --version 2>/dev/null | awk '{print $2}'
}

core_install_from_archive() {
    local work="$1" archive="$2" dest_dir="$3"
    if ! (cd "$work" && grep -F " ${archive##*/}" SHA256SUMS | sha256sum -c --quiet -); then
        echo -e "\e[31m[ FAILED ]\e[0m $(t "installer.core.checksum_failed")"
        return 1
    fi

    mkdir -p "$work/stage"
    tar -xzf "$archive" -C "$work/stage" || return 1
    "$work/stage/usr/bin/serpantinum-core" --version >/dev/null 2>&1 || return 1

    install -Dm755 "$work/stage/usr/bin/serpantinum-core" "$dest_dir/serpantinum-core" || return 1
}

core_install_prebuilt() {
    local json="$1" work="$2" dest_dir="$3" tarball_url sums_url archive

    {
        IFS= read -r tarball_url
        IFS= read -r sums_url
    } < <(
        jq -r '
            ([.assets[]? | select(.name | test("-x86_64-linux\\.tar\\.gz$"))][0].browser_download_url // ""),
            ([.assets[]? | select(.name == "SHA256SUMS")][0].browser_download_url // "")
        ' <<< "$json"
    )
    [ -n "$tarball_url" ] && [ -n "$sums_url" ] || return 1

    archive="$work/${tarball_url##*/}"
    curl --fail-early -fsSL --connect-timeout 15 --retry 3 "$tarball_url" -o "$archive" "$sums_url" -o "$work/SHA256SUMS" || return 1
    core_install_from_archive "$work" "$archive" "$dest_dir"
}

hand_over_from_cliphist() {
    command -v serpantinum-core >/dev/null 2>&1 || return 0
    bash "$SERPANTINUM_DIR/scripts/migrate_cliphist.sh" 2>/dev/null || true
}

install_core_daemon() {
    local current pinned json tag work dest_dir existing_bin

    echo -e "\n\e[36m[ INFO ]\e[0m $(t "installer.core.installing")"
    current="$(core_installed_version)"
    pinned="$(pinned_daemon_version core)"
    dest_dir="$(daemon_libexec_dir)"

    if [ "$(uname -m)" != "x86_64" ]; then
        echo -e "\e[33m[ WARN ]\e[0m $(t "installer.core.unsupported_arch")"
        [ -n "$current" ] || FAILED_PKGS+=("serpantinum-core")
        return 0
    fi

    if [ -z "$pinned" ]; then
        echo -e "\e[33m[ WARN ]\e[0m $(t "installer.core.download_failed")"
        [ -n "$current" ] || FAILED_PKGS+=("serpantinum-core")
        return 0
    fi

    if [ -n "$current" ] && [ "$pinned" = "$current" ]; then
        existing_bin="$(command -v serpantinum-core 2>/dev/null || true)"
        if [ -n "$existing_bin" ] && [ -f "$existing_bin" ]; then
            install -Dm755 "$(realpath "$existing_bin")" "$dest_dir/serpantinum-core" 2>/dev/null || true
        fi
        echo -e "\e[32m  $(t "installer.core.up_to_date" "version=$current")\e[0m"
        return 0
    fi

    tag="v$pinned"
    if declare -f prefetch_wait >/dev/null && prefetch_wait fast core; then
        local pdir ready_dir ptag archive_name
        pdir="$(prefetch_dir)"
        ready_dir="$pdir/core.ready"
        ptag="$(cat "$ready_dir/tag" 2>/dev/null || true)"
        archive_name="$(cat "$ready_dir/archive_name" 2>/dev/null || true)"
        if [ "$ptag" = "$tag" ] && [ -n "$archive_name" ] && [ -f "$ready_dir/$archive_name" ] && [ -s "$ready_dir/SHA256SUMS" ] && (cd "$ready_dir" && grep -F " $archive_name" SHA256SUMS | sha256sum -c --quiet - >/dev/null 2>&1); then
            if core_install_from_archive "$ready_dir" "$ready_dir/$archive_name" "$dest_dir"; then
                echo -e "\e[32m[ OK ] $(t "installer.core.installed" "version=$pinned")\e[0m"
                rm -rf "$ready_dir"
                return 0
            fi
        fi
        rm -rf "$ready_dir"
    fi

    if ! json="$(core_release_json "$tag")" || [ -z "$json" ]; then
        echo -e "\e[33m[ WARN ]\e[0m $(t "installer.core.download_failed")"
        [ -n "$current" ] || FAILED_PKGS+=("serpantinum-core")
        return 0
    fi

    local cache="${XDG_CACHE_HOME:-$HOME/.cache}"
    mkdir -p "$cache"
    work="$(mktemp -d "$cache/serpantinum-core.XXXXXX")"

    if core_install_prebuilt "$json" "$work" "$dest_dir"; then
        echo -e "\e[32m[ OK ] $(t "installer.core.installed" "version=$pinned")\e[0m"
    else
        echo -e "\e[31m[ FAILED ] $(t "installer.core.install_failed")\e[0m"
        FAILED_PKGS+=("serpantinum-core")
    fi
    rm -rf "$work"
}
