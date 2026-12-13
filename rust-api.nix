{
  stdenv,
  rustPlatform,
  pkg-config,
  libx11,
  libxcb,
  libxkbcommon,
  src,
}:

rustPlatform.buildRustPackage {
  pname = "flclashx-rust-api";
  version = "0.5.12";

  inherit src;

  cargoRoot = "plugins/rust_api/rust";
  buildAndTestSubdir = "plugins/rust_api/rust";

  cargoHash = "sha256-5ie8iNeumnThUHet6BULxlqEygVfbE+YoZ9SQxk9Lrc=";

  nativeBuildInputs = [
    pkg-config
  ];

  buildInputs = [
    libx11
    libxcb
    libxkbcommon
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib

    install -Dm755 \
      target/${stdenv.hostPlatform.rust.rustcTarget}/release/librust_api.so \
      $out/lib/librust_api.so

    runHook postInstall
  '';
}
