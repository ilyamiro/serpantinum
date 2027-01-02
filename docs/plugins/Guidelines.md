---
sidebar_position: 18
title: Guidelines
sidebar_label: Guidelines
slug: /plugins/guidelines
---

# Guidelines

Your plugin runs inside the desktop shell. If it is slow or odd, the whole desktop is.

## Performance

- No fast timers. A clock that shows minutes does not need to wake every second.
- React to changes instead of asking again and again. `plugin.media`, `plugin.system` and the rest update on their own.
- Stop work nobody sees: use `shown` in popups, `active` in quick action tabs, `visible` and `previewMode` in widgets.
- Do nothing in the background unless the user expects it, such as a running timer.
- There is one bar face per screen. Do requests in [`PluginMain`](./IPC.md), once.
- Never block in `query`, in bindings or in signal handlers.
- Stop animations when they are off screen.
- Do not start a program every few seconds. It costs battery, and `nvidia-smi` keeps the graphics card of a laptop awake.

## Looks

- Use [theme colours](./SDK.md#theme-colours). No fixed colours.
- **Build from the shell's own parts instead of drawing your own.** This is very much preferred. Take every button, switch, slider, list and text field from the [SDK controls](./SDK.md#controls), and put settings in the shell's [settings rows](./SDK.md#settings-rows). They look and move like the rest of the shell, and stay that way when it changes.
- Put everything on a `PluginCard`, solid and without an outline. A see-through card gets another colour than the ones next to it.
- If the shell already has something like it, such as a usage card or a battery, match its sizes, its fill and the meaning of its colours. Put yours next to it and compare.
- Give sizes through `s()`: `root.s()` in a bar face, `plugin.s()` elsewhere.
- Solid colours, not gradients.
- If your part resembles one of the shell's, give it the same colours. A card next to the CPU and RAM cards has the full accent fill they have, not a tint of it.
- Use the surface colours in order. A popup or window is `base`, the cards and rows in it are `surface0`, and what is inside those, hovered or a bar track is `surface1`. A widget starts at `surface0`. `PluginCard` is `surface0`, so set `baseColor: plugin.theme.base` in a popup.
- Check it with Matugen on. `yellow`, `pink`, `sapphire` and `maroon` are close to the background there, so don't use them for text or icons.
- No borders, almost nothing in the shell has one. Show what is selected with a fill.
- Sentence case: `Show title`, not `Show Title`.
- Check a vertical bar, a light theme and a narrow widget.

## The inside of the shell

Do not `import qs` or `qs.singletons` to read what the shell knows or to open its windows. Use [`plugin.shell`](./Shell-state.md) and the other members of [`plugin`](./Plugin-object.md). They stay the same between versions, while the shell's own files change without notice and take your plugin down with them. The [list of replacements](./Shell-state.md#instead-of-an-import) has most of what plugins import today.

Never change the shell's windows from outside, by looking for their parts and adding to them. Use [window additions](./Window-additions.md).

## Translations

Add an `i18n` folder with `en.json`, set `"i18n": "i18n"`, and add one file per language, named like the shell's own, such as `de.json`.

```json
{
  "name": "Pomodoro",
  "greeting": "Time left: {time}"
}
```

- In the manifest write `"@name"`.
- In QML write `plugin.t("greeting", "Time left: {time}").replace("{time}", left)`.
- Text missing from a language is taken from `en.json`, then from the fallback.

## Privacy

- Send nothing off the computer that the user did not ask for. No tracking or statistics.
- Say in the description which service you contact.
- Do not put passwords or tokens in the log.
- Keep files in `plugin.dataDir` or `plugin.cacheDir`.

## Common mistakes

Most plugins that have to be changed before they are listed have one of these. Try each one yourself.

- **A program is missing.** Not everyone has `yay`, `kitty` or `python3`. Say which one is missing instead of loading forever, and list what you need under [`programs`](./Manifest.md#programs) in the manifest and in the README.
- **There is no value.** While loading, without internet, after an error or with a permission off, show `—` or a message. `0` looks like a real value, and so does the last result.
- **Text is cut off.** Try the default and the smallest size with the longest value, such as `125.4 MB/s`, and with your error messages.
- **Colours that cannot be read.** A name that is not in the [list](./SDK.md#theme-colours) gives black, without an error. Text straight on the wallpaper needs a card behind it.
- **Black with liquid glass.** A `WallpaperBlur` inside a `PluginCard` turns the card black, because the card draws glass of its own. Put it in a plain `Rectangle` with `radius: plugin.theme.borderRadius` and `color: Qt.alpha(plugin.theme.base, plugin.theme.elementOpacity)`, or leave the blur out. Look at your plugin with blur and with liquid glass turned on.
- **One language.** Every text goes through [translations](#translations): labels in the manifest, buttons and errors too. English belongs in `en.json`, and the text in the [preview image](./Publishing.md#preview-image) is English too.
- **Files that are not yours.** In the settings of a compositor or another app, change only the lines you wrote and leave alone what you do not understand. The file can be a link, so write to its target. Keep its mode and a backup, and say how to undo it.
- **Something keeps running.** Turn the plugin off and restart the shell while it is busy. Nothing should be left behind, and it should start cleanly afterwards. Then take its permission away while it is busy: a [`Process`](./Plugin-object.md) of your own goes on until you stop it.
- **Typing goes to the wrong app.** A window does not get the [keyboard](./Windows.md#keyboard) by itself. One that took it has to let go when people click somewhere else.
- **Text from outside.** Titles, file names and answers from the internet can hold HTML, which `Text` draws, images included. Set `textFormat: Text.PlainText`.
- **One permission for two things.** If you read the clipboard by running `wl-paste`, check `clipboard` as well as `exec`.
- **Commands in the README that do not work.** Copy each one into a terminal, and check that it names this repository.

## What the review looks for

The maintainer reads the code. A [bot](./Publishing.md#what-the-bot-does) first points at places to read:

- Programs run, internet use and shell commands, above all without the matching permission.
- Files read or written.
- Imports other than `qs.sdk`, such as `Quickshell` or [the shell's own folders](#the-inside-of-the-shell). `qs.reusables` is fine for [settings rows](./SDK.md#settings-rows) and other parts the SDK does not have.
- Code built while running, encoded strings, code loaded from the internet.
- Anything near private data: keys, passwords, tokens, cookies, wallets.
- Changes to the system: `sudo`, services, shell startup files, deleting.
- Compiled programs, very long lines and invisible characters.

A hit is not a refusal. Explain it in the submission notes.

A plugin is not listed if:

- You did not write it and do not have the author's permission.
- It hides what it does.
- It downloads code and runs it.
- Its manifest has errors, or its id belongs to another repository or was revoked.

Make the review easy: readable code, no minified files, only the files the plugin needs.
