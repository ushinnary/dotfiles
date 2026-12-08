{
  description = "Ushinnary NixOS Configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko/latest";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-hardware = {
      url = "github:NixOS/nixos-hardware/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {nixpkgs, ...} @ inputs: let
    vars = import ./vars.nix;
    mkHost = import ./lib/mkHost.nix {inherit inputs vars;};
    asusHost = mkHost {
      name = "asus-vivobook-s14";
      extraModules = [
        inputs.nixos-hardware.nixosModules.asus-battery
      ];
    };
  in {
    # Canonical formatter for this repo — `nix fmt` (or nix/fmt.sh) uses
    # this. Matches pkgs.alejandra used elsewhere (Nixvim's nix formatter).
    formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.alejandra;

    nixosConfigurations = {
      # Hostname: ryzo
      ryzo = mkHost {
        name = "ryzo";
      };

      # Hostname: asus-vivobook-s14 (Laptop)
      asus-vivobook-s14 = asusHost;

      # Pure bootstrap target for initial installs before sbctl keys exist.
      asus-vivobook-s14-bootstrap = asusHost.extendModules {
        modules = [
          {
            ushinnary.hardware.secureBoot = nixpkgs.lib.mkForce false;
          }
        ];
      };
    };
  };
}
