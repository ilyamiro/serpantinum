---
sidebar_position: 18
title: Registry
sidebar_label: Registry
slug: /plugins/registry
---

# Registry

The marketplace is one file, `registry.json`, in [ilyamiro/serpantinum-plugins](https://github.com/ilyamiro/serpantinum-plugins). Settings, the website and `serpantinum plugin search` show what is in it. It is written by the approval step, so authors never edit it.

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

An install is checked only when the repository, the commit and the manifest id all match an entry. The manifest version must match too.

## Fetching and cache

- It is downloaded over HTTPS, up to 5 MB, with a 15 second limit.
- The copy in `~/.cache/serpantinum/plugin-registries` is used for 6 hours. `plugin search` uses it too. **Refresh** in Browse fetches again.
- When the download fails, the last copy is used and marked as old.
- The revoked list is saved there as `revoked.json`, so it also works offline.
- While you have plugins from GitHub installed, the shell loads the registry at start and once a day.

`serpantinum plugin list` never uses the network.

## Testing with your own registry

`SERPANTINUM_PLUGIN_REGISTRY` replaces the source with an `https://` address or the absolute path of a file. A local file is read every time.

```sh
SERPANTINUM_PLUGIN_REGISTRY="$HOME/test/registry.json" serpantinum plugin search
SERPANTINUM_PLUGIN_REGISTRY="$HOME/test/registry.json" serpantinum plugin install yourname.hello
```

The `repo` and `commit` in it must exist on GitHub. To use it in Settings, set the variable for the shell itself. It is meant for testing: whatever is listed in that file counts as checked.
