{
  config,
  lib,
  ...
}: let
  cfg = config.ushinnary.gpu.nvidia;
in {
  config = lib.mkIf (cfg.enable && (builtins.isInt cfg.powerLimit)) {
    hardware.nvidia.nvidiaPersistenced = true;

    systemd.services."set-nvidia-power-limit" = {
      description = "Set NVIDIA GPU Power Limit on Boot";
      path = [config.hardware.nvidia.package];
      script = ''
        nvidia-smi -pl ${toString cfg.powerLimit}
      '';
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = "root";
      };
      wantedBy = ["multi-user.target"];
      requires = ["nvidia-persistenced.service"];
      after = ["nvidia-persistenced.service"];
    };
  };
}
