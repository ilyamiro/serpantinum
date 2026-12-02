#!/usr/bin/env bash

set -u

REPO_ROOT="$(dirname "$(dirname "$(dirname "$(realpath "${BASH_SOURCE[0]}")")")")"
SCRIPT="$REPO_ROOT/src/scripts/migrate_cliphist.sh"
SANDBOX="$(mktemp -d)"
PIDS="$SANDBOX/pids"
OUT="$SANDBOX/out.log"
STUBS="$SANDBOX/stubs"
TOOLS="$SANDBOX/tools"
FAKE_BIN="$SANDBOX/fakebin"
REAL_PGREP="$(command -v pgrep)"

cleanup() {
    local pid
    while read -r pid; do
        [ -n "$pid" ] && kill -KILL "$pid" 2>/dev/null
    done < "$PIDS"
    rm -rf "$SANDBOX"
}
: > "$PIDS"
trap cleanup EXIT

failures=0
check() {
    if eval "$2"; then
        echo "ok    $1"
    else
        echo "FAIL  $1"
        failures=$((failures + 1))
    fi
}

mkdir -p "$STUBS" "$TOOLS" "$FAKE_BIN"
for tool in bash cat cp sed grep mkdir rm sleep seq dirname realpath id touch ln chmod readlink sort head tail tr cut awk basename env; do
    path="$(command -v "$tool")" && ln -s "$path" "$TOOLS/$tool"
done

stub() {
    printf '#!/usr/bin/env bash\n%s\n' "$2" > "$STUBS/$1"
    chmod +x "$STUBS/$1"
}
stub pgrep "\"$REAL_PGREP\" \"\$@\" | grep -Fxf \"$PIDS\""
printf '#!/usr/bin/env bash\nwhile :; do sleep 0.2; done\n' > "$FAKE_BIN/wl-paste"
chmod +x "$FAKE_BIN/wl-paste"

export PATH="$STUBS:$TOOLS"
export LANG=C
unset LC_ALL LC_MESSAGES
export SERPANTINUM_DIR="$REPO_ROOT/src"
export XDG_RUNTIME_DIR="$SANDBOX/run"
mkdir -p "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"

core_version() {
    if [ -z "$1" ]; then
        rm -f "$STUBS/serpantinum-core"
    else
        stub serpantinum-core "[ \"\$1\" = --version ] && echo 'serpantinum-core $1'"
    fi
}

reset_home() {
    export HOME="$SANDBOX/home-$1"
    export XDG_CONFIG_HOME="$HOME/.config"
    MARKER="$HOME/.local/state/serpantinum/cliphist-migrated"
    mkdir -p "$HOME"
}

spawn_watcher() {
    ( exec -a "$1" "$FAKE_BIN/wl-paste" "${@:2}" >/dev/null 2>&1 & echo "$!" >> "$PIDS"; echo "$!" > "$SANDBOX/last-pid" )
    cat "$SANDBOX/last-pid"
}

alive() {
    [ -r "/proc/$1/stat" ] && awk '{ exit ($3 == "Z") }' "/proc/$1/stat"
}

run_migration() {
    bash "$SCRIPT" > "$OUT" 2>&1
}

write_shipped_autostart() {
    local base="$1"
    mkdir -p "$base/hypr/config" "$base/niri/config" "$base/sway/configDir" "$base/mango/config" "$base/umbriel/config"
    cat > "$base/hypr/config/autostart.lua" <<'EOF'
hl.on("hyprland.start", function()
  hl.exec_cmd("wl-paste --type text --watch cliphist store")
  hl.exec_cmd("wl-paste --type image --watch cliphist store")
  hl.exec_cmd("serpantinumd start")
end)
EOF
    printf 'exec-once = wl-paste --type text --watch cliphist store\nexec-once=wl-paste --type image --watch cliphist store\nexec-once = serpantinumd start\n' > "$base/hypr/config/autostart.conf"
    printf 'spawn-at-startup "bash" "-c" "wl-paste --type text --watch cliphist store"\nspawn-at-startup "bash" "-c" "wl-paste --type image --watch cliphist store"\nspawn-at-startup "serpantinumd" "start"\n' > "$base/niri/config/autostart.kdl"
    printf 'exec wl-paste --type text --watch cliphist store\nexec wl-paste --type image --watch cliphist store\nexec serpantinumd start\n' > "$base/sway/configDir/autostart"
    printf 'exec_once=wl-paste --type text --watch cliphist store\nexec_once=wl-paste --type image --watch cliphist store\nexec_once=serpantinumd start\n' > "$base/mango/config/autostart.conf"
    cat > "$base/umbriel/config/autostart.toml" <<'EOF'
[general]
show_cheatsheet = false
autostart = [
  "wl-paste --type text --watch cliphist store",
  "wl-paste --type image --watch cliphist store",
  "serpantinumd start",
]
EOF
}

SHIPPED=(hypr/config/autostart.lua hypr/config/autostart.conf niri/config/autostart.kdl sway/configDir/autostart mango/config/autostart.conf umbriel/config/autostart.toml)

echo "== with a serpantinum-core that does not keep the history yet"
core_version 0.8.2
reset_home old-core
write_shipped_autostart "$XDG_CONFIG_HOME"
watcher="$(spawn_watcher wl-paste --type text --watch cliphist store)"
run_migration
check "nothing is touched" "[ ! -f '$MARKER' ] && grep -q cliphist '$XDG_CONFIG_HOME/sway/configDir/autostart'"
check "its watcher keeps running" "alive $watcher"
core_version ""
run_migration
check "nothing is touched without serpantinum-core" "[ ! -f '$MARKER' ] && grep -q cliphist '$XDG_CONFIG_HOME/niri/config/autostart.kdl'"
kill -KILL "$watcher" 2>/dev/null

core_version 0.9.0

echo "== a user updating from cliphist"
reset_home update
write_shipped_autostart "$XDG_CONFIG_HOME"
printf 'exec wl-paste --type text --watch cliphist store\n' > "$XDG_CONFIG_HOME/sway/configDir/mine"
printf 'exec wl-paste --watch cliphist store -max-items 9000\n' >> "$XDG_CONFIG_HOME/sway/configDir/autostart"
text_watcher="$(spawn_watcher wl-paste --type text --watch cliphist store)"
image_watcher="$(spawn_watcher /usr/bin/wl-paste --type image --watch cliphist store)"
own_watcher="$(spawn_watcher wl-paste --watch cliphist store -max-items 9000)"
other_paste="$(spawn_watcher wl-paste --watch my-script)"
run_migration
check "exit status is zero" "[ $? -eq 0 ]"
for f in "${SHIPPED[@]}"; do
    check "$f: lines removed" "! grep -q 'type .* cliphist store' '$XDG_CONFIG_HOME/$f'"
    check "$f: other lines kept" "grep -q 'serpantinumd' '$XDG_CONFIG_HOME/$f'"
    check "$f: backup written" "[ \"\$(grep -cE 'type (text|image) --watch cliphist store' '$XDG_CONFIG_HOME/$f.pre-clipboard.bak')\" = 2 ]"
done
check "the Lua file still closes its block" "tail -n 1 '$XDG_CONFIG_HOME/hypr/config/autostart.lua' | grep -qx 'end)'"
check "the TOML list keeps its other entries" "grep -qx '  \"serpantinumd start\",' '$XDG_CONFIG_HOME/umbriel/config/autostart.toml' && tail -n 1 '$XDG_CONFIG_HOME/umbriel/config/autostart.toml' | grep -qx ']'"
check "a cliphist line the user wrote is kept" "grep -q 'max-items 9000' '$XDG_CONFIG_HOME/sway/configDir/autostart'"
check "the same line in a file Serpantinum did not ship is kept" "grep -q cliphist '$XDG_CONFIG_HOME/sway/configDir/mine'"
sleep 0.3
check "the shipped text watcher is stopped" "! alive $text_watcher"
check "the shipped image watcher is stopped" "! alive $image_watcher"
check "a watcher the user set up keeps running" "alive $own_watcher"
check "other wl-paste watchers keep running" "alive $other_paste"
check "nothing is printed" "[ ! -s '$OUT' ]"
check "a completion marker is written" "[ -f '$MARKER' ]"
again="$(spawn_watcher wl-paste --type text --watch cliphist store)"
run_migration
sleep 0.3
check "a second run does nothing" "alive $again && [ ! -s '$OUT' ]"
kill -KILL "$own_watcher" "$other_paste" "$again" 2>/dev/null

echo "== configs managed through links"
reset_home links
write_shipped_autostart "$SANDBOX/dotfiles"
mkdir -p "$XDG_CONFIG_HOME/mango/config"
ln -s "$SANDBOX/dotfiles/mango/config/autostart.conf" "$XDG_CONFIG_HOME/mango/config/autostart.conf"
ln -s "$SANDBOX/dotfiles/sway" "$XDG_CONFIG_HOME/sway"
watcher="$(spawn_watcher wl-paste --type text --watch cliphist store)"
run_migration
check "a symlinked autostart file is not edited" "grep -q cliphist '$SANDBOX/dotfiles/mango/config/autostart.conf' && [ ! -e '$SANDBOX/dotfiles/mango/config/autostart.conf.pre-clipboard.bak' ]"
check "a file inside a symlinked folder is not edited" "grep -q cliphist '$SANDBOX/dotfiles/sway/configDir/autostart' && [ ! -e '$SANDBOX/dotfiles/sway/configDir/autostart.pre-clipboard.bak' ]"
check "watchers are left alone when no line was removed" "alive $watcher"
check "the marker is still written" "[ -f '$MARKER' ]"
kill -KILL "$watcher" 2>/dev/null

echo "== a read-only config"
reset_home readonly
write_shipped_autostart "$XDG_CONFIG_HOME"
chmod a-w "$XDG_CONFIG_HOME/niri/config/autostart.kdl"
run_migration
check "a read-only file is not edited" "grep -q cliphist '$XDG_CONFIG_HOME/niri/config/autostart.kdl'"
check "writable ones still are" "! grep -q cliphist '$XDG_CONFIG_HOME/sway/configDir/autostart'"
chmod u+w "$XDG_CONFIG_HOME/niri/config/autostart.kdl"

echo "== a fresh install"
reset_home fresh
run_migration
check "it only writes the marker" "[ -f '$MARKER' ] && [ ! -s '$OUT' ]"

echo "$([ "$failures" -eq 0 ] && echo 'all passed' || echo "$failures FAILED")"
[ "$failures" -eq 0 ]
