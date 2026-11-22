---
sidebar_position: 2
title: Home Manager
sidebar_label: Home Manager
slug: /installation/nixos/home-manager
---

# NixOS: Home Manager

The Home Manager module manages the user configuration and the systemd service. It requires the [flake input](/installation/nixos) from the previous page.

:::note[Same options as settings.json]
The `settings` attribute set mirrors `settings.json` one to one: every section and key described in [Variables](/configure) is available under `programs.serpantinum.settings` with the same name and structure. Only the syntax changes, since you write Nix attributes instead of JSON. Keys that are not declared in the module are passed through to `settings.json` unchanged.
:::

```nix
{ serpantinum, ... }:

{
  imports = [
    serpantinum.homeManagerModules.default
  ];

  programs.serpantinum = {
    enable = true;
    systemd.enable = true;

    settings = {
      wallpaperDir = "/home/username/Pictures/Wallpapers";

      general = {
        language = "en";
        weatherUnit = "metric";
        weatherInterval = 30;
      };

      bar = {
        position = "top";
        style = "solid";
        width = 40;
        workspaceCount = 10;
        modules = {
          left = [ "workspaces" ];
          center = [ "time" ];
          right = [ "tray" [ "kb" "wifi" "bt" "vol" "bat" ] ];
        };
      };

      theme = {
        fontFamily = "Adwaita Mono";
        borderRadius = 12;
        matugen = true;
      };

      notifications = {
        dnd = false;
        position = "top right";
        sound = true;
      };
    };
  };
}
```

## Plugins

Plugins can be declared in Nix with `programs.serpantinum.plugins`, keyed by plugin id. Each one takes a `src` that holds the plugin's `serpantinum-plugin.json`, and optionally `enable`, `revoked` and `settings`.

```nix
programs.serpantinum.plugins."someone.pomodoro" = {
  src = pkgs.fetchFromGitHub {
    owner = "someone";
    repo = "pomodoro";
    rev = "v1.2.0";
    hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  };
  revoked = [ "notifications" ];
  settings.minutes = 25;
};
```

- The attribute name must equal the `id` in the plugin's manifest. The manifest is read when the configuration is evaluated, and a mismatch fails the build with a message that names both.
- The list of these plugins is written to `$XDG_CONFIG_HOME/serpantinum/plugins.nix.json` and always follows your Nix configuration. In the shell they show with the source `nix`, and cannot be removed.
- `enable`, `revoked` and `settings` are merged into the default `settings.json`. Like every other setting, they apply when that file is first created, and after that you change them in the settings or in the file.
- Plugins installed from the shell with `serpantinum plugin install` work next to them. Where an id is in both, the Nix one wins.

See [Plugins](/plugins) for what plugins are and how they are written.
