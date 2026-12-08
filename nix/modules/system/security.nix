{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.ushinnary.security;
in {
  options.ushinnary.security = {
    howdy.enable = lib.mkEnableOption "Howdy facial recognition authentication";
    sudo.passwordlessCommands = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      # Only commands that can't be abused for root. Never add
      # nixos-rebuild (`--flake <any path>` = arbitrary root config),
      # nix-collect-garbage (wipes rollback generations) or fwupdmgr
      # (bypasses fwupd's auth_admin polkit actions; signed updates
      # already work unprivileged).
      default = [
        "/run/current-system/sw/bin/reboot"
        "/run/current-system/sw/bin/shutdown"
      ];
      description = "Commands that can be run with sudo without a password";
    };
  };

  config = lib.mkMerge [
    # ═══════════════════════════════════════════════════════════════
    #  General security hardening (always active)
    # ═══════════════════════════════════════════════════════════════
    {
      # ── Sudo ─────────────────────────────────────────────────────
      # sudo-rs: memory-safe drop-in for sudo (also provides `su`). The
      # module checks the generated sudoers with sudo-rs' visudo at build
      # time. `run0` (systemd/polkit) still works if sudo ever breaks.
      security.sudo-rs.enable = true;
      # Keep NH_FLAKE across `sudo nh os switch` (sudo resets the
      # environment). Safe: it only selects which flake to build, and
      # the caller could equally pass that flake as an argument.
      security.sudo-rs.extraConfig = ''
        Defaults env_keep += "NH_FLAKE"
      '';

      # ── SSH hardening ────────────────────────────────────────────
      services.openssh.settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        X11Forwarding = false;
        MaxAuthTries = 3;
        AllowTcpForwarding = "local";
        AllowAgentForwarding = false;
        ClientAliveInterval = 300;
        ClientAliveCountMax = 2;
      };

      # No fail2ban: sshd is only reachable via trustedInterfaces
      # (system/firewall.nix) and takes keys only, so it guarded nothing.

      # ── Kernel hardening (sysctl) ───────────────────────────────
      boot.kernel.sysctl = {
        # — Loose reverse-path filter (permits asymmetric Tailscale/WireGuard routing) —
        "net.ipv4.conf.all.rp_filter" = 2;
        "net.ipv4.conf.default.rp_filter" = 2;

        # — Reject ICMP redirects (MITM protection) —
        "net.ipv4.conf.all.accept_redirects" = 0;
        "net.ipv4.conf.default.accept_redirects" = 0;
        "net.ipv6.conf.all.accept_redirects" = 0;
        "net.ipv6.conf.default.accept_redirects" = 0;

        # — Don't send ICMP redirects (we're not a router) —
        "net.ipv4.conf.all.send_redirects" = 0;
        "net.ipv4.conf.default.send_redirects" = 0;

        # — Ignore broadcast pings —
        "net.ipv4.icmp_echo_ignore_broadcasts" = 1;

        # — Log Martian packets (impossible source addresses) —
        "net.ipv4.conf.all.log_martians" = 1;
        "net.ipv4.conf.default.log_martians" = 1;

        # — SYN flood protection —
        "net.ipv4.tcp_syncookies" = 1;
        "net.ipv4.tcp_max_syn_backlog" = 2048;

        # — Disable source routing —
        "net.ipv4.conf.all.accept_source_route" = 0;
        "net.ipv4.conf.default.accept_source_route" = 0;
        "net.ipv6.conf.all.accept_source_route" = 0;
        "net.ipv6.conf.default.accept_source_route" = 0;

        # — Hide kernel pointers from non-root users —
        "kernel.kptr_restrict" = 2;

        # — Restrict dmesg to root (prevents info leaks) —
        "kernel.dmesg_restrict" = 1;

        # — Restrict unprivileged eBPF (reduces exploit surface) —
        "kernel.unprivileged_bpf_disabled" = 1;

        # — Restrict perf_event (no unprivileged profiling) —
        "kernel.perf_event_paranoid" = 2;

        "kernel.yama.ptrace_scope" = 1;
        "kernel.sysrq" = 176;
        "net.core.bpf_jit_harden" = 2;
        "fs.suid_dumpable" = 0;
      };

      # ── Prevent core dumps (may leak secrets) ───────────────────
      security.pam.loginLimits = [
        {
          domain = "*";
          item = "core";
          type = "hard";
          value = "0";
        }
      ];
      systemd.coredump.settings.Coredump = {
        Storage = "none";
        ProcessSizeMax = "0";
      };

      # ── Restrict su to wheel group only ─────────────────────────
      security.pam.services.su.requireWheel = true;

      # No AppArmor/auditd: NixOS ships no profiles for anything running
      # here (upstream ones target /usr paths) and there were no audit
      # rules, so both cost boot time without confining anything.
    }

    # ═══════════════════════════════════════════════════════════════
    #  Howdy facial recognition (conditional)
    # ═══════════════════════════════════════════════════════════════
    (lib.mkIf cfg.howdy.enable {
      services.howdy = {
        enable = true;
        package = pkgs.howdy;
        settings = {
          core = {
            device_path = "/dev/video0";
            ignore_closed_eyes = true;
          };
          video = {
            dark_threshold = 90;
          };
        };
      };

      # Global PAM integration for Howdy (all services).
      # DankGreeter handles its own auth; Howdy is enabled globally
      # and individual PAM services can opt out if needed.
      security.pam.howdy.enable = true;
    })
  ];
}
