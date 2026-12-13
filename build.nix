let
  pkgs = import (builtins.getFlake "nixpkgs") {};

  src = ./upstream;

  core = pkgs.callPackage ./core.nix {
    inherit src;
  };

  helper = pkgs.callPackage ./helper.nix {
    inherit src core;
  };

  rust-api = pkgs.callPackage ./rust-api.nix {
    inherit src;
  };

in
pkgs.callPackage ./default.nix {
  inherit src core helper rust-api;
}
