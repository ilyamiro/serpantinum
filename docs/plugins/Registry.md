---
sidebar_position: 21
title: Registry
sidebar_label: Registry
slug: /plugins/registry
---

# Registry

The marketplace is one file, `registry.json`, in [ilyamiro/serpantinum-plugins](https://github.com/ilyamiro/serpantinum-plugins). The [marketplace page](/marketplace) and `serpantinum plugin search` show what is in it. It is written by the approval step, so authors never edit it. [How it works](./How-it-works.md) shows where it fits in.

## Format

```json
{
  "schema": 1,
  "plugins": [
    {
      "id": "someone.pomodoro",
      "repo": "someone/pomodoro",
      "commit": "0f3c0a2b5d1e4f7a8b9c0d1e2f3a4b5c6d7e8f90",
      "version": "1.2.0",
      "name": "Pomodoro",
      "description": "Focus timer",
      "authors": ["someone"],
      "icon": "󰔟",
      "tags": ["productivity"],
      "permissions": ["notifications"],
      "contributes": ["barModules", "popups"],
      "api": 1,
      "serpantinum": ">=2.8.0",
      "homepage": "https://github.com/someone/pomodoro",
      "license": "MIT",
      "preview": "https://raw.githubusercontent.com/someone/pomodoro/0f3c0a2b5d1e4f7a8b9c0d1e2f3a4b5c6d7e8f90/preview.png",
      "addedAt": "2026-12-24T00:00:00Z",
      "approvedAt": "2026-12-24T00:00:00Z"
    }
  ],
  "revoked": [
    { "id": "bad.plugin", "commit": null, "reason": "Steals passwords", "at": "2026-12-24T00:00:00Z" }
  ]
}
```

Every plugin entry needs `id`, `repo` (`owner/repo`), `commit` (40 lowercase hex digits), `version` and `name`. An entry that breaks a rule is skipped. In `revoked`, a `commit` of `null` means every version.

`name` and `description` are the English texts, with `@key` already looked up. `contributes` lists the kinds of additions. `preview` points at the image in the listed commit. `addedAt` is when the plugin was first listed, and `approvedAt` when this version was. `approvedAt` and `addedAt` are only shown on the website.

An install is checked only when the repository, the commit and the manifest id all match an entry. The manifest version must match too.

## Fetching and cache

- It is downloaded over HTTPS, up to 5 MB, with a 15 second limit.
- Installing, searching, **Check for updates** and `serpantinum plugin update` download it again each time, so a plugin you just saw on the website can be installed at once.
- Opening **Settings → Plugins** and starting the shell use the copy in `~/.cache/serpantinum/plugin-registries` while it is younger than 6 hours.
- When the download fails, the last copy is used.
- GitHub itself may serve the old file for up to 5 minutes after an approval.
- The revoked list is saved there as `revoked.json`, so it also works offline.
- While you have plugins from GitHub installed, the shell loads the registry at start, once a day and when the computer gets back online.

`serpantinum plugin list` never uses the network.

## Testing with your own registry

`SERPANTINUM_PLUGIN_REGISTRY` replaces the source with an `https://` address or the absolute path of a file. A local file is read every time.

```sh
SERPANTINUM_PLUGIN_REGISTRY="$HOME/test/registry.json" serpantinum plugin search
SERPANTINUM_PLUGIN_REGISTRY="$HOME/test/registry.json" serpantinum plugin install yourname.hello
```

The `repo` and `commit` in it must exist on GitHub. To use it for updates in Settings, set the variable for the shell itself. It is meant for testing: whatever is listed in that file counts as checked.
