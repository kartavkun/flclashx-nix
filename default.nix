{
  lib,
  runCommand,
  flutter,
  gtk3,
  libx11,
  libepoxy,
  libsecret,
  libayatana-appindicator,
  libxkbcommon,
  sqlite,
  makeWrapper,
  src,
  core,
  helper,
  rust-api,
  glib,
  which,
  dconf,
  gsettings-desktop-schemas,
}:

let
  patchedSrc = runCommand "flclashx-patched-source" {} ''
    mkdir -p "$out"
    cp -R ${src}/. "$out/"
    chmod -R u+w "$out"

    cd "$out"

    substituteInPlace pubspec.yaml \
      --replace-fail 'build_assets: true' 'build_assets: false'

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
    version = "0.5.12";

  flutterBuildFlags = [
    "--dart-define=APP_ENV=stable"
    "--dart-define=APP_VERSION=0.5.12"
    "--dart-define=CORE_VERSION=v1.19.35"
  ];

  env.FLCLASHX_CHANNEL = "stable";

  src = patchedSrc;

  pubspecLock = lib.importJSON ./pubspec.lock.json;

  gitHashes = {
    launch_at_startup =
      "sha256-vr679QsLuIYyW9gaAHA4Uya4f6spWHViijDJSEnfrPw=";
  };

  nativeBuildInputs = [
    makeWrapper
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
    (lib.makeBinPath [ glib which ])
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
  '';

  dontStrip = true;
}

