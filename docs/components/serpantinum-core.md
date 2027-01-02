---
sidebar_position: 2
title: serpantinum-core
sidebar_label: serpantinum-core
slug: /core
---

# serpantinum-core

Serpantinum ships a small background service written in Rust, [serpantinum-core](https://github.com/ilyamiro/serpantinum-core). It serves system usage, compositor state, brightness, idle inhibition, screen time, launcher ranking and clipboard history to the shell. These used to be scripts and Python helpers that the shell ran on a timer or on every event. Now one long-running process answers them, so the shell no longer starts a process for each poll and no longer needs `brightnessctl` or `python-jeepney`.

It talks to the shell over the D-Bus session bus, works on any compositor and links only glibc. The same binary is its command line client, and every command prints JSON, one object or array per line.

## In the shell

- The daemon starts the first time anything asks for it, and every command except `quit` starts it when it is not running. `watch` starts it again if it goes away.
- `serpantinumd start` runs `serpantinum-core screentime track` for the digital wellbeing tab, and `serpantinumd stop` ends it.
- The daemon can outlive a login. `serpantinum-core quit` stops it.

## Feeds cost nothing when unused

The daemon samples a feed only while a client holds a lease on it. A lease ends when the client exits or leaves the bus, so closing a popup that shows CPU usage stops the sampling. When several clients watch the same feed, it samples at the shortest interval any of them asked for.

## What it serves

| Command | Used for |
| --- | --- |
| `sysinfo`, `watch sysinfo [--interval S]` | CPU, memory, temperature, network and disk usage in the system monitor |
| `watch locks` | Caps Lock and Num Lock in the on-screen display |
| `watch compositor` | Workspaces, windows and keyboard layout on Sway, Niri, Mango and Umbriel |
| `watch brightness`, `brightness get\|set\|raise\|lower\|backend` | Brightness sliders, keys and the on-screen display |
| `bluetooth agent` | BlueZ pairing agent that confirms pairing requests and passkeys via desktop notifications |
| `watch idle MARKER` | Idle inhibition and the sleep lock |
| `screentime track`, `screentime stats [DATE]` | Counting and reading screen time |
| `launcher rank`, `launcher log NAME`, `launcher files QUERY` | App ranking, launch counts and file search in the launcher |
| `monitors` | Monitor lists in the wallpaper picker, the bar's workspace settings and `serpantinum info monitors` |
| `system can-hibernate`, `system fingerprint` | Whether the system panel offers hibernate, and whether fingerprint unlock is set up |
| `watch clipboard`, `clipboard list\|text\|copy\|pin\|delete\|wipe\|export\|decode\|export-db` | The clipboard history |

`serpantinum-core --help` lists every command.

### System usage

`sysinfo` reads `/proc` and `/sys` and prints CPU, memory, temperature, network and disk values as one JSON object.

### Keyboard locks

Caps Lock and Num Lock follow the keyboards' LED events when `/dev/input` can be read, for example as a member of the `input` group, and nothing runs between changes. Otherwise the LEDs in `/sys/class/leds` are polled every 250 ms while someone watches, because the kernel sends no change events there. On Hyprland every change is checked against Hyprland's main keyboard, which ignores LED flicker from other keyboards.

### Compositor state

The compositor feed speaks each compositor's own socket: Sway's i3-ipc, Niri's JSON socket, Mango's IPC socket and Umbriel's JSON socket at `$UMBRIEL_SOCKET`, so following them costs no processes. Every watcher passes the variables that locate its compositor, because the daemon may outlive a login.

Hyprland is read natively by the shell. Of Hyprland, the daemon follows only the focused window, which screen time needs.

### Monitors

`monitors` prints the outputs in use with their size and refresh rate, asked over the same sockets and Hyprland's. On other Wayland compositors it reads `wl_output`, and without a compositor it lists the connectors the kernel reports connected.

### Brightness

Brightness drives the first backlight in `/sys/class/backlight`. When its file is not writable, it goes through logind, as `brightnessctl` does. Without a backlight it drives the first DDC/CI display through `ddcutil`, which then needs to be installed. `brightness backend` prints `backlight`, `ddc` or `none`, and `brightness get` prints `-1` when there is nothing to read.

### Bluetooth pairing agent

While `bluetooth agent` runs (started automatically by the shell unless `network.bluetooth.pairingAgent` is set to `false`), the daemon registers an `org.bluez.Agent1` pairing agent with the `DisplayYesNo` capability as BlueZ's default agent on the system bus.

- Confirmation, pairing authorization and untrusted service authorization requests appear as critical desktop notifications with Accept and Reject buttons. Requests are never accepted automatically, and dismissing, timing out or locking the screen rejects them.
- Displayed passkeys and PIN codes (for example when pairing a Bluetooth keyboard) appear as notifications and update as digits are typed.
- Legacy PIN/passkey input requests cannot be answered from a notification, so they are rejected with a notice suggesting `bluetoothctl`.
- The agent watches `org.bluez` on the system bus and re-registers automatically whenever BlueZ starts or restarts. On GNOME and KDE desktops it skips registration so it does not take over from the desktop's own agent.
- Re-pairing a device that forgot this computer is blocked by BlueZ's default `JustWorksRepairing = never` setting. To have BlueZ route those requests through the pairing agent instead, set `JustWorksRepairing = confirm` in `/etc/bluetooth/main.conf` and restart `bluetoothd`.

### Idle

While `watch idle` runs, the daemon serves `org.freedesktop.ScreenSaver`, so video players and other apps can keep the screen awake. With the sleep lock on, it also holds a logind sleep delay inhibitor for up to 4 seconds, so the system waits for the lock screen to appear before it suspends. The lock screen signals this by creating the marker file passed to the command.

### Screen time

Screen time counts the focused app once a second into the shell's database, per day, hour, quarter hour and minute. It follows the compositor feed for the focus, and notifies you when a daily limit from the shell's settings is reached. The statistics in the digital wellbeing tab come from `screentime stats`. A database from the earlier Python daemon, in `~/.local/share/focustime`, is moved to the shell's state directory on first use.

### Launcher

`launcher rank` scores apps from screen time and launches, both decaying by half a week at a time. `launcher log` counts a launch, and `launcher files` searches files, or completes the path when the query is one.

### Plugins

The plugin package manager. It needs no daemon, and every command prints one JSON object. `serpantinum plugin` calls it with the shell's directories, so you rarely run it by hand.

| Command | Does |
| --- | --- |
| `plugins list` | The installed plugins with their manifests and problems. It never uses the network. |
| `plugins validate DIR` | Checks a plugin folder. Exits with 1 when it is not valid. |
| `plugins inspect TARGET` | Fetches the plugin into the staging folder and prints its manifest, validation and whether the marketplace approved it. |
| `plugins install TARGET [--commit SHA] [--force]` | Installs a valid plugin. `--commit` fetches exactly that commit. `--force` replaces an installed plugin of the same id that came from elsewhere. |
| `plugins update [ID...] [--check] [--approved] [--commit SHA]` | Updates plugins. Without ids, only to commits the marketplace approved. `--approved` refuses any other update. `--commit` moves one unchecked plugin to that commit. `--check` only reports. |
| `plugins remove ID [--purge]` | Removes a plugin and its cache, and its data with `--purge`. |
| `plugins link DIR [--force]`, `plugins unlink ID` | Uses a folder in place through a symlink. |
| `plugins registry [--refresh]` | The marketplace list, with revoked plugins and what is installed. |

`TARGET` is a marketplace plugin id, `owner/repo[@REF]` or a GitHub URL. Plugins are fetched with `git`, which must be installed. With `--allow-any-host`, other HTTPS and file URLs work too. Git never prompts, runs no hooks and takes no submodules, and gives up after 120 seconds.

The marketplace is one [registry](/plugins/registry). `--registry SOURCE`, an HTTPS URL or an absolute path, or `SERPANTINUM_PLUGIN_REGISTRY` replaces it. `--plugins-dir`, `--lock`, `--staging-dir`, `--data-dir`, `--cache-dir`, `--registry-cache`, `--serpantinum-version` and `--extra-lock` set where things live. Their defaults are under the XDG directories. See [Plugins](/plugins) for how it all fits together.

### Clipboard

The daemon keeps the clipboard history itself while `watch clipboard` runs, which the shell does from its start. It follows the compositor's clipboard over `ext-data-control-v1`, or `wlr-data-control-unstable-v1` where only that is offered, as Hyprland, Sway, Niri, Mango and Umbriel do. No `wl-paste` watcher or cliphist is needed.

- Every copy is kept with the types that make it paste the same way again: its text, its files (`text/uri-list` and the copy or cut marker of Nautilus, Thunar, Nemo and Dolphin), its HTML and one image. Copying an entry back serves all of them, so files copied in a file manager paste as files again.
- Copies a password manager marks as secret (`x-kde-passwordManagerHint`) are never read, and neither is the primary selection.
- The history is `$XDG_STATE_HOME/serpantinum/clipboard/history.sqlite`, readable by you only. Deleted entries are overwritten in the file. It keeps the newest 750 entries and at most 512 MiB besides pinned ones, and a single copy over 64 MiB is skipped.
- A copy that reappears moves to the top instead of repeating, and copying an entry back keeps its pin.
- Entries copied from the history stay pasteable while the shell restarts, since the daemon serves them. When the daemon itself stops, as on `serpantinumd stop` or an update, it hands the entry to a small `serpantinum-core clipboard hold` process that serves it until you copy something else.
- The first `clipboard list` imports cliphist's history once, newest 750 entries with their pins, reading its database directly, so cliphist does not need to stay installed.

Images are written into the directory passed with `--cache-dir`, by default `$XDG_CACHE_HOME/serpantinum/clipboard`, for the shell to show.

#### Without the shell, and with cliphist tools

serpantinum-core is a clipboard manager on its own. Start `serpantinum-core watch clipboard` with your compositor and it records the history without the shell. `clipboard export`, `decode` and `export-db` read the history file directly, so they need neither the shell nor the daemon:

- `serpantinum-core clipboard export` prints the history as `cliphist list` does, an id, a tab and a preview per line, so pickers made for cliphist work with it.
- `serpantinum-core clipboard decode` prints an entry's data as `cliphist decode` does, taking the id from its argument or from a line on standard input.
- `serpantinum-core clipboard copy` also takes such a line, and puts the entry back with all of its types, for example files as files.
- `serpantinum-core clipboard export-db PATH` writes the history as a new cliphist database, which cliphist can read and go on adding to. It never overwrites an existing file.

```sh
serpantinum-core clipboard copy "$(serpantinum-core clipboard export | fuzzel --dmenu)"
serpantinum-core clipboard export | fuzzel --dmenu | serpantinum-core clipboard decode | wl-copy
serpantinum-core clipboard export-db ~/cliphist-db
```

## D-Bus

The daemon owns `org.serpantinum.Core` on the session bus, with one object per feed:

| Object | Interface |
| --- | --- |
| `/` | `org.serpantinum.Core` |
| `/sysinfo` | `org.serpantinum.Core.SysInfo` |
| `/locks` | `org.serpantinum.Core.Locks` |
| `/compositor` | `org.serpantinum.Core.Compositor` |
| `/brightness` | `org.serpantinum.Core.Brightness` |
| `/bluetooth` | `org.serpantinum.Core.Bluetooth` |
| `/idle` | `org.serpantinum.Core.Idle` |
| `/screentime` | `org.serpantinum.Core.ScreenTime` |
| `/clipboard` | `org.serpantinum.Core.Clipboard` |

Properties signal `PropertiesChanged`. You can query it by hand:

```sh
busctl --user call org.serpantinum.Core /sysinfo org.serpantinum.Core.SysInfo Subscribe u 1000
busctl --user get-property org.serpantinum.Core /sysinfo org.serpantinum.Core.SysInfo Cpu
```

The full list of members is in the [serpantinum-core README](https://github.com/ilyamiro/serpantinum-core#d-bus).

## Installation

### Installing and updating

The install script and self-updater download the pinned release for `x86_64`, check it against the published checksums, and store it inside the versioned install tree (symlinked from `/usr/local/bin` and `~/.local/bin`). On other architectures it prints a warning and leaves the shell without the core services, so build it from source there. Updating Serpantinum updates the bundled binary together with the shell.

The Arch packages bundle a release, and the Nix flake builds it from source.

### Checking the installation

```sh
serpantinum-core --version
serpantinum-core sysinfo
```

The second command should print one JSON object with your CPU, memory, temperature, network and disk usage. It starts the daemon if it is not running.

### Optional tools

- `ddcutil` for brightness on external monitors without a backlight

### Building from source

```sh
nix-shell
cargo build --release
packaging/stage.sh /tmp/stage
```

Any Rust toolchain with edition 2024 works. `stage.sh` lays out `usr/bin`, the D-Bus service file and the licence. On NixOS, adding the package to `services.dbus.packages` lets D-Bus start the daemon on first use.

### If something looks stuck

Stop the daemon and run any command again to start a fresh one:

```sh
serpantinum-core quit
serpantinum-core sysinfo
```
