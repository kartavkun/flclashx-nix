{
  description = "FlClashX for NixOS, built from source";

  inputs.nixpkgs.url = "nixpkgs";

  outputs =
    { self, nixpkgs }:

    let
      systems = [
        "aarch64-linux"
        "x86_64-linux"
      ];

      forAllSystems = nixpkgs.lib.genAttrs systems;

    in
    {
      packages = forAllSystems (
        system:

        let
          pkgs = nixpkgs.legacyPackages.${system};

          flclashx = pkgs.callPackage ./default.nix { };

        in
        {
          inherit (flclashx) core helper rust-api;
          inherit flclashx;

          default = flclashx;
        }
      );

      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt);

      checks = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          package = self.packages.${system}.default;
        in
        {
          module = import ./tests/module.nix {
            inherit nixpkgs pkgs;
            module = self.nixosModules.default;
          };
          desktop = import ./tests/desktop.nix { inherit pkgs package; };
          inherit package;
        }
      );

      nixosModules.default = { lib, pkgs, ... }: {
        imports = [
          ./modules/flclashx.nix
        ];

        programs.flclashx.package = lib.mkDefault self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      };
    };
}
