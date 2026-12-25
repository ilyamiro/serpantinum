---
sidebar_position: 1
title: Plugins
sidebar_label: Overview
slug: /plugins
---

# Plugins

Plugins add things to the shell that it does not ship with. A plugin is a folder of QML files with a `serpantinum-plugin.json` manifest, usually kept in a GitHub repository.

To write one, start with [Getting started](./Getting-started.md).

## What a plugin can add

| Addition | What you get |
| --- | --- |
| [Bar modules](./Bar-modules.md) | A module on the bar. |
| [Desktop widgets](./Desktop-widgets.md) | A widget you place on the desktop. |
| [Popups](./Popups.md) | A popup next to the bar or in the middle of the screen. |
| [Windows](./Windows.md) | A panel of its own, or something over the whole screen. |
| [Launcher results and tabs](./Launcher.md) | Extra results in the launcher, or a tab of its own. |
| [Quick action tabs](./Quick-actions.md) | A tab in the quick actions panel. |
| [Menu buttons](./Menu-buttons.md) | A button in the bar's menu module. |
| [Settings](./Settings.md) | Options in Settings, under the plugin. |
| [Background code and IPC](./IPC.md) | Code that keeps running, and commands for the terminal and keybindings. |

Plugins cannot add anything to the lock screen.

## Can I trust a plugin?

There are two kinds.

**Marketplace plugins** are listed in the [marketplace](/marketplace) on the website. The maintainer read each one by hand, and the shell installs exactly the commit that was read. A new version is not offered until it has been read too.

**Unchecked plugins** are any other GitHub repository. Nobody has read them. They can only be installed and updated from the terminal, and you have to type `yes` twice. Settings shows them with an **Unchecked** badge.

:::warning[There is no sandbox]
A plugin runs inside the shell with your user rights, checked or not. [Permissions](./Permissions.md) tell you what a plugin says it uses and let you switch off the shell's helper for it. They do not stop a plugin from doing something on its own.
:::

The marketplace can also **revoke** a plugin, or one version of it. A revoked plugin stops loading the next time your shell refreshes the marketplace list, which it does at start and then once a day. Settings and the terminal show the reason.

## Install

- In the [marketplace](/marketplace), open a plugin and choose **Install**. The shell shows what the plugin asks for, and nothing happens until you confirm. **Browse plugins** in **Settings → Plugins** opens the same page. The button is a `serpantinum://plugin/<id>` link, which can only install marketplace plugins.
- In the terminal:

```sh
serpantinum plugin search timer
serpantinum plugin install someone.pomodoro     # from the marketplace, by id
serpantinum plugin install someone/pomodoro     # by GitHub repository
```

A repository that is in the marketplace installs the checked commit. Any other repository is unchecked. Installing needs `git`.

The shell reloads after an install or an update, and the plugin is active right away.

On NixOS you can also list plugins in the [Home Manager module](/installation/nixos/home-manager#plugins). They show as **Nix** and cannot be removed from the shell.

## Update, turn off, remove

| What | In Settings → Plugins | In the terminal |
| --- | --- | --- |
| Check for updates | **Check for updates** | `serpantinum plugin update --check` |
| Update one | **Update** | `serpantinum plugin update <id>` |
| Update all | **Update all** | `serpantinum plugin update` |
| Turn off or on | The switch on the plugin | `serpantinum plugin disable <id>`, `enable <id>` |
| Switch off a permission | The plugin's details | `serpantinum plugin permissions <id> revoke <permission>` |
| Remove | **Remove** | `serpantinum plugin remove <id>` |
| Remove and delete its data | **Remove with data** | `serpantinum plugin remove <id> --purge` |

Plugins do not update by themselves. When a new version asks for more [permissions](./Permissions.md), you are asked first: Settings shows the new permissions before it updates, and the terminal asks `[y/N]`. `plugin update --yes` accepts without asking. Settings and `plugin update` without an id only update to checked versions. To update an unchecked plugin, name it: `serpantinum plugin update <id>`. It asks for the two confirmations again.

## Where files live

| What | Where |
| --- | --- |
| Installed plugins | `~/.local/share/serpantinum/plugins/<id>` |
| What was installed from where | `~/.local/state/serpantinum/plugins.lock.json` |
| A plugin's data | `~/.local/share/serpantinum/plugin-data/<id>` |
| A plugin's cache | `~/.cache/serpantinum/plugins/<id>` |
| Settings, on/off and permissions | `plugins` in `~/.config/serpantinum/settings.json` |
| Plugins from Nix | `~/.config/serpantinum/plugins.nix.json` |
| Logs | `$XDG_RUNTIME_DIR/serpantinum/logs/plugins/<id>.log` |

The paths follow `XDG_DATA_HOME`, `XDG_STATE_HOME`, `XDG_CACHE_HOME` and `XDG_CONFIG_HOME` when you set them.

## Safe mode

If a plugin breaks the shell, start the shell with `SERPANTINUM_NO_PLUGINS=1` in its environment. No plugin is loaded.

To turn all plugins off until you turn them on again, use **Disable all plugins** in Settings, or:

```sh
serpantinum config set plugins.disabled true
```

Then remove or disable the plugin that caused it.
