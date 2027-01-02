---
sidebar_position: 1
title: Plugins
sidebar_label: Overview
slug: /plugins
---

# Plugins

Plugins add things to the shell that it does not ship with. A plugin is a folder of QML files with a `serpantinum-plugin.json` manifest, usually kept in a GitHub repository.

To install some, read [Using plugins](./Using-plugins.md). To write one, start with [Getting started](./Getting-started.md).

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
| [System panel](./System-panel.md) | Quick toggles, sliders, sections and header buttons. |
| [Volume](./Volume-popup.md), [network](./Network-popup.md) and [music](./Music-popup.md) popup | Tabs, buttons on devices and apps, bubbles around the connection, equalizer presets and lyrics. |
| [Wallpaper picker](./Wallpaper-picker.md) | An online search, filters and buttons on a wallpaper. |
| [Dock and desktop](./Dock-and-desktop.md) | Items on the dock, and entries in the menus of the dock and the desktop. |
| [Screenshot buttons](./Screenshot-buttons.md) | A button for the selected area, or for a scanned QR code. |
| [On-screen display](./On-screen-display.md) | The box that shows the volume, with something of yours. |
| [Settings](./Settings.md) | Options in Settings, under the plugin. |
| [Settings tabs](./Settings-tabs.md) | A page of its own in Settings. |
| [Settings cards](./Settings-cards.md) | A card on one of the pages Settings already has. |
| [Background code and IPC](./IPC.md) | Code that keeps running, and commands for the terminal and keybindings. |

Plugins add to the windows of the shell, they do not replace them. Nothing can be added to the notifications, the clipboard, the calendar or the power buttons. On the lock screen, people can place your [desktop widgets](./Desktop-widgets.md#on-the-lock-screen).

## Can I trust a plugin?

There are two kinds.

**Marketplace plugins** are listed in the [marketplace](/marketplace) on the website. The maintainer read each one by hand, and the shell installs exactly the commit that was read. A new version is not offered until it has been read too.

**Unchecked plugins** are any other GitHub repository. Nobody has read them. They can only be installed and updated from the terminal, and you have to type `yes` twice. Settings shows them with an **Unchecked** badge.

:::warning[There is no sandbox]
A plugin runs inside the shell with your user rights, checked or not. [Permissions](./Permissions.md) tell you what a plugin says it uses and let you switch off the shell's helper for it. They do not stop a plugin from doing something on its own.
:::

The marketplace can also **revoke** a plugin, or one version of it. A revoked plugin stops loading on every computer that has it. See [When a plugin is revoked](./Using-plugins.md#when-a-plugin-is-revoked).

## Install one

In the [marketplace](/marketplace), open a plugin and press **Install**. The shell shows what it asks for, and nothing happens until you confirm. Or in the terminal:

```sh
serpantinum plugin install someone.pomodoro
```

The shell reloads and the plugin is on. Updating, permissions, removing and what to do when a plugin breaks something are in [Using plugins](./Using-plugins.md).

On NixOS you can also list plugins in the [Home Manager module](/installation/nixos/home-manager#plugins).

## All pages

| You want to | Read |
| --- | --- |
| Install, update and remove plugins | [Using plugins](./Using-plugins.md) |
| Look up a command | [Commands](./Commands.md) |
| Write your first plugin | [Getting started](./Getting-started.md) |
| Add something to a window the shell already has | [Window additions](./Window-additions.md) |
| Look up a manifest field, a control or a permission | [Manifest](./Manifest.md), [SDK](./SDK.md), [The plugin object](./Plugin-object.md), [Permissions](./Permissions.md) |
| Get your plugin into the marketplace | [Guidelines](./Guidelines.md), [Publishing](./Publishing.md) |
| Know what happens behind the button | [How it works](./How-it-works.md), [Registry](./Registry.md) |
| Fix something | [Troubleshooting](./Troubleshooting.md) |
