{
  lib,
  callPackage,
  fetchFromGitHub,
  runCommand,
  stdenv,
  flutter,
  gtk3,
  libx11,
  libepoxy,
  libsecret,
  libayatana-appindicator,
  libxkbcommon,
  sqlite,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  jq,
  glib,
  which,
  dconf,
  gsettings-desktop-schemas,
  upstreamSrc ? fetchFromGitHub {
    owner = "flclashx";
    repo = "FlClashX";
    rev = "387d2f9d880c1b02abd6f0819a1451fb39986e6d";
    fetchSubmodules = true;
    hash = "sha256-qMKuM0MUjq7N5dVi6ooyC7+V9POestWtI2HGhnywrgg=";
  },
}:

let
  version = "0.5.12";

  core = callPackage ./core.nix { src = upstreamSrc; };
  helper = callPackage ./helper.nix {
    src = upstreamSrc;
    inherit core;
  };
  rust-api = callPackage ./rust-api.nix { src = upstreamSrc; };

  patchedSrc = runCommand "flclashx-patched-source" { } ''
    mkdir -p "$out"
    cp -R ${upstreamSrc}/. "$out/"
    chmod -R u+w "$out"

    cd "$out"

    # Keep the explicit Rust Native Assets hook, without Flutter's app-wide
    # automatic asset discovery. The hook points at the separate derivation.
    substituteInPlace pubspec.yaml \
      --replace-fail 'build_assets: true' 'build_assets: false'

    # The pinned Flutter SDK rejects final named parameters in these typedefs.
    substituteInPlace \
      lib/views/profiles/custom/groups.dart \
      lib/views/profiles/custom/rules.dart \
      --replace-fail \
      'final VoidCallback? onPressed,' \
      'VoidCallback? onPressed,'

    cp ${./pkgs/flclashx/patches/rust-api-hook.dart} \
      plugins/rust_api/hook/build.dart

    substituteInPlace plugins/rust_api/hook/build.dart \
      --replace-fail '@RUST_API_LIBRARY@' \
      '${rust-api}/lib/librust_api.so'
  '';

in

flutter.buildFlutterApplication {
  pname = "flclashx";
  inherit version;

  passthru = {
    inherit core helper rust-api;
  };

  meta = {
    description = "Flutter desktop client for Mihomo";
    homepage = "https://github.com/flclashx/FlClashX";
    changelog = "https://github.com/flclashx/FlClashX/blob/v${version}/CHANGELOG.md";
    license = lib.licenses.gpl3Only;
    mainProgram = "FlClashX";
    platforms = [
      "aarch64-linux"
      "x86_64-linux"
    ];
  };

  flutterBuildFlags = [
    "--dart-define=APP_ENV=stable"
    "--dart-define=APP_VERSION=${version}"
    "--dart-define=CORE_VERSION=v1.19.35"
    "--dart-define=NIX_PACKAGE=true"
  ];

  env.FLCLASHX_CHANNEL = "stable";

  src = patchedSrc;

  patches = [ ./pkgs/flclashx/patches/nix-managed-gui.patch ];

  pubspecLock = lib.importJSON ./pubspec.lock.json;

  gitHashes = {
    launch_at_startup = "sha256-vr679QsLuIYyW9gaAHA4Uya4f6spWHViijDJSEnfrPw=";
  };

  nativeBuildInputs = [
    makeWrapper
    copyDesktopItems
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "com.follow.clashx";
      desktopName = "FlClashX";
      exec = "FlClashX %u";
      icon = "com.follow.clashx";
      categories = [ "Network" ];
      keywords = [
        "FlClashX"
        "Clash"
        "Mihomo"
        "Proxy"
      ];
      mimeTypes = map (scheme: "x-scheme-handler/${scheme}") [
        "clash"
        "clashmeta"
        "flclash"
        "flclashx"
        "clashx"
      ];
      startupNotify = true;
      startupWMClass = "com.follow.clashx";
    })
  ];

  buildInputs = [
    gtk3
    libx11
    libepoxy
    libsecret
    libayatana-appindicator
    libxkbcommon
    sqlite
    dconf
    gsettings-desktop-schemas
  ];

  extraWrapProgramArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath [
      glib
      which
    ])
  ];

  preBuild = ''
    mkdir -p libclash/linux

    cp ${core}/bin/FlClashCore \
      libclash/linux/FlClashCore

    cp ${helper}/bin/FlClashXHelperService \
      libclash/linux/FlClashXHelperService

    coreHash=$(sha256sum libclash/linux/FlClashCore | cut -d ' ' -f 1)

    printf '{"coreSha256":"%s"}\n' "$coreHash" \
      > libclash/linux/manifest.json
  '';

  postInstall = ''
    rm -f "$out/bin/manifest.json"
    rm -f "$out/bin/FlClashCore"
    rm -f "$out/bin/FlClashXHelperService"
    install -Dm644 assets/images/icon.png "$out/share/pixmaps/com.follow.clashx.png"
    install -Dm644 LICENSE "$out/share/licenses/flclashx/LICENSE"
  '';

  nativeInstallCheckInputs = [ jq ];
  doInstallCheck = stdenv.buildPlatform.canExecute stdenv.hostPlatform;
  installCheckPhase = ''
    runHook preInstallCheck

    bundle="$out/app/flclashx"
    original=$(sha256sum "${core}/bin/FlClashCore" | cut -d ' ' -f 1)
    bundled=$(sha256sum "$bundle/FlClashCore" | cut -d ' ' -f 1)
    manifest=$(jq -er '.coreSha256 | strings' "$bundle/manifest.json")
    expected=$("$bundle/FlClashXHelperService" --print-core-sha256)
    if [[ "$original" != "$bundled" || "$original" != "$manifest" || "$original" != "$expected" ]]; then
      echo "FlClashX Core SHA256 mismatch: original=$original bundle=$bundled manifest=$manifest helper=$expected" >&2
      exit 1
    fi
    test -s "$bundle/lib/librust_api.so"

    runHook postInstallCheck
  '';

  # The bundle must preserve the exact Core bytes authenticated by Helper.
  dontStrip = true;
}
