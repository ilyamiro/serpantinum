---
sidebar_position: 4
title: Permissions
sidebar_label: Permissions
slug: /plugins/permissions
---

# Permissions

A plugin lists the parts of the shell it uses in the `permissions` array of its [manifest](./Manifest.md). Each permission switches on one member of the `plugin` object the plugin gets, such as `plugin.media` or `plugin.compositor`. Without the permission, that member is `null`.

:::warning[Permissions are not a sandbox]
They are there so that you know what a plugin touches and can switch parts off. A plugin is still code running with your user rights, and can bypass them by importing Quickshell or running programs. Read [Plugins](./Overview.md) before installing anything you do not trust.
:::

## The permissions

| Id | Gives the plugin |
| --- | --- |
| `media` | `plugin.media`: the current track and its player, with play, pause, next, previous and seek. |
| `audio` | `plugin.audio`: the volume, mute, and the audio devices, with changing the volume. |
| `system` | `plugin.system`: CPU, memory, temperature, disk, uptime and battery. |
| `network` | `plugin.network` for the network state, and `plugin.fetch` for internet requests. |
| `weather` | `plugin.weather`: the current weather. |
| `location` | `plugin.location`: your approximate location. |
| `compositor` | `plugin.compositor`: workspaces, windows and the keyboard layout, with switching workspaces and focusing windows. |
| `notifications` | `plugin.notifications`: the notification list, do not disturb and clearing. |
| `clipboard` | `plugin.clipboard`: the clipboard history and copying text. |
| `wallpaper` | `plugin.wallpaper`: the current wallpaper and setting a new one. |
| `theme-control` | `plugin.themeControl`: switching theme presets and the Matugen colours. |
| `power` | `plugin.power`: lock, suspend, restart, power off and log out. |
| `shell-settings` | `plugin.shellSettings`: reading and changing the global shell settings. |
| `ipc` | `plugin.ipcCall`: calling other IPC targets of the shell. |
| `exec` | `plugin.exec`: running any program with your user rights. |

What the plugin always has, without any permission: its own settings, data and cache folders, translations, logging, its own windows and popups, the theme colours, `plugin.notify`, `plugin.openUrl`, and the controls of the SDK. The members of every facade are listed in the [SDK reference](./SDK.md).

## At install

Installing from the settings shows the plugin's name, version, description and permissions, each with a switch, before anything is installed. Switch off the ones you do not want to grant. The command line asks `Install this plugin?` after printing the same list, and `--yes` skips the question.

## Revoking and granting

What a plugin gets is its manifest's permissions minus the ones you revoked. In the plugin's details in the settings, each permission has a switch, and the same works on the command line:

```sh
serpantinum plugin permissions someone.pomodoro
serpantinum plugin permissions someone.pomodoro revoke clipboard
serpantinum plugin permissions someone.pomodoro grant clipboard
```

The revoked list is stored in `settings.json`:

```json
"plugins": {
  "someone.pomodoro": { "enabled": true, "revoked": ["clipboard"] }
}
```

If a change does not show, use **Reload** in the plugin's details. A call that needs a permission that was revoked logs `permission <id> not granted` to the plugin's log and returns `false`, and the facade is `null`, so plugins should check it before use:

```qml
Text { text: plugin.system ? plugin.system.cpu + "%" : "" }
```

A new version of a plugin may ask for more permissions. The new ones are granted automatically unless you revoked them earlier, so check the permissions after an update if that matters to you.
