{
  config,
  pkgs,
  lib,
  ...
}: let
  cfg = config.ushinnary.apps;
  hasDesktop =
    config.ushinnary.desktop.gnome
    || config.ushinnary.desktop.cosmic
    || config.ushinnary.desktop.plasma
    || config.ushinnary.desktop.niri;
in {
  options.ushinnary.apps.davinciResolve = lib.mkEnableOption "DaVinci Resolve Studio";

  config = {
    environment.systemPackages = with pkgs;
      lib.optional hasDesktop firefox
      ++ lib.optional cfg.davinciResolve davinci-resolve-studio;
  };
}
