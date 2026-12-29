---
sidebar_position: 1
title: Serpantinum client
sidebar_label: Serpantinum client
slug: /cli/client
---

# Serpantinum client

`serpantinum` is the command-line client for the desktop shell.

## Overview

| Command | Purpose |
| --- | --- |
| `msg` | Open, close or toggle panels and switch workspaces. |
| `settings` | Open the settings window, optionally on a given tab. |
| `launch` | Run standalone components such as the setup wizard or the layout editors. |
| `config` | Read and write raw settings. |
| `info` | Print the current state of a setting. |
| `set` | Change a setting. |
| `trigger` | Run a one-off action. |
| `timer`, `stopwatch`, `pomodoro` | Control the timers from the quick actions panel. |
| `ipc` | Send raw IPC calls to the running shell. |
| [`plugin`](#plugin) | Install, manage and develop plugins. |
| `kill`, `restart` | Stop or restart the daemon. |
| [Script shortcuts](#script-shortcuts) | Wrappers around the bundled scripts, such as `lock`, `volume` or `reboot`. |

## Options

- `-v, --verbose`: Enable verbose logging output.
- `-V, --version`: Print installed version and exit.
- `-h, --help`: Show usage help and exit.

Every command also takes `-h` or `--help`, anywhere after the command name. It prints the command's arguments in the shell's language and runs nothing, so `serpantinum reboot --help` is safe. Add a topic to narrow it down: `serpantinum set wallpaper --help` lists only the wallpaper arguments. A command given wrong arguments prints its usage and points to its help.

## Commands

### `msg`

Dispatches layout, workspace, and overlay actions to the shell:

- `serpantinum msg workspace <number>`: Switch to workspace `<number>`.
- `serpantinum msg workspace <number> move`: Move active window to workspace `<number>`.
- `serpantinum msg <number>`: Shorthand to switch to workspace `<number>`.
- `serpantinum msg <number> move`: Shorthand to move active window to workspace `<number>`.
- `serpantinum msg open <target> [subtarget]`: Open a panel or activate a subtab.
- `serpantinum msg toggle <target> [subtarget]`: Toggle panel visibility.
- `serpantinum msg close`: Close any open overlay.
- `serpantinum msg notifications clear`: Clear all notifications.
- `serpantinum msg network airplane`: Toggle airplane mode (WiFi and Bluetooth).
- `serpantinum msg bar autohide`: Toggle bar autohide live.

#### Targets

- `launcher`: Application search and launcher overlay.
- `clipboard` (alias: `clip`): Clipboard history manager.
- `network`: Network manager popup.
  - `network wifi`: Open directly on WiFi tab.
  - `network ethernet`: Open directly on Ethernet tab.
- `volume`: Audio mixer and device picker.
- `settings`: Settings panel or window (same as [`serpantinum settings`](#settings)).
  - `settings keybinds`: Open shortcut cheat sheet tab.
  - `settings appearance`: Open appearance and styling tab.
  - `guide` is a deprecated alias for `settings` and prints a warning.
- `calendar`: Calendar, clock, and schedule panel.
- `music`: Media player controls and track artwork.
- `wallpaper`: Wallpaper picker and live preview.
- `notifications`: Notification history center.
- `system`: System resource monitor and power controls.

### `settings`

Opens the settings as a panel inside the shell, like other popups. Enable **Make settings a separate window** in **General** (`general.settingsSeparateWindow`) to open them as a regular window that can be moved between monitors and resized.

- `serpantinum settings`: Open the settings.
- `serpantinum settings <tab> [subtab]`: Open directly on a tab, for example `serpantinum settings theme`.
- `serpantinum settings toggle [tab]`: Close the settings if they are open, otherwise open them.
- `serpantinum settings close`: Close the settings.

### `launch`

Runs standalone interface components in runner mode:

- `serpantinum launch start [args...]`: Launch first-time setup and onboarding wizard.

### `ipc`

Sends raw IPC calls directly to the running shell:

- `serpantinum ipc show`: List the IPC targets and their methods.
- `serpantinum ipc call <target> <method> [args...]`: Forward call to target object.
  - `ipc call main handleCommand <cmd> <target> <arg>`: Dispatch generic UI command.
  - `ipc call main forceReload`: Force reload shell components.
  - `ipc call main clearNotifications`: Purge all notification popups and history.
  - `ipc call lock activate`: Trigger lock screen immediately.
  - `ipc call screenshotOverlay toggle [args...]`: Toggle interactive screenshot overlay.
  - `ipc call floating toggle`: Open the quick actions panel on the last used tab, or close it if it is open on any screen. Bind it to a key in your compositor, e.g. Hyprland: `hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd("serpantinum ipc call floating toggle"))`.
  - `ipc call floating open` / `close`: Open the panel on the screen under the cursor, or close it on every screen. Opened this way, it stays until closed, Escape is pressed, or the pointer enters and leaves it.

### `kill`

Stops the daemon and terminates all background shell workers (`serpantinum-core screentime track`, `quickshell`, `serpantinumd`).

### `restart`

Stops the daemon and starts it again.

### `plugin`

Installs, manages and develops [plugins](/plugins). It calls [`serpantinum-core plugins`](/core#plugins), and installing needs `git`.

Manage:

- `serpantinum plugin list`: List installed plugins with version, source, whether they are on, and whether they are checked.
- `serpantinum plugin info <id>`: Show one plugin: source, commit, what it adds, permissions and manifest errors.
- `serpantinum plugin search [query]`: Search the marketplace.
- `serpantinum plugin install <id|owner/repo[@ref]|url> [--yes]`: Install a plugin. A marketplace plugin asks once, and `--yes` skips the question. Any other source is unchecked and needs a terminal and two typed `yes` answers, which `--yes` does not skip.
- `serpantinum plugin update [<id>...] [--check] [--yes]`: Without ids, update the plugins that have a checked update. Name an unchecked plugin to update it, after two confirmations. An update that asks for new permissions asks `[y/N]` first, and `--yes` accepts. `--check` only lists updates.
- `serpantinum plugin remove <id> [--purge]`: Remove a plugin. `--purge` also deletes its data.
- `serpantinum plugin enable <id>`, `serpantinum plugin disable <id>`: Turn a plugin on or off.
- `serpantinum plugin permissions <id> [grant|revoke <permission>]`: Show or change [permissions](/plugins/permissions).

Control:

- `serpantinum plugin ipc <id> [<method> [args...]]`: List a plugin's methods or call one. See [IPC](/plugins/ipc).
- `serpantinum plugin window <id> <window> <open|close|toggle>`: Control a plugin window.
- `serpantinum plugin popup <id> <popup> <open|close|toggle>`: Control a plugin popup.

Develop:

- `serpantinum plugin new <id> [dir]`: Create a plugin from the template.
- `serpantinum plugin link <dir>`, `serpantinum plugin unlink <id>`: Load a local folder with live reload, or stop loading it.
- `serpantinum plugin validate <dir>`: Check a plugin folder.
- `serpantinum plugin logs <id> [-f]`: Show a plugin's log, and follow it with `-f`.

`link` and `validate` warn when there is no usable [preview image](/plugins/publishing#preview-image). Publishing, installing and updating require one.

Every command is explained in [Commands](/plugins/commands).

```sh
serpantinum plugin install someone.pomodoro
serpantinum plugin permissions someone.pomodoro revoke clipboard
serpantinum plugin window someone.pomodoro panel toggle
```

### `update`

Manages self-updates for script-installed copies of Serpantinum:

- `serpantinum update [--yes] [--no-restart]`: Check for a new release, download changed files, run any administrator system steps if required, and prompt to restart the shell.
- `serpantinum update check [--json]`: Check for available updates without downloading. Exits `0` when up to date, `10` when an update is available, `2` for Nix or package-managed installs, and `1` on error.
- `serpantinum update status [--json]`: Show current updater state, installed version, pending target, tier, and log path.
- `serpantinum update rollback [--yes] [--no-restart]`: Switch back to the previous installed version and prompt to restart.

## Settings and state

### `config`

Reads and writes `settings.json`. Keys use dots to reach nested values and changes apply live:

- `serpantinum config get <key> [fallback]`: Print a setting.
- `serpantinum config set <key> <value>`: Set a setting. Values are parsed as JSON and fall back to plain strings.
- `serpantinum config dump`: Print the whole settings file.
- `serpantinum config path`: Print the settings file path.
- `serpantinum config edit`: Open the settings file in `$VISUAL` or `$EDITOR`.

### `info`

Prints the current state of a group as JSON. Add a key to print just that value, for example `serpantinum info dock autohide`. Lists print one item per line:

- `serpantinum info notifications [dnd]`: Do not disturb.
- `serpantinum info idle [key]`: Idle system state: whether idle is active, caffeine and its seconds remaining (`0` when it has no time limit), app and media inhibitors, and each action's timeout and status.
- `serpantinum info dock [enabled|autohide]`: Dock visibility and autohide.
- `serpantinum info sfx [mute]`: Interface sound effects muted.
- `serpantinum info theme [preset|matugen|apps|presets]`: Active preset, wallpaper-derived colors, apps that follow the palette and bundled presets.
- `serpantinum info lang [current|available]`: Active language code and available codes.
- `serpantinum info wallpaper [screen]`: Current wallpaper path.
- `serpantinum info monitors [--json]`: Active outputs, with width, height and refresh rate as JSON.
- `serpantinum info updates [--json]`: Installed version compared with the latest release.

### `set`

Changes a setting. Switches take `on`, `off` or `toggle` and default to `toggle`:

- `serpantinum set notifications dnd [on|off|toggle]`
- `serpantinum set idle caffeine [on|off|toggle]`
- `serpantinum set dock enabled [on|off|toggle]`
- `serpantinum set dock autohide [on|off|toggle]`
- `serpantinum set sfx mute [on|off|toggle]`
- `serpantinum set theme matugen [on|off|toggle]`
- `serpantinum set theme preset <name>`: Apply a bundled preset and turn Matugen off.
- `serpantinum set theme app <id> [on|off|toggle]`: Recolor an app with the shell palette. See [App theming](../configure/AppTheming.md).
- `serpantinum set lang <code>`
- `serpantinum set wallpaper <path|random|next|prev|play|pause|clear> [screen]`: `screen` is a monitor name and defaults to `all`. A path may also take a transition after the screen: `fade` (default), `wipe`, `circle`, `swipe`, `paint`, `wave`, `blinds`, `clock`, `hex` or `ink`.

### `trigger`

Runs a one-off action:

- `serpantinum trigger idle <dim|dpms|lock|suspend>`: Run an idle action now.
- `serpantinum trigger notifications clear`: Clear all notifications.
- `serpantinum trigger firstlaunch <trigger|reset>`: Run or reset the first launch setup.
- `serpantinum trigger theme reload`: Reload colors.
- `serpantinum trigger theme generate <image> [dark|light] [scheme]`: Generate colors from an image. `scheme` is a Matugen scheme such as `scheme-tonal-spot`.

## Timers

These commands drive the same timer, stopwatch and pomodoro as the quick actions panel and the timer widget. Changes show up in the shell right away and survive restarts.

Durations accept `25` (minutes), `25m`, `1h30m`, `90s`, `05:00` or `1:30:00`, up to 99 hours 59 minutes 59 seconds.

`status` prints the state as JSON. Add a key to print just that value, for example `serpantinum timer status remaining`.

### `timer`

- `serpantinum timer start [duration]`: Start or resume the countdown. With a duration, start a new countdown of that length.
- `serpantinum timer pause`: Pause the countdown.
- `serpantinum timer toggle`: Pause if running, otherwise start.
- `serpantinum timer reset`: Stop and return to the preset length.
- `serpantinum timer set <duration>`: Stop and set a new preset length without starting.
- `serpantinum timer status [running|remaining|remainingMs|preset|presetMs]`

### `stopwatch`

- `serpantinum stopwatch start`: Start or resume.
- `serpantinum stopwatch pause`: Pause.
- `serpantinum stopwatch toggle`: Pause if running, otherwise start.
- `serpantinum stopwatch lap`: Record a lap. Fails if the stopwatch is not running.
- `serpantinum stopwatch reset`: Stop, clear the time and laps.
- `serpantinum stopwatch status [running|elapsed|elapsedMs|laps]`

### `pomodoro`

- `serpantinum pomodoro start`: Start or resume the current phase.
- `serpantinum pomodoro pause`: Pause.
- `serpantinum pomodoro toggle`: Pause if running, otherwise start.
- `serpantinum pomodoro skip`: End the current phase and move to the next one.
- `serpantinum pomodoro set <setting> <value>`: Change a phase length in minutes or the number of sessions before a long break:
  - `work`: 5 to 60
  - `short`: 1 to 15
  - `long`: 5 to 45
  - `sessions`: 1 to 10
- `serpantinum pomodoro status [running|phase|remaining|remainingMs|session|work|short|long|sessions]`: `phase` is `focus`, `short_break` or `long_break`, and `session` counts finished focus sessions.

## Script shortcuts

### `screenshot`

Captures screen images, records video, or decodes QR codes:

- `serpantinum screenshot`: Open interactive selection and recording overlay.
- `serpantinum screenshot --full`: Capture focused monitor immediately.
- `serpantinum screenshot --edit`: Open the overlay with the drawing tools ready. Add `--full` to start with the whole monitor selected.
- `serpantinum screenshot --record`: Toggle screen video recording (start or stop).
- `serpantinum screenshot --scan-qr`: Scan selected region for QR codes.
- `serpantinum screenshot --ocr`: Copy the text in the selected region.
- `serpantinum screenshot --color-picker`: Open the screen color picker directly.
- `serpantinum screenshot --geometry <X,Y WxH>`: Set capture crop region.
- `serpantinum screenshot --monitor <name>`: Set target monitor output.
- `serpantinum screenshot --backend <gpu-screen-recorder|wf-recorder>`: Set recording backend.
- `serpantinum screenshot --fps <number>`: Set recording frame rate (default `60`).
- `serpantinum screenshot --quality <medium|high|very_high|ultra>`: Set recording quality (default `very_high`).
- `serpantinum screenshot --desk-vol <0.0-1.0>`: Set desktop audio volume multiplier.
- `serpantinum screenshot --desk-mute <true|false>`: Mute desktop audio in recording.
- `serpantinum screenshot --mic-vol <0.0-1.0>`: Set microphone audio volume multiplier.
- `serpantinum screenshot --mic-mute <true|false>`: Mute microphone audio in recording.
- `serpantinum screenshot --mic-dev <name>`: Set microphone input device name.

The screenshot overlay also uses these:

- `serpantinum screenshot --copy-color <value>`: Copy a color and show it in a notification.
- `serpantinum screenshot --color-hex <value>`, `--color-rgb <value>`, `--color-hsl <value>`: Other formats of that color to show in the notification.
- `serpantinum screenshot --quiet`: Copy the color without a notification.
- `serpantinum screenshot --source <image> --crop <X,Y WxH> --logical-size <WxH>`: Crop an image that was already captured instead of capturing again. The crop region refers to a screen of the logical size.

### `colorpicker`

Opens the screen color picker directly on the focused monitor:

- `serpantinum colorpicker`: Pick a pixel color and copy it to the clipboard.
- `serpantinum colorpicker --monitor <name>`: Open the color picker on a specific monitor output.

### `volume`

Controls audio sink and source levels via WirePlumber:

- `serpantinum volume raise`: Increase output volume by 5%.
- `serpantinum volume lower`: Decrease output volume by 5%.
- `serpantinum volume mute-toggle`: Toggle output mute.
- `serpantinum volume mic-toggle`: Toggle microphone mute.
- `serpantinum volume mic-raise`: Increase microphone volume by 5%.
- `serpantinum volume mic-lower`: Decrease microphone volume by 5%.

### `brightness`

Controls display backlight and external monitor brightness:

- `serpantinum brightness get`: Print current brightness percentage (default).
- `serpantinum brightness set <0-100>`: Set brightness to percentage.
- `serpantinum brightness raise`: Increase brightness by 5%.
- `serpantinum brightness lower`: Decrease brightness by 5%.
- `serpantinum brightness backend`: Print active backend (`backlight`, `ddc`, or `none`).

### `weather`

Queries weather data and manages forecast cache:

- `serpantinum weather --current-temp`: Print current temperature.
- `serpantinum weather --current-icon`: Print current weather icon glyph.
- `serpantinum weather --current-hex`: Print current weather condition accent hex.
- `serpantinum weather --temp`: Print today forecasted maximum temperature.
- `serpantinum weather --icon`: Print today forecast icon glyph.
- `serpantinum weather --hex`: Print today forecast accent hex.
- `serpantinum weather --json`: Print complete structured forecast JSON.
- `serpantinum weather --getdata`: Force fresh fetch from Open-Meteo API.
- `serpantinum weather --nav next`: Advance 5-day forecast view to next day.
- `serpantinum weather --nav prev`: Move 5-day forecast view to previous day.
- `serpantinum weather --view-listener`: Stream active forecast view index.
- `serpantinum weather --unit <metric|imperial|standard>`: Set temperature unit profile.
- `serpantinum weather --location '<json>'`: Pass custom coordinates JSON.
- `serpantinum weather --verbose` (`-v`): Print verbose debug output.

### `location`

Retrieves and updates geographic coordinates:

- `serpantinum location`: Print cached or retrieved location JSON.
- `serpantinum location --refresh` (`-r`): Force fresh lookup from IP geolocation providers.
- `serpantinum location --verbose` (`-v`): Print debug diagnostics to stderr.

### `location_manual`

Sets geographic coordinates manually:

- `serpantinum location_manual <latitude> <longitude>`: Set coordinates, reverse-geocode city and country, resolve timezone, and save to settings.

### `gamma`

Controls color temperature and the day/night schedule through [serpantinum-gamma](https://github.com/ilyamiro/serpantinum-gamma), which it starts when needed. Serpantinum stops it on exit, and the compositor then restores normal colors.

- `serpantinum gamma set <temperature> [output] [mode] [latitude] [longitude]`: Set temperature (1000-10000K) manually (`mode=manual`), or use it as the night temperature of the solar schedule (`mode=auto`). Without coordinates, or with `0 0`, the schedule fades to night at 19:00 and to day at 06:30. Without an output, every output is changed.
- `serpantinum gamma apply <latitude> <longitude> <[output=]action>...`: Change several outputs at once. Each action is a temperature, `reset` or `auto:<night temperature>`.
- `serpantinum gamma reset [output]`: Reset color temperature to 6500K daylight neutral and turn the schedule off.
- `serpantinum gamma status [output]`: Print status (`running` or `stopped`).
- `serpantinum gamma start`: Start serpantinum-gamma if it is not running.
- `serpantinum gamma stop`: Stop serpantinum-gamma.
- `serpantinum gamma --verbose` (`-v`): Print verbose output with current Kelvin, brightness and schedule state.

### `lock`

Activates lock screen:

- `serpantinum lock`: Trigger lock screen interface immediately.
- `serpantinum lock --static`: Lock right away, without the intro animation.
- `serpantinum lock --reauth`: Restart password and fingerprint checks on the lock screen.

### `redactor`

Opens the desktop widget layout editor in the running shell:

- `serpantinum redactor`: Open the editor.
- `serpantinum redactor <monitor> [widget]`: Open the editor on a monitor, optionally with a widget selected.

### `lock-redactor`

Opens the lock screen layout editor in the running shell:

- `serpantinum lock-redactor`: Close the editor if it is open, otherwise open it.
- `serpantinum lock-redactor open [monitor]`: Open the editor, optionally on a given monitor.
- `serpantinum lock-redactor close`: Close the editor.

### `reload`

Reloads shell:

- `serpantinum reload`: Force reload QuickShell desktop elements without restarting the daemon.

### `exit`

Terminates desktop session:

- `serpantinum exit`: Cleanly terminate graphical session and exit active compositor.

### `suspend`, `hibernate`, `reboot`, `poweroff`

- `serpantinum suspend`: Lock the screen and suspend the system.
- `serpantinum hibernate`: Hibernate the system.
- `serpantinum reboot`: Reboot the system.
- `serpantinum poweroff`: Power off the system.

## Keybinding examples

Panels and workspaces go through `msg`, timers through `timer`, `stopwatch` and `pomodoro`, and everything else through `set`, `trigger` or the script shortcuts:

```
serpantinum msg toggle launcher
serpantinum msg toggle clipboard
serpantinum msg toggle calendar
serpantinum set notifications dnd toggle
serpantinum set wallpaper random
serpantinum set idle caffeine toggle
serpantinum trigger notifications clear
serpantinum timer start 25m
serpantinum pomodoro toggle
serpantinum volume raise
serpantinum screenshot --full
```
