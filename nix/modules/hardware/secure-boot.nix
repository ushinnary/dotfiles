{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  cfg = config.ushinnary.hardware.secureBoot;
  sbctlPath = "/var/lib/sbctl";
in {
  imports = [inputs.lanzaboote.nixosModules.lanzaboote];

  options.ushinnary.hardware.secureBoot = lib.mkEnableOption "Secure Boot with lanzaboote (requires sbctl keys enrolled)";

  # Gate behind the option so hosts without enrolled keys (e.g. ryzo) stay on systemd-boot.
  config = lib.mkIf cfg {
    boot.loader.systemd-boot.enable = lib.mkForce false;

    boot.lanzaboote = {
      enable = true;
      pkiBundle = sbctlPath;
      configurationLimit = 3;
    };

    environment.systemPackages = [
      pkgs.sbctl
      pkgs.tpm2-tools
      pkgs.tpm2-tss
    ];

    boot.initrd.availableKernelModules = ["tpm_crb"];
  };
}
