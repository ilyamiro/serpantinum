#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PASS=0
FAIL=0

assert_true() {
    local label="$1"
    shift
    if "$@"; then
        PASS=$((PASS + 1))
    else
        echo "FAIL: $label"
        FAIL=$((FAIL + 1))
    fi
}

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
trap 'chmod -R u+w "$TMP_ROOT" 2>/dev/null || true; rm -rf "$TMP_ROOT"' EXIT

run_deploy() {
    local case_dir="$1"
    local install_state="$2"
    local is_reinstall="$3"
    shift 3
    local comps=("$@")

    local fake_home="$case_dir/home"
    local fake_config="${OVERRIDE_XDG_CONFIG_HOME:-$fake_home/.config}"
    local fake_data="$fake_home/.local/share"
    local fake_state="$fake_home/.local/state"
    local fake_sys="$case_dir/sys"
    mkdir -p "$fake_home/.local/bin" "$fake_home/.config" "$fake_data" "$fake_state" "$fake_sys/bin" "$case_dir/libexec"
    printf '#!/bin/sh\n[ "$1" = keymap ] && [ -n "$FAKE_KEYMAP" ] && echo "$FAKE_KEYMAP"\n' > "$case_dir/libexec/serpantinum-core"
    chmod +x "$case_dir/libexec/serpantinum-core"

    HOME="$fake_home" \
    XDG_CONFIG_HOME="$fake_config" \
    XDG_DATA_HOME="$fake_data" \
    XDG_STATE_HOME="$fake_state" \
    SERPANTINUM_SYSTEM_PREFIX="$fake_sys" \
    SERPANTINUM_STAGE_LIBEXEC_DIR="$case_dir/libexec" \
    FAKE_KEYMAP="${FAKE_KEYMAP:-}" \
    PROJECT_ROOT="$REPO_ROOT" \
    SERPANTINUM_DIR="$REPO_ROOT/src" \
    I18N_DIR="$REPO_ROOT/src/assets/languages" \
    bash -euo pipefail -c '
        source "'"$REPO_ROOT"'/src/scripts/i18n.sh"
        source "'"$REPO_ROOT"'/install/modules/daemons.sh"
        source "'"$REPO_ROOT"'/install/modules/deploy.sh"
        python3() { return 0; }
        sudo() { "$@"; }
        restart_daemon_if_running() { return 0; }
        remove_settings_desktop_entry() { return 0; }
        setup_pam_service() { return 0; }
        deploy_package "'"$REPO_ROOT"'" "" "deadbeef" "'"$is_reinstall"'" "'"$install_state"'" "$@"
    ' _ "${comps[@]}"
}

C="$TMP_ROOT/case_fresh"
run_deploy "$C" fresh false hyprland
assert_true "fresh: hypr dir created" test -d "$C/home/.config/hypr"
assert_true "fresh: hypr dir is not symlink" test ! -L "$C/home/.config/hypr"
assert_true "fresh: hyprland.lua copied" test -f "$C/home/.config/hypr/hyprland.lua"
assert_true "fresh: keybinds.lua copied" test -f "$C/home/.config/hypr/config/keybinds.lua"
assert_true "fresh: kitty.conf copied" test -f "$C/home/.config/kitty/kitty.conf"
assert_true "fresh: no backup dir created" test ! -e "$C/home/.config/hypr_backup"

C="$TMP_ROOT/case_real_stale"
mkdir -p "$C/home/.config/hypr/old dir/sub" "$C/home/.config/hypr/empty_dir" "$C/home/.config/hypr/.hidden_dir"
printf 'legacy' > "$C/home/.config/hypr/hyprland.conf"
printf 'spaces' > "$C/home/.config/hypr/file with spaces.txt"
printf 'nested' > "$C/home/.config/hypr/old dir/sub/stale.txt"
printf 'dot' > "$C/home/.config/hypr/.hidden_file"
printf 'dot2' > "$C/home/.config/hypr/.hidden_dir/inside"
ln -s "/nonexistent/target" "$C/home/.config/hypr/stale_link"
run_deploy "$C" fresh false hyprland
assert_true "real_stale: hyprland.lua deployed" test -f "$C/home/.config/hypr/hyprland.lua"
assert_true "real_stale: hyprland.conf removed" test ! -e "$C/home/.config/hypr/hyprland.conf"
assert_true "real_stale: spaced file removed" test ! -e "$C/home/.config/hypr/file with spaces.txt"
assert_true "real_stale: hidden file removed" test ! -e "$C/home/.config/hypr/.hidden_file"
assert_true "real_stale: hidden dir removed" test ! -e "$C/home/.config/hypr/.hidden_dir"
assert_true "real_stale: stale symlink removed" test ! -L "$C/home/.config/hypr/stale_link"
assert_true "real_stale: nested stale dir removed" test ! -e "$C/home/.config/hypr/old dir"
assert_true "real_stale: empty dir removed" test ! -e "$C/home/.config/hypr/empty_dir"
BACKUP_PATH="$(find "$C/home/.config/hypr_backup" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
assert_true "real_stale: backup contains hyprland.conf" test -f "$BACKUP_PATH/hyprland.conf"
assert_true "real_stale: backup contains spaced file" test -f "$BACKUP_PATH/file with spaces.txt"
assert_true "real_stale: backup contains hidden file" test -f "$BACKUP_PATH/.hidden_file"

C="$TMP_ROOT/case_abs_symlink"
mkdir -p "$C/dotfiles/hypr/scripts" "$C/dotfiles/hypr/.git" "$C/dotfiles/hypr/empty_keep" "$C/home/.config"
printf 'old_conf' > "$C/dotfiles/hypr/hyprland.conf"
printf 'readme' > "$C/dotfiles/hypr/README.md"
printf 'ref: refs/heads/main\n' > "$C/dotfiles/hypr/.git/HEAD"
printf '#!/bin/sh\n' > "$C/dotfiles/hypr/scripts/custom.sh"
ln -s "$C/dotfiles/hypr" "$C/home/.config/hypr"
run_deploy "$C" fresh false hyprland
assert_true "abs_symlink: entry-point link survives" test -L "$C/home/.config/hypr"
assert_eq "abs_symlink: link target unchanged" "$C/dotfiles/hypr" "$(readlink "$C/home/.config/hypr")"
assert_true "abs_symlink: hyprland.lua accessible via link" test -f "$C/home/.config/hypr/hyprland.lua"
assert_true "abs_symlink: keybinds.lua accessible via link" test -f "$C/home/.config/hypr/config/keybinds.lua"
assert_true "abs_symlink: hyprland.conf preserved" test -f "$C/dotfiles/hypr/hyprland.conf"
assert_true "abs_symlink: README.md preserved" test -f "$C/dotfiles/hypr/README.md"
assert_true "abs_symlink: .git/HEAD preserved" test -f "$C/dotfiles/hypr/.git/HEAD"
assert_true "abs_symlink: custom script preserved" test -f "$C/dotfiles/hypr/scripts/custom.sh"
assert_true "abs_symlink: empty dir preserved" test -d "$C/dotfiles/hypr/empty_keep"
BACKUP_PATH="$(find "$C/home/.config/hypr_backup" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
assert_true "abs_symlink: backup created" test -f "$BACKUP_PATH/README.md"

C="$TMP_ROOT/case_rel_symlink"
mkdir -p "$C/home/dotfiles/niri" "$C/home/.config"
printf 'notes' > "$C/home/dotfiles/niri/notes.txt"
ln -s "../dotfiles/niri" "$C/home/.config/niri"
run_deploy "$C" fresh false niri
assert_true "rel_symlink: niri link survives" test -L "$C/home/.config/niri"
assert_eq "rel_symlink: relative target preserved" "../dotfiles/niri" "$(readlink "$C/home/.config/niri")"
assert_true "rel_symlink: config.kdl deployed" test -f "$C/home/.config/niri/config.kdl"
assert_true "rel_symlink: notes.txt preserved" test -f "$C/home/dotfiles/niri/notes.txt"

C="$TMP_ROOT/case_chain_symlink"
mkdir -p "$C/real_sway" "$C/home/.config"
printf 'keep' > "$C/real_sway/keep.txt"
ln -s "$C/real_sway" "$C/mid_sway"
ln -s "$C/mid_sway" "$C/home/.config/sway"
run_deploy "$C" fresh false sway
assert_true "chain_symlink: sway link survives" test -L "$C/home/.config/sway"
assert_eq "chain_symlink: link target preserved" "$C/mid_sway" "$(readlink "$C/home/.config/sway")"
assert_true "chain_symlink: sway config deployed" test -f "$C/home/.config/sway/config"
assert_true "chain_symlink: keep.txt preserved" test -f "$C/real_sway/keep.txt"

C="$TMP_ROOT/case_multi"
mkdir -p "$C/dots/hypr" "$C/dots/mango" "$C/home/.config/niri"
printf 'keep_h' > "$C/dots/hypr/extra.txt"
printf 'keep_m' > "$C/dots/mango/extra.txt"
printf 'stale_n' > "$C/home/.config/niri/stale.kdl"
ln -s "$C/dots/hypr" "$C/home/.config/hypr"
ln -s "$C/dots/mango" "$C/home/.config/mango"
run_deploy "$C" fresh false hyprland niri sway mango umbriel
assert_true "multi: hypr symlink survives" test -L "$C/home/.config/hypr"
assert_true "multi: hypr extra preserved" test -f "$C/dots/hypr/extra.txt"
assert_true "multi: niri stale removed" test ! -e "$C/home/.config/niri/stale.kdl"
assert_true "multi: niri config.kdl deployed" test -f "$C/home/.config/niri/config.kdl"
assert_true "multi: sway config deployed" test -f "$C/home/.config/sway/config"
assert_true "multi: mango symlink survives" test -L "$C/home/.config/mango"
assert_true "multi: mango extra preserved" test -f "$C/dots/mango/extra.txt"
assert_true "multi: mango config.conf deployed" test -f "$C/home/.config/mango/config.conf"
assert_true "multi: umbriel config.toml deployed" test -f "$C/home/.config/umbriel/config.toml"

C="$TMP_ROOT/case_ro_symlink"
mkdir -p "$C/nixstore/hypr" "$C/home/.config"
printf 'nix_conf' > "$C/nixstore/hypr/hyprland.conf"
chmod -R 555 "$C/nixstore/hypr"
ln -s "$C/nixstore/hypr" "$C/home/.config/hypr"
run_deploy "$C" fresh false hyprland
assert_true "ro_symlink: replaced with real dir" test -d "$C/home/.config/hypr" -a ! -L "$C/home/.config/hypr"
assert_true "ro_symlink: hyprland.lua deployed" test -f "$C/home/.config/hypr/hyprland.lua"
assert_true "ro_symlink: nixstore untouched" test -f "$C/nixstore/hypr/hyprland.conf"
BACKUP_PATH="$(find "$C/home/.config/hypr_backup" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
assert_true "ro_symlink: backup created and writable" test -f "$BACKUP_PATH/hyprland.conf" -a -w "$BACKUP_PATH"

C="$TMP_ROOT/case_dangling"
mkdir -p "$C/home/.config"
ln -s "$C/does_not_exist" "$C/home/.config/hypr"
run_deploy "$C" fresh false hyprland
assert_true "dangling: replaced with real dir" test -d "$C/home/.config/hypr" -a ! -L "$C/home/.config/hypr"
assert_true "dangling: hyprland.lua deployed" test -f "$C/home/.config/hypr/hyprland.lua"

C="$TMP_ROOT/case_regular_file"
mkdir -p "$C/home/.config"
printf 'not_a_dir' > "$C/home/.config/hypr"
run_deploy "$C" fresh false hyprland
assert_true "regular_file: replaced with real dir" test -d "$C/home/.config/hypr"
assert_true "regular_file: hyprland.lua deployed" test -f "$C/home/.config/hypr/hyprland.lua"
BACKUP_PATH="$(find "$C/home/.config/hypr_backup" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
assert_eq "regular_file: backup saved contents" "not_a_dir" "$(cat "$BACKUP_PATH/hypr")"

C="$TMP_ROOT/case_file_symlink"
mkdir -p "$C/dotfiles" "$C/home/.config"
printf 'linked_file' > "$C/dotfiles/hypr_file"
ln -s "$C/dotfiles/hypr_file" "$C/home/.config/hypr"
run_deploy "$C" fresh false hyprland
assert_true "file_symlink: replaced with real dir" test -d "$C/home/.config/hypr" -a ! -L "$C/home/.config/hypr"
assert_true "file_symlink: hyprland.lua deployed" test -f "$C/home/.config/hypr/hyprland.lua"
assert_eq "file_symlink: original file untouched" "linked_file" "$(cat "$C/dotfiles/hypr_file")"
BACKUP_PATH="$(find "$C/home/.config/hypr_backup" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
assert_eq "file_symlink: backup dereferenced file" "linked_file" "$(cat "$BACKUP_PATH/hypr")"

C="$TMP_ROOT/case_stow_per_file"
mkdir -p "$C/dotfiles/hypr" "$C/home/.config/hypr"
printf 'USER_ORIG' > "$C/dotfiles/hypr/hyprland.lua"
printf 'USER_OLD' > "$C/dotfiles/hypr/old.conf"
ln -s "$C/dotfiles/hypr/hyprland.lua" "$C/home/.config/hypr/hyprland.lua"
ln -s "$C/dotfiles/hypr/old.conf" "$C/home/.config/hypr/old.conf"
run_deploy "$C" fresh false hyprland
assert_eq "stow_per_file: dotfiles hyprland.lua not overwritten" "USER_ORIG" "$(cat "$C/dotfiles/hypr/hyprland.lua")"
assert_eq "stow_per_file: dotfiles old.conf not deleted" "USER_OLD" "$(cat "$C/dotfiles/hypr/old.conf")"
assert_true "stow_per_file: deployed hyprland.lua is regular file" test -f "$C/home/.config/hypr/hyprland.lua" -a ! -L "$C/home/.config/hypr/hyprland.lua"
assert_true "stow_per_file: stale per-file link removed" test ! -L "$C/home/.config/hypr/old.conf"

C="$TMP_ROOT/case_ro_per_file"
mkdir -p "$C/nixstore" "$C/home/.config/hypr"
printf 'NIX_ORIG' > "$C/nixstore/hyprland.lua"
chmod 444 "$C/nixstore/hyprland.lua"
ln -s "$C/nixstore/hyprland.lua" "$C/home/.config/hypr/hyprland.lua"
run_deploy "$C" fresh false hyprland
assert_true "ro_per_file: deployed cleanly" test -f "$C/home/.config/hypr/hyprland.lua" -a ! -L "$C/home/.config/hypr/hyprland.lua"
assert_eq "ro_per_file: nixstore file untouched" "NIX_ORIG" "$(cat "$C/nixstore/hyprland.lua")"

C="$TMP_ROOT/case_subdir_symlink"
mkdir -p "$C/dotfiles/hypr_config" "$C/dotfiles/custom_dir" "$C/home/.config/hypr"
printf 'keep_in_config' > "$C/dotfiles/hypr_config/user_extra.lua"
printf 'keep_in_custom' > "$C/dotfiles/custom_dir/important.txt"
ln -s "$C/dotfiles/hypr_config" "$C/home/.config/hypr/config"
ln -s "$C/dotfiles/custom_dir" "$C/home/.config/hypr/custom_dir"
run_deploy "$C" fresh false hyprland
assert_true "subdir_symlink: writable config subdir link survives" test -L "$C/home/.config/hypr/config"
assert_true "subdir_symlink: keybinds.lua deployed through subdir link" test -f "$C/dotfiles/hypr_config/keybinds.lua"
assert_true "subdir_symlink: extra file in config subdir preserved" test -f "$C/dotfiles/hypr_config/user_extra.lua"
assert_true "subdir_symlink: unrelated subdir link unlinked" test ! -L "$C/home/.config/hypr/custom_dir"
assert_true "subdir_symlink: unrelated subdir target untouched" test -f "$C/dotfiles/custom_dir/important.txt"

C="$TMP_ROOT/case_ro_subdir_symlink"
mkdir -p "$C/nix_config" "$C/home/.config/hypr"
printf 'nix_kb' > "$C/nix_config/keybinds.lua"
chmod -R 555 "$C/nix_config"
ln -s "$C/nix_config" "$C/home/.config/hypr/config"
run_deploy "$C" fresh false hyprland
assert_true "ro_subdir_symlink: replaced with real config dir" test -d "$C/home/.config/hypr/config" -a ! -L "$C/home/.config/hypr/config"
assert_true "ro_subdir_symlink: keybinds.lua deployed" test -f "$C/home/.config/hypr/config/keybinds.lua"
assert_eq "ro_subdir_symlink: nix target untouched" "nix_kb" "$(cat "$C/nix_config/keybinds.lua")"

C="$TMP_ROOT/case_collisions"
mkdir -p "$C/home/.config/hypr/hyprland.lua"
printf 'file_collision' > "$C/home/.config/hypr/config"
printf 'dir_collision' > "$C/home/.config/hypr/hyprland.lua/inside"
run_deploy "$C" fresh false hyprland
assert_true "collisions: config is now dir" test -d "$C/home/.config/hypr/config"
assert_true "collisions: keybinds.lua deployed" test -f "$C/home/.config/hypr/config/keybinds.lua"
assert_true "collisions: hyprland.lua is now file" test -f "$C/home/.config/hypr/hyprland.lua"
BACKUP_PATH="$(find "$C/home/.config/hypr_backup" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
assert_eq "collisions: backup preserved colliding file" "file_collision" "$(cat "$BACKUP_PATH/config")"
assert_eq "collisions: backup preserved colliding dir" "dir_collision" "$(cat "$BACKUP_PATH/hyprland.lua/inside")"

C="$TMP_ROOT/case_ro_file_in_symlink"
mkdir -p "$C/dotfiles/hypr/config" "$C/home/.config"
printf 'RO_KEYBINDS' > "$C/dotfiles/hypr/config/keybinds.lua"
chmod 444 "$C/dotfiles/hypr/config/keybinds.lua"
ln -s "$C/dotfiles/hypr" "$C/home/.config/hypr"
run_deploy "$C" fresh false hyprland
assert_true "ro_file_in_symlink: root symlink survives" test -L "$C/home/.config/hypr"
assert_true "ro_file_in_symlink: keybinds.lua updated" grep -q "serpantinum" "$C/home/.config/hypr/config/keybinds.lua"

C="$TMP_ROOT/case_update"
mkdir -p "$C/dotfiles/hypr" "$C/home/.config/kitty"
printf 'CUSTOM_HYPR' > "$C/dotfiles/hypr/hyprland.lua"
printf 'CUSTOM_KITTY' > "$C/home/.config/kitty/kitty.conf"
ln -s "$C/dotfiles/hypr" "$C/home/.config/hypr"
run_deploy "$C" current false hyprland
assert_true "update: symlink untouched" test -L "$C/home/.config/hypr"
assert_eq "update: hyprland.lua untouched" "CUSTOM_HYPR" "$(cat "$C/dotfiles/hypr/hyprland.lua")"
assert_eq "update: kitty.conf untouched" "CUSTOM_KITTY" "$(cat "$C/home/.config/kitty/kitty.conf")"
assert_true "update: no backup created" test ! -e "$C/home/.config/hypr_backup"

C="$TMP_ROOT/case_reinstall"
mkdir -p "$C/dotfiles/hypr" "$C/home/.config"
printf 'KEEP_REINSTALL' > "$C/dotfiles/hypr/README.md"
ln -s "$C/dotfiles/hypr" "$C/home/.config/hypr"
run_deploy "$C" current true hyprland
assert_true "reinstall: symlink survives" test -L "$C/home/.config/hypr"
assert_true "reinstall: hyprland.lua deployed" test -f "$C/home/.config/hypr/hyprland.lua"
assert_true "reinstall: README.md preserved" test -f "$C/dotfiles/hypr/README.md"

C="$TMP_ROOT/case_trailing_xdg"
mkdir -p "$C/custom_cfg/hypr" "$C/dotfiles/niri"
printf 'stale' > "$C/custom_cfg/hypr/stale.conf"
printf 'keep' > "$C/dotfiles/niri/keep.txt"
ln -s "$C/dotfiles/niri" "$C/custom_cfg/niri"
OVERRIDE_XDG_CONFIG_HOME="$C/custom_cfg/" run_deploy "$C" fresh false hyprland niri
assert_true "trailing_xdg: hypr stale removed" test ! -e "$C/custom_cfg/hypr/stale.conf"
assert_true "trailing_xdg: hyprland.lua deployed" test -f "$C/custom_cfg/hypr/hyprland.lua"
assert_true "trailing_xdg: niri symlink survives" test -L "$C/custom_cfg/niri"
assert_true "trailing_xdg: niri keep preserved" test -f "$C/dotfiles/niri/keep.txt"

C="$TMP_ROOT/case_kitty_writable_link"
mkdir -p "$C/dotfiles/kitty" "$C/home/.config"
printf 'theme' > "$C/dotfiles/kitty/theme.conf"
ln -s "$C/dotfiles/kitty" "$C/home/.config/kitty"
run_deploy "$C" fresh false
assert_true "kitty_writable_link: link survives" test -L "$C/home/.config/kitty"
assert_true "kitty_writable_link: kitty.conf deployed" test -f "$C/dotfiles/kitty/kitty.conf"
assert_true "kitty_writable_link: theme.conf preserved" test -f "$C/dotfiles/kitty/theme.conf"

C="$TMP_ROOT/case_kitty_dangling"
mkdir -p "$C/home/.config"
ln -s "$C/missing_kitty" "$C/home/.config/kitty"
run_deploy "$C" fresh false
assert_true "kitty_dangling: replaced with real dir" test -d "$C/home/.config/kitty" -a ! -L "$C/home/.config/kitty"
assert_true "kitty_dangling: kitty.conf deployed" test -f "$C/home/.config/kitty/kitty.conf"

C="$TMP_ROOT/case_kitty_ro"
mkdir -p "$C/nix_kitty" "$C/home/.config"
chmod 555 "$C/nix_kitty"
ln -s "$C/nix_kitty" "$C/home/.config/kitty"
run_deploy "$C" fresh false
assert_true "kitty_ro: replaced with real dir" test -d "$C/home/.config/kitty" -a ! -L "$C/home/.config/kitty"
assert_true "kitty_ro: kitty.conf deployed" test -f "$C/home/.config/kitty/kitty.conf"

C="$TMP_ROOT/case_kitty_per_file"
mkdir -p "$C/dotfiles/kitty" "$C/home/.config/kitty"
printf 'USER_KITTY' > "$C/dotfiles/kitty/kitty.conf"
ln -s "$C/dotfiles/kitty/kitty.conf" "$C/home/.config/kitty/kitty.conf"
run_deploy "$C" fresh false
assert_eq "kitty_per_file: dotfiles kitty.conf not overwritten" "USER_KITTY" "$(cat "$C/dotfiles/kitty/kitty.conf")"
assert_true "kitty_per_file: deployed kitty.conf is regular file" test -f "$C/home/.config/kitty/kitty.conf" -a ! -L "$C/home/.config/kitty/kitty.conf"

layout_lines() {
    local cfg="$1/home/.config"
    grep -hE '(layout|variant|options)[[:space:]=]+"?[a-z]' \
        "$cfg/hypr/config/settings.lua" "$cfg/niri/config/input.kdl" "$cfg/sway/configDir/input" \
        "$cfg/mango/config/input.conf" "$cfg/umbriel/config/input.toml" | sed 's/^[[:space:]]*//'
}

ALL_COMPOSITORS=(hyprland niri sway mango umbriel)
KEPT_LAYOUT='kb_layout = "us,de",
kb_variant = "dvorak,nodeadkeys",
kb_options = "grp:win_space_toggle,caps:escape",
layout "us,de"
variant "dvorak,nodeadkeys"
options "grp:win_space_toggle,caps:escape"
xkb_layout "us,de"
xkb_variant "dvorak,nodeadkeys"
xkb_options "grp:win_space_toggle,caps:escape"
xkb_rules_layout=us,de
xkb_rules_variant=dvorak,nodeadkeys
xkb_rules_options=grp:win_space_toggle,caps:escape
layout = "us,de"
variant = "dvorak,nodeadkeys"
options = "grp:win_space_toggle,caps:escape"'
KEYMAP='{"layout":"us,de","variant":"dvorak,nodeadkeys","options":"grp:win_space_toggle,caps:escape","unmatched":["mystery(one)"]}'

C="$TMP_ROOT/case_layout_fresh"
OUT="$(FAKE_KEYMAP="$KEYMAP" run_deploy "$C" fresh false "${ALL_COMPOSITORS[@]}")"
assert_eq "layout_fresh: kept in every compositor" "$KEPT_LAYOUT" "$(layout_lines "$C")"
assert_true "layout_fresh: layout reported" grep -qF "us,de (dvorak,nodeadkeys)" <<< "$OUT"
assert_true "layout_fresh: lost option reported" grep -qF "mystery(one)" <<< "$OUT"
BEFORE="$(layout_lines "$C")"
FAKE_KEYMAP='{"layout":"fr","variant":"","options":"","unmatched":[]}' run_deploy "$C" current false "${ALL_COMPOSITORS[@]}" >/dev/null
assert_eq "layout_update: untouched" "$BEFORE" "$(layout_lines "$C")"
FAKE_KEYMAP='{"layout":"ru","variant":"","options":"caps:escape","unmatched":[]}' run_deploy "$C" current true "${ALL_COMPOSITORS[@]}" >/dev/null
assert_eq "layout_reinstall: kept with our toggle" 'kb_layout = "ru",
kb_options = "caps:escape,grp:alt_shift_toggle",' "$(layout_lines "$C" | head -n 2)"

C="$TMP_ROOT/case_layout_unknown"
run_deploy "$C" fresh false "${ALL_COMPOSITORS[@]}" >/dev/null
assert_true "layout_unknown: shipped configs unchanged" diff -r "$REPO_ROOT/compositors/niri" "$C/home/.config/niri"
FAKE_KEYMAP='{"layout":"us|x","variant":"","options":"","unmatched":[]}' run_deploy "$C" current true "${ALL_COMPOSITORS[@]}" >/dev/null
assert_true "layout_invalid: shipped configs unchanged" diff -r "$REPO_ROOT/compositors/hyprland" "$C/home/.config/hypr"

echo "Passed: $PASS, Failed: $FAIL"
[ "$FAIL" -eq 0 ]
