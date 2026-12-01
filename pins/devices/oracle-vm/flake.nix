{
  description = "The Oracle VM, the dev loop host";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # disko's master: its latest release builds no image with the current nixpkgs' vmTools, which the fix
    # nix-community/disko@61c844e on master handles. Back to `/latest` once a release has it
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      disko,
      ...
    }:
    let
      user = "ovsds";
      userHome = {
        home-manager = {
          useGlobalPkgs = true;
          useUserPackages = true;
          backupFileExtension = "before-home-manager";
          users = {
            ${user} = ./modules/ovsds.nix;
            tamat = ./modules/tamat.nix;
          };
        };
      };
    in
    {
      # The Oracle Cloud Always Free Arm VM
      nixosConfigurations.oracle-vm = nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        specialArgs = { inherit user; };
        modules = [
          disko.nixosModules.disko
          ./modules/oracle-disk.nix
          ./modules/oracle.nix
          ./modules/system.nix
          home-manager.nixosModules.home-manager
          userHome
        ];
      };

      # The Oracle VM's raw disk, main.raw, with its system installed: the OCI custom image `oracle-image` uploads
      packages.aarch64-linux.oracle-vm-image =
        self.nixosConfigurations.oracle-vm.config.system.build.diskoImages;

      formatter = nixpkgs.lib.genAttrs [
        "aarch64-darwin"
        "x86_64-linux"
      ] (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);
    };
}
