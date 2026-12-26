{ self, ... }:
{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.programs.serpantinum;
  system = pkgs.stdenv.hostPlatform.system;

  jsonFormat = pkgs.formats.json { };
  inherit (import ./settings-options.nix { inherit lib pkgs; }) settingsSubmodule;

  templateSettings = builtins.fromJSON (builtins.readFile "${self}/config/serpantinum/settings.json");

  userSettings = lib.filterAttrsRecursive (_: v: v != null) cfg.settings;

  pluginManifests = mapAttrs (_: plugin: builtins.fromJSON (builtins.readFile "${plugin.src}/serpantinum-plugin.json")) cfg.plugins;

  pluginSettings = optionalAttrs (cfg.plugins != { }) {
    plugins = mapAttrs (_: plugin: {
      enabled = plugin.enable;
      inherit (plugin) revoked settings;
    }) cfg.plugins;
  };

  pluginsNixLock = {
    schema = 1;
    plugins = mapAttrs (name: plugin: {
      source = "nix";
      dir = "${plugin.src}";
      version = pluginManifests.${name}.version or "0.0.0";
      installedAt = "1970-01-01T00:00:00Z";
      updatedAt = "1970-01-01T00:00:00Z";
    }) cfg.plugins;
  };

  mergedSettings = lib.recursiveUpdate (lib.recursiveUpdate templateSettings pluginSettings) userSettings;
  settingsFile = jsonFormat.generate "serpantinum-settings.json" mergedSettings;

  settingsTarget = "${config.xdg.configHome}/serpantinum/settings.json";
in
{
  options.programs.serpantinum = {
    enable = mkEnableOption "the Serpantinum Quickshell desktop shell";

    package = mkOption {
      type = types.package;
      default = self.packages.${system}.default;
      defaultText = literalExpression "serpantinum.packages.<system>.default";
      description = "The Serpantinum package to use.";
    };

    settings = mkOption {
      type = settingsSubmodule;
      default = { };
      example = literalExpression ''
        {
          bar.position = "left";
          bar.modules.right = [ "tray" [ "kb" "wifi" "bt" "vol" "bat" ] ];
          theme.fontFamily = "Adwaita Mono";
          notifications.dnd = true;
        }
      '';
      description = ''
        Serpantinum configuration, layered on top of the package's
        bundled `config/serpantinum/settings.json` and written to
        `$XDG_CONFIG_HOME/serpantinum/settings.json`.
        See settings-options.nix for the full list of typed fields;
        anything not listed there can still be set as a plain
        attribute.
      '';
    };

    plugins = mkOption {
      type = types.attrsOf (types.submodule {
        options = {
          src = mkOption {
            type = types.path;
            description = ''
              Plugin source: a directory holding `serpantinum-plugin.json`,
              for example a `pkgs.fetchFromGitHub { ... }` result or a local path.
            '';
          };

          enable = mkOption {
            type = types.bool;
            default = true;
            description = "Whether the plugin is loaded.";
          };

          revoked = mkOption {
            type = types.listOf types.str;
            default = [ ];
            example = [ "clipboard" ];
            description = "Permissions withheld from the plugin. Everything else it asks for is granted.";
          };

          settings = mkOption {
            type = jsonFormat.type;
            default = { };
            description = "The plugin's own settings, read by the plugin as `plugin.setting(key, fallback)`.";
          };
        };
      });
      default = { };
      example = literalExpression ''
        {
          "someone.pomodoro" = {
            src = pkgs.fetchFromGitHub {
              owner = "someone";
              repo = "pomodoro";
              rev = "v1.2.0";
              hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
            };
            revoked = [ "notifications" ];
            settings.minutes = 25;
          };
        }
      '';
      description = ''
        Plugins installed by Nix, by plugin id. The attribute name must
        equal the `id` in the plugin's `serpantinum-plugin.json`, which is
        checked when the configuration is evaluated, and the manifest is
        read at evaluation time.

        The plugin list is written to
        `$XDG_CONFIG_HOME/serpantinum/plugins.nix.json` and always follows
        this option. These plugins show as managed by Nix and cannot be
        removed from the shell. `enable`, `revoked` and `settings` are
        merged into the default settings, so, like every other setting,
        they apply when `settings.json` is first created.
      '';
    };

    vulkan = mkOption {
      type = types.bool;
      default = false;
      description = "Whether to render the shell with Vulkan instead of OpenGL (passes `--vulkan` to serpantinumd).";
    };

    systemd = {
      enable = mkOption {
        type = types.bool;
        default = pkgs.stdenv.isLinux;
        description = "Whether to run serpantinumd as a `systemd --user` service.";
      };

      target = mkOption {
        type = types.str;
        default = "graphical-session.target";
        description = "Target serpantinumd is tied to (start/stop/restart with it).";
      };

      environment = mkOption {
        type = types.attrsOf types.str;
        default = { };
        example = { QT_QPA_PLATFORM = "wayland"; };
        description = "Extra environment variables for the serpantinumd unit.";
      };
    };
  };

  config = mkIf cfg.enable {
    home.packages = [ cfg.package ];

    assertions = mapAttrsToList (name: manifest: {
      assertion = (manifest.id or null) == name;
      message = "programs.serpantinum.plugins.\"${name}\": the plugin's serpantinum-plugin.json has id \"${manifest.id or "(none)"}\", which must equal the attribute name.";
    }) pluginManifests;

    xdg.configFile."serpantinum/plugins.nix.json" = mkIf (cfg.plugins != { }) {
      source = jsonFormat.generate "serpantinum-plugins-nix.json" pluginsNixLock;
    };

    programs.serpantinum.settings.wallpaperDir = mkDefault "${config.home.homeDirectory}/Pictures/Wallpapers";

    home.activation.serpantinumSettings = hm.dag.entryAfter [ "writeBoundary" ] ''
      run mkdir -p ${escapeShellArg (builtins.dirOf settingsTarget)}
      if [ ! -e ${escapeShellArg settingsTarget} ]; then
        run install -m 0644 ${settingsFile} ${escapeShellArg settingsTarget}
      fi
    '';

    systemd.user.services.serpantinum = mkIf cfg.systemd.enable {
      Unit = {
        Description = "Serpantinum shell daemon";
        After = [ cfg.systemd.target ];
        PartOf = [ cfg.systemd.target ];
        X-Restart-Triggers = [ "${settingsFile}" ];
      };

      Service = {
        ExecStart = "${cfg.package}/bin/serpantinumd ${optionalString cfg.vulkan "--vulkan "}start";
        Restart = "on-failure";
        KillMode = "mixed";
        TimeoutStopSec = "5s";
        Environment = mapAttrsToList (n: v: "${n}=${v}") cfg.systemd.environment;
      };

      Install.WantedBy = [ cfg.systemd.target ];
    };
  };
}
