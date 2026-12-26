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

## Looks

- Use [theme colours](./SDK.md#theme-colours). No fixed colours.
- Use the [SDK controls](./SDK.md#controls).
- Give sizes through `s()`: `root.s()` in a bar face, `plugin.s()` elsewhere.
- Solid colours, not gradients. Few borders.
- Sentence case: `Show title`, not `Show Title`.
- Check a vertical bar, a light theme and a narrow widget.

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

## What the review looks for

The maintainer reads the code. A [bot](./Publishing.md#what-the-bot-does) first points at places to read:

- Programs run, internet use and shell commands, above all without the matching permission.
- Files read or written.
- Imports other than `qs.sdk`, such as `Quickshell` or the shell's own folders.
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
