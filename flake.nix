{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    chaotic = {
      url = "github:chaotic-cx/nyx/nyxpkgs-unstable";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    crit = {
      url = "github:tomasz-tomczyk/crit";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    claude-history = {
      url = "github:raine/claude-history";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, ... }@inputs: {
    # Add the sops module and the automatic secret registration layer to every entry in nixosConfigurations.
    # The module lists in devices/flake-edit.nix stay focused on configuring each device, and
    # extendModules keeps the cross-cutting wiring here in one place.
    nixosConfigurations = builtins.mapAttrs
      (_: cfg: cfg.extendModules {
        modules = [
          inputs.sops-nix.nixosModules.sops
          ./devices/secrets.nix
          # home-manager module so that secrets-agents.nix (home-manager side) can use sops.secrets.
          # The system-side module alone does not provide the home-manager.users.*.sops option.
          { home-manager.sharedModules = [ inputs.sops-nix.homeManagerModules.sops ]; }
        ];
      })
      (import ./devices/flake-edit.nix {
        inherit inputs;
        lib = nixpkgs.lib;
      });

    darwinConfigurations = {
      macbook = inputs.nix-darwin.lib.darwinSystem {
        system = "aarch64-darwin";
        specialArgs = { inherit inputs; };
        modules = [
          inputs.home-manager.darwinModules.home-manager
          inputs.sops-nix.darwinModules.sops
          { home-manager.sharedModules = [ inputs.sops-nix.homeManagerModules.sops ]; }
          ./devices/macbook/system.nix
        ];
      };
    };
  };
}
