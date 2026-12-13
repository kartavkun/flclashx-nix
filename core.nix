{
  buildGoModule,
  src,
}:

buildGoModule {
  pname = "flclashx-core";
  version = "0.5.12";

  inherit src;

  modRoot = "core";

  subPackages = [
    "cmd/core"
  ];

  vendorHash = "sha256-FL7q/bwUaJ9SkjAXRarRS98fP2zeV4wkcjSQFk+60ac=";

  tags = [
    "with_gvisor"
  ];

  ldflags = [
    "-w"
    "-s"
    "-X github.com/metacubex/mihomo/constant.Version=v1.19.35"
  ];

  env.CGO_ENABLED = 0;

  dontStrip = true;
  dontPatchELF = true;

  postInstall = ''
    mv $out/bin/core $out/bin/FlClashCore
  '';
}
