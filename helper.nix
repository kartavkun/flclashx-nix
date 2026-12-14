{
  rustPlatform,
  src,
  core,
}:

rustPlatform.buildRustPackage {
  pname = "flclashx-helper";
  version = "0.5.12";

  inherit src;
  patches = [ ./pkgs/flclashx/patches/nix-managed-helper.patch ];
  env.FLCLASHX_NIX_MANAGED = "1";

  cargoRoot = "services/helper";
  buildAndTestSubdir = "services/helper";

  cargoHash = "sha256-M7m+rs96S4CkQK/mnJ+5IcHXQKMl3Yp2bovdpwc+Nn4=";

  preBuild = ''
    export CORE_NAME="FlClashCore"
    export CORE_SHA256="$(
      sha256sum ${core}/bin/FlClashCore | cut -d ' ' -f 1
    )"

    echo "Core SHA256: $CORE_SHA256"
  '';

  postInstall = ''
    mv $out/bin/helper $out/bin/FlClashXHelperService
  '';
}
