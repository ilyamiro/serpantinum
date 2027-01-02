{ self, ... }:
{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.programs.serpantinum;
in
{
  options.programs.serpantinum = {
    enable = mkEnableOption "system-level support for the Serpantinum desktop shell";

    package = mkOption {
      type = types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = literalExpression "serpantinum.packages.<system>.default";
      description = "The Serpantinum package to use.";
    };
  };

  config = mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];
    programs.ski.enable = mkDefault true;
    networking.networkmanager.enable = mkDefault true;
    hardware.bluetooth.enable = mkDefault true;
    hardware.i2c.enable = mkDefault true;
    services.power-profiles-daemon.enable = mkDefault true;
    security.rtkit.enable = mkDefault true;
    security.pam.services.serpantinum = { };

    services.pipewire = {
      enable = mkDefault true;
      alsa.enable = mkDefault true;
      alsa.support32Bit = mkDefault true;
      pulse.enable = mkDefault true;
    };

    fonts.packages = [ pkgs.nerd-fonts.iosevka ];
  };
}
