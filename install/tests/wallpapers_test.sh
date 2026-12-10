#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PASS=0
FAIL=0

assert_eq() {
    local label="$1" expected="$2" actual="$3"
    if [[ "$expected" == "$actual" ]]; then
        PASS=$((PASS + 1))
    else
        echo "FAIL: $label (expected='$expected', actual='$actual')"
        FAIL=$((FAIL + 1))
    fi
}

TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

FIXTURES="$TMP_ROOT/fixtures"
mkdir -p "$FIXTURES/flat" "$FIXTURES/nested/shell-wallpapers-master/images"
for name in a.jpg b.png c.webp d.jpeg e.gif; do
    printf 'img-%s' "$name" > "$FIXTURES/flat/$name"
    printf 'img-%s' "$name" > "$FIXTURES/nested/shell-wallpapers-master/images/$name"
done
printf 'preview-data' > "$FIXTURES/nested/shell-wallpapers-master/preview.png"
printf 'readme' > "$FIXTURES/nested/shell-wallpapers-master/README.md"

tar -C "$FIXTURES/flat" -czf "$FIXTURES/wallpapers.tar.gz" a.jpg b.png c.webp d.jpeg e.gif
printf 'a.jpg\nb.png\nc.webp\nd.jpeg\ne.gif\nmy wall.jpg\n../escape.jpg\nREADME.md\n' > "$FIXTURES/manifest.txt"
(cd "$FIXTURES" && sha256sum wallpapers.tar.gz manifest.txt > SHA256SUMS)
printf '0000000000000000000000000000000000000000000000000000000000000000  wallpapers.tar.gz\n' > "$FIXTURES/BAD_SUMS"
tar -C "$FIXTURES/nested" -czf "$FIXTURES/master.tar.gz" shell-wallpapers-master
printf 'not-a-tarball' > "$FIXTURES/corrupt.tar.gz"

H="$TMP_ROOT/case_full"
mkdir -p "$H/.cache/serpantinum-wallpapers"
touch "$H/.cache/serpantinum-wallpapers/legacy"
DOWNLOAD_LOG="$TMP_ROOT/case_full.log"
HOME="$H" XDG_CACHE_HOME="$H/.cache" XDG_STATE_HOME="$H/.local/state" \
I18N_DIR="$REPO_ROOT/src/assets/languages" SERPANTINUM_DIR="$REPO_ROOT/src" \
FIXTURES="$FIXTURES" DOWNLOAD_LOG="$DOWNLOAD_LOG" \
bash -c '
    set -e
    source "'"$REPO_ROOT"'/src/scripts/i18n.sh"
    source "'"$REPO_ROOT"'/install/modules/deploy.sh"
    get_wallpaper_dir() { echo "$HOME/Pictures/Wallpapers"; }
    wallpapers_release_json() {
        printf "{\"tag_name\":\"v2026.11.29\",\"assets\":[{\"name\":\"wallpapers.tar.gz\",\"browser_download_url\":\"https://example.test/wallpapers.tar.gz\"},{\"name\":\"SHA256SUMS\",\"browser_download_url\":\"https://example.test/SHA256SUMS\"}]}"
    }
    wallpapers_download_archive() {
        echo "$1" >> "$DOWNLOAD_LOG"
        cp "$FIXTURES/wallpapers.tar.gz" "$2"
    }
    wallpapers_download_sums() {
        cp "$FIXTURES/SHA256SUMS" "$2"
    }
    install_wallpapers true
' >/dev/null
assert_eq "full pack extracts all 5 wallpapers" "5" "$(find "$H/Pictures/Wallpapers" -maxdepth 1 -type f | wc -l)"
assert_eq "full pack records release version stamp" "2026.11.29" "$(cat "$H/.local/state/serpantinum/wallpapers-version")"
assert_eq "full pack removes legacy clone cache" "0" "$([ -e "$H/.cache/serpantinum-wallpapers" ] && echo 1 || echo 0)"
assert_eq "full pack cleans temp work dirs" "0" "$(find "$H/.cache" -maxdepth 1 -name 'serpantinum-wallpapers.*' | wc -l)"

: > "$DOWNLOAD_LOG"
OUT="$(HOME="$H" XDG_CACHE_HOME="$H/.cache" XDG_STATE_HOME="$H/.local/state" \
I18N_DIR="$REPO_ROOT/src/assets/languages" SERPANTINUM_DIR="$REPO_ROOT/src" \
FIXTURES="$FIXTURES" DOWNLOAD_LOG="$DOWNLOAD_LOG" \
bash -c '
    set -e
    source "'"$REPO_ROOT"'/src/scripts/i18n.sh"
    source "'"$REPO_ROOT"'/install/modules/deploy.sh"
    get_wallpaper_dir() { echo "$HOME/Pictures/Wallpapers"; }
    wallpapers_release_json() {
        printf "{\"tag_name\":\"v2026.11.29\",\"assets\":[{\"name\":\"wallpapers.tar.gz\",\"browser_download_url\":\"https://example.test/wallpapers.tar.gz\"}]}"
    }
    wallpapers_download_archive() {
        echo "$1" >> "$DOWNLOAD_LOG"
        cp "$FIXTURES/wallpapers.tar.gz" "$2"
    }
    install_wallpapers true
')"
assert_eq "up-to-date full pack skips download" "0" "$(wc -l < "$DOWNLOAD_LOG")"
assert_eq "up-to-date message includes version" "1" "$(grep -c '2026.11.29' <<< "$OUT")"

rm -f "$H/Pictures/Wallpapers/"*
: > "$DOWNLOAD_LOG"
HOME="$H" XDG_CACHE_HOME="$H/.cache" XDG_STATE_HOME="$H/.local/state" \
I18N_DIR="$REPO_ROOT/src/assets/languages" SERPANTINUM_DIR="$REPO_ROOT/src" \
FIXTURES="$FIXTURES" DOWNLOAD_LOG="$DOWNLOAD_LOG" \
bash -c '
    set -e
    source "'"$REPO_ROOT"'/src/scripts/i18n.sh"
    source "'"$REPO_ROOT"'/install/modules/deploy.sh"
    get_wallpaper_dir() { echo "$HOME/Pictures/Wallpapers"; }
    wallpapers_release_json() {
        printf "{\"tag_name\":\"v2026.11.29\",\"assets\":[{\"name\":\"wallpapers.tar.gz\",\"browser_download_url\":\"https://example.test/wallpapers.tar.gz\"}]}"
    }
    wallpapers_download_archive() {
        echo "$1" >> "$DOWNLOAD_LOG"
        cp "$FIXTURES/wallpapers.tar.gz" "$2"
    }
    install_wallpapers true
' >/dev/null
assert_eq "wiped wallpaper dir re-downloads despite matching stamp" "5" "$(find "$H/Pictures/Wallpapers" -maxdepth 1 -type f | wc -l)"

H="$TMP_ROOT/case_bad_sum"
HOME="$H" XDG_CACHE_HOME="$H/.cache" XDG_STATE_HOME="$H/.local/state" \
I18N_DIR="$REPO_ROOT/src/assets/languages" SERPANTINUM_DIR="$REPO_ROOT/src" \
FIXTURES="$FIXTURES" \
bash -c '
    set -e
    source "'"$REPO_ROOT"'/src/scripts/i18n.sh"
    source "'"$REPO_ROOT"'/install/modules/deploy.sh"
    get_wallpaper_dir() { echo "$HOME/Pictures/Wallpapers"; }
    wallpapers_release_json() {
        printf "{\"tag_name\":\"v1.0.0\",\"assets\":[{\"name\":\"wallpapers.tar.gz\",\"browser_download_url\":\"https://example.test/wallpapers.tar.gz\"},{\"name\":\"SHA256SUMS\",\"browser_download_url\":\"https://example.test/SHA256SUMS\"}]}"
    }
    wallpapers_download_archive() { cp "$FIXTURES/wallpapers.tar.gz" "$2"; }
    wallpapers_download_sums() { cp "$FIXTURES/BAD_SUMS" "$2"; }
    install_wallpapers true
' >/dev/null
assert_eq "bad checksum installs no files" "0" "$(find "$H/Pictures/Wallpapers" -maxdepth 1 -type f | wc -l)"
assert_eq "bad checksum cleans temp work dirs" "0" "$(find "$H/.cache" -maxdepth 1 -name 'serpantinum-wallpapers.*' | wc -l)"

H="$TMP_ROOT/case_random_manifest"
ARCHIVE_LOG="$TMP_ROOT/case_random_manifest_archive.log"
FILE_LOG="$TMP_ROOT/case_random_manifest_file.log"
: > "$ARCHIVE_LOG"
: > "$FILE_LOG"
HOME="$H" XDG_CACHE_HOME="$H/.cache" XDG_STATE_HOME="$H/.local/state" \
I18N_DIR="$REPO_ROOT/src/assets/languages" SERPANTINUM_DIR="$REPO_ROOT/src" \
FIXTURES="$FIXTURES" ARCHIVE_LOG="$ARCHIVE_LOG" FILE_LOG="$FILE_LOG" \
bash -c '
    set -e
    source "'"$REPO_ROOT"'/src/scripts/i18n.sh"
    source "'"$REPO_ROOT"'/install/modules/deploy.sh"
    get_wallpaper_dir() { echo "$HOME/Pictures/Wallpapers"; }
    wallpapers_release_json() {
        printf "{\"tag_name\":\"v2026.11.29\",\"assets\":[{\"name\":\"wallpapers.tar.gz\",\"browser_download_url\":\"https://example.test/wallpapers.tar.gz\"},{\"name\":\"manifest.txt\",\"browser_download_url\":\"https://example.test/manifest.txt\"},{\"name\":\"SHA256SUMS\",\"browser_download_url\":\"https://example.test/SHA256SUMS\"}]}"
    }
    wallpapers_download_archive() {
        echo "$1" >> "$ARCHIVE_LOG"
        return 1
    }
    wallpapers_download_sums() {
        cp "$FIXTURES/SHA256SUMS" "$2"
    }
    wallpapers_download_file() {
        echo "$1" >> "$FILE_LOG"
        case "$1" in
            */manifest.txt) cp "$FIXTURES/manifest.txt" "$2" ;;
            */images/e.gif) return 1 ;;
            */images/*) printf "img-data" > "$2" ;;
            *) return 1 ;;
        esac
    }
    install_wallpapers false
' >/dev/null
assert_eq "random manifest pack installs 3 wallpapers" "3" "$(find "$H/Pictures/Wallpapers" -maxdepth 1 -type f | wc -l)"
assert_eq "random manifest pack never downloads full tarball" "0" "$(wc -l < "$ARCHIVE_LOG")"
assert_eq "random manifest pack ignores traversal entries" "0" "$(grep -c 'escape\.jpg' "$FILE_LOG" || true)"
assert_eq "random manifest pack does not write full-pack version stamp" "0" "$([ -e "$H/.local/state/serpantinum/wallpapers-version" ] && echo 1 || echo 0)"

H="$TMP_ROOT/case_random"
DOWNLOAD_LOG="$TMP_ROOT/case_random.log"
: > "$DOWNLOAD_LOG"
HOME="$H" XDG_CACHE_HOME="$H/.cache" XDG_STATE_HOME="$H/.local/state" \
I18N_DIR="$REPO_ROOT/src/assets/languages" SERPANTINUM_DIR="$REPO_ROOT/src" \
FIXTURES="$FIXTURES" DOWNLOAD_LOG="$DOWNLOAD_LOG" \
bash -c '
    set -e
    source "'"$REPO_ROOT"'/src/scripts/i18n.sh"
    source "'"$REPO_ROOT"'/install/modules/deploy.sh"
    get_wallpaper_dir() { echo "$HOME/Pictures/Wallpapers"; }
    wallpapers_release_json() {
        printf "{\"tag_name\":\"v1.0.0\",\"assets\":[{\"name\":\"wallpapers.tar.gz\",\"browser_download_url\":\"https://example.test/wallpapers.tar.gz\"}]}"
    }
    wallpapers_download_file() { return 1; }
    wallpapers_download_archive() {
        echo "$1" >> "$DOWNLOAD_LOG"
        cp "$FIXTURES/wallpapers.tar.gz" "$2"
    }
    install_wallpapers false
' >/dev/null
assert_eq "random pack falls back to tarball when manifest unavailable" "3" "$(find "$H/Pictures/Wallpapers" -maxdepth 1 -type f | wc -l)"
assert_eq "random pack does not write full-pack version stamp" "0" "$([ -e "$H/.local/state/serpantinum/wallpapers-version" ] && echo 1 || echo 0)"

: > "$DOWNLOAD_LOG"
HOME="$H" XDG_CACHE_HOME="$H/.cache" XDG_STATE_HOME="$H/.local/state" \
I18N_DIR="$REPO_ROOT/src/assets/languages" SERPANTINUM_DIR="$REPO_ROOT/src" \
FIXTURES="$FIXTURES" DOWNLOAD_LOG="$DOWNLOAD_LOG" \
bash -c '
    set -e
    source "'"$REPO_ROOT"'/src/scripts/i18n.sh"
    source "'"$REPO_ROOT"'/install/modules/deploy.sh"
    get_wallpaper_dir() { echo "$HOME/Pictures/Wallpapers"; }
    wallpapers_release_json() { echo "should-not-be-called" >> "$DOWNLOAD_LOG"; }
    wallpapers_download_archive() { echo "$1" >> "$DOWNLOAD_LOG"; }
    install_wallpapers false
' >/dev/null
assert_eq "random pack skips API and download when wallpapers already exist" "0" "$(wc -l < "$DOWNLOAD_LOG")"

H="$TMP_ROOT/case_fallback"
HOME="$H" XDG_CACHE_HOME="$H/.cache" XDG_STATE_HOME="$H/.local/state" \
I18N_DIR="$REPO_ROOT/src/assets/languages" SERPANTINUM_DIR="$REPO_ROOT/src" \
FIXTURES="$FIXTURES" \
bash -c '
    set -e
    source "'"$REPO_ROOT"'/src/scripts/i18n.sh"
    source "'"$REPO_ROOT"'/install/modules/deploy.sh"
    get_wallpaper_dir() { echo "$HOME/Pictures/Wallpapers"; }
    wallpapers_release_json() { return 1; }
    wallpapers_download_archive() {
        case "$1" in
            */archive/refs/heads/master.tar.gz) cp "$FIXTURES/master.tar.gz" "$2" ;;
            *) return 1 ;;
        esac
    }
    install_wallpapers true
' >/dev/null
assert_eq "fallback archive extracts 5 wallpapers from nested images dir" "5" "$(find "$H/Pictures/Wallpapers" -maxdepth 1 -type f | wc -l)"
assert_eq "fallback archive excludes root preview.png" "0" "$([ -e "$H/Pictures/Wallpapers/preview.png" ] && echo 1 || echo 0)"
assert_eq "fallback archive does not write version stamp" "0" "$([ -e "$H/.local/state/serpantinum/wallpapers-version" ] && echo 1 || echo 0)"

H="$TMP_ROOT/case_corrupt"
HOME="$H" XDG_CACHE_HOME="$H/.cache" XDG_STATE_HOME="$H/.local/state" \
I18N_DIR="$REPO_ROOT/src/assets/languages" SERPANTINUM_DIR="$REPO_ROOT/src" \
FIXTURES="$FIXTURES" \
bash -c '
    set -e
    source "'"$REPO_ROOT"'/src/scripts/i18n.sh"
    source "'"$REPO_ROOT"'/install/modules/deploy.sh"
    get_wallpaper_dir() { echo "$HOME/Pictures/Wallpapers"; }
    wallpapers_release_json() {
        printf "{\"tag_name\":\"v1.0.0\",\"assets\":[{\"name\":\"wallpapers.tar.gz\",\"browser_download_url\":\"https://example.test/wallpapers.tar.gz\"}]}"
    }
    wallpapers_download_archive() { cp "$FIXTURES/corrupt.tar.gz" "$2"; }
    install_wallpapers true
' >/dev/null
assert_eq "corrupt archive installs no files and does not abort" "0" "$(find "$H/Pictures/Wallpapers" -maxdepth 1 -type f | wc -l)"
assert_eq "corrupt archive cleans temp work dirs" "0" "$(find "$H/.cache" -maxdepth 1 -name 'serpantinum-wallpapers.*' | wc -l)"

wallpaper_dir_for() {
    HOME="$1" XDG_CONFIG_HOME="${2:-$1/.config}" bash -c '
        source "'"$REPO_ROOT"'/install/modules/deploy.sh"
        get_wallpaper_dir
    '
}

H="$TMP_ROOT/case_dir_xdg"
mkdir -p "$H/.config"
printf 'XDG_PICTURES_DIR="$HOME/Изображения"\n' > "$H/.config/user-dirs.dirs"
assert_eq "no saved dir follows XDG pictures dir" "$H/Изображения/Wallpapers" "$(wallpaper_dir_for "$H")"

H="$TMP_ROOT/case_dir_saved"
mkdir -p "$H/.config/serpantinum"
printf 'XDG_PICTURES_DIR="$HOME/Изображения"\n' > "$H/.config/user-dirs.dirs"
printf '{"wallpaperDir":"%s"}' "$H/Pictures/Wallpapers" > "$H/.config/serpantinum/settings.json"
assert_eq "saved wallpaperDir wins over XDG pictures dir" "$H/Pictures/Wallpapers" "$(wallpaper_dir_for "$H")"

printf '{"wallpaperDir":"","wallpaper_dir":"%s"}' "$H/legacy" > "$H/.config/serpantinum/settings.json"
assert_eq "empty wallpaperDir falls back to legacy wallpaper_dir" "$H/legacy" "$(wallpaper_dir_for "$H")"

printf '{"wallpaperDir":""}' > "$H/.config/serpantinum/settings.json"
assert_eq "empty saved dir falls back to XDG pictures dir" "$H/Изображения/Wallpapers" "$(wallpaper_dir_for "$H")"

printf 'not json' > "$H/.config/serpantinum/settings.json"
assert_eq "unreadable settings fall back to XDG pictures dir" "$H/Изображения/Wallpapers" "$(wallpaper_dir_for "$H")"

H="$TMP_ROOT/case_dir_xdg_config"
mkdir -p "$H/cfg/serpantinum"
printf '{"wallpaperDir":"%s"}' "$H/custom" > "$H/cfg/serpantinum/settings.json"
assert_eq "saved dir is read from XDG_CONFIG_HOME" "$H/custom" "$(wallpaper_dir_for "$H" "$H/cfg")"

H="$TMP_ROOT/case_copy_fail"
DOWNLOAD_LOG="$TMP_ROOT/case_copy_fail.log"
HOME="$H" XDG_CACHE_HOME="$H/.cache" XDG_STATE_HOME="$H/.local/state" \
I18N_DIR="$REPO_ROOT/src/assets/languages" SERPANTINUM_DIR="$REPO_ROOT/src" \
FIXTURES="$FIXTURES" DOWNLOAD_LOG="$DOWNLOAD_LOG" \
bash -c '
    set -e
    source "'"$REPO_ROOT"'/src/scripts/i18n.sh"
    source "'"$REPO_ROOT"'/install/modules/deploy.sh"
    get_wallpaper_dir() { echo "$HOME/Pictures/Wallpapers"; }
    wallpapers_release_json() {
        printf "{\"tag_name\":\"v2026.11.29\",\"assets\":[{\"name\":\"wallpapers.tar.gz\",\"browser_download_url\":\"https://example.test/wallpapers.tar.gz\"}]}"
    }
    wallpapers_download_archive() { cp "$FIXTURES/wallpapers.tar.gz" "$2"; }
    mv() { [[ "${@: -1}" == "$HOME/Pictures/Wallpapers/" ]] && return 1; command mv "$@"; }
    cp() { [[ "${@: -1}" == "$HOME/Pictures/Wallpapers/" ]] && return 1; command cp "$@"; }
    install_wallpapers true
' > "$TMP_ROOT/case_copy_fail.out"
assert_eq "failed copies are not counted" "0" "$(tr '\r' '\n' < "$TMP_ROOT/case_copy_fail.out" | grep -cE '\([1-9][0-9]*/5\)' || true)"
assert_eq "failed copies do not stamp the pack version" "0" "$([ -e "$H/.local/state/serpantinum/wallpapers-version" ] && echo 1 || echo 0)"

echo "Passed: $PASS, Failed: $FAIL"
[ "$FAIL" -eq 0 ]
