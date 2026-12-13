
{ config, lib, pkgs, ... }:

let
  cfg = config.programs.flclashx;
in
{
  options.programs.flclashx = {
    enable = lib.mkEnableOption "FlClashX";

    package = lib.mkOption {
      type = lib.types.package;
      description = "FlClashX package to install.";
    };

    tun = {
      enable = lib.mkEnableOption "FlClashX TUN helper service";

      ownerUid = lib.mkOption {
        type = lib.types.ints.positive;
        description = "UID of the authorized Helper owner.";
      };

      ownerGid = lib.mkOption {
        type = lib.types.ints.positive;
        description = "Primary GID of the authorized Helper owner.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    programs.dconf.enable = lib.mkDefault true;

    systemd.services.flclashx-helper = lib.mkIf cfg.tun.enable {
      description = "FlClashX Helper Service";

      wantedBy = [ "multi-user.target" ];

      after = [
        "network-online.target"
        "nftables.service"
        "iptables.service"
      ];

      unitConfig = {
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };

      environment = {
        FLCLASH_HELPER_OWNER_UID = toString cfg.tun.ownerUid;
        FLCLASH_HELPER_OWNER_GID = toString cfg.tun.ownerGid;
      };

      serviceConfig = {
        Type = "simple";

        ExecStart =
          "${cfg.package}/app/flclashx/FlClashXHelperService";

        User = "root";
        Group = toString cfg.tun.ownerGid;

        RuntimeDirectory = "flclashx";
        RuntimeDirectoryMode = "0755";

        Restart = "on-failure";
        RestartSec = 5;
      };
    };
  };
}

