{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.ushinnary.firewall;
in {
  options.ushinnary.firewall = {
    opensnitch = lib.mkEnableOption "Enable OpenSnitch application firewall";
    smbSharing = lib.mkEnableOption "SMB/Samba NetBIOS conntrack helper — enable on LAN desktops only";
    trustPhysicalInterfaces = lib.mkEnableOption "Trust wired and wireless interfaces as LAN interfaces";
  };

  config = {
    networking.networkmanager = {
      enable = true;
      dns = "systemd-resolved";
    };

    networking.nftables.enable = true;

    # ── Trust boundary ───────────────────────────────────────────────
    # VPN interfaces are always trusted. Physical interfaces are opt-in:
    # a laptop must not treat every public Wi-Fi network as the home LAN.
    #
    # Physical interfaces are scoped to RFC1918 IPv4 and link-local/ULA
    # IPv6 subnets in extraInputRules so externally routed IPv6 is dropped
    # even if a router is permissive.
    networking.firewall.trustedInterfaces = ["tailscale0"];

    networking.firewall.extraInputRules =
      ''
        iifname "wg*" accept
      ''
      + lib.optionalString cfg.trustPhysicalInterfaces (
        lib.concatMapStrings (iface: ''
          iifname "${iface}" ip saddr { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 } accept
          iifname "${iface}" ip6 saddr { fe80::/10, fc00::/7 } accept
        '') ["eth0" "enp*" "wlp*"]
      );

    networking.firewall = {
      enable = true;
      checkReversePath = "loose";

      # ── Logging ──────────────────────────────────────────────────
      # Log refused connection attempts and reverse-path drops without
      # spamming journald on stray Wi-Fi broadcast/multicast packets.
      logRefusedConnections = true;
      logRefusedPackets = false;
      logReversePathDrops = true;

      # No allowedTCPPorts/allowedUDPPorts here on purpose: anything
      # needed (SSH, KDE Connect, …) is reachable via trustedInterfaces
      # above. Nothing should be exposed beyond LAN/Tailscale/WireGuard.
    };

    # NetBIOS name-resolution broadcasts need a conntrack helper to work
    # correctly; declared via native nftables ct helper for atomic reloads.
    boot.kernelModules = lib.mkIf cfg.smbSharing ["nf_conntrack_netbios_ns"];

    networking.nftables.tables.smb-netbios = lib.mkIf cfg.smbSharing {
      family = "ip";
      content = ''
        ct helper netbios-ns {
          type "netbios-ns" protocol udp;
        }
        chain output {
          type filter hook output priority raw; policy accept;
          udp dport 137 ct state new ct helper set "netbios-ns"
        }
      '';
    };

    # ── Egress (outbound) application firewall ─────────────────────
    # OpenSnitch intercepts EVERY outbound connection at the process level.
    # A popup asks you to Allow / Deny each new app→destination pair.
    # Rules are remembered so you only decide once per app.
    services.opensnitch = lib.mkIf cfg.opensnitch {
      enable = true;
      settings = {
        DefaultAction = "deny"; # deny unknown traffic when UI is not running
        DefaultDuration = "until restart"; # temporary rules reset on reboot
        ProcMonitorMethod = "proc"; # "ebpf" is faster but fails on kernel 6.19+
        LogLevel = 1; # 0=debug … 4=error
      };
    };

    # OpenSnitch UI — shows popup prompts and lets you manage rules
    environment.systemPackages = lib.mkIf cfg.opensnitch [pkgs.opensnitch-ui];

    services.tailscale = {
      enable = true;
      openFirewall = true;
    };
  };
}
