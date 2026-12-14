{
  pkgs ? import <nixpkgs> { },
}:

pkgs.callPackage ./default.nix {
  upstreamSrc = ./upstream;
}
