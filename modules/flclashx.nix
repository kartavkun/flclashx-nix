{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.flclashx;
  startHelper = pkgs.writeShellScript "flclashx-helper-start" ''
    set -eu
    ${lib.optionalString (cfg.tun.owner != null) ''
      owner=${lib.escapeShellArg cfg.tun.owner}
      if ! record=$(${lib.getExe' pkgs.glibc.getent "getent"} passwd -- "$owner"); then
        echo "FlClashX Helper: cannot resolve owner '$owner' through NSS" >&2
        exit 1
      fi
      IFS=: read -r name password uid gid rest <<< "$record"
      if [[ "$name" != "$owner" || ! "$uid" =~ ^[1-9][0-9]*$ || ! "$gid" =~ ^[1-9][0-9]*$ ]]; then
        echo "FlClashX Helper: '$owner' must resolve to a named user with nonzero UID and primary GID" >&2
        exit 1
      fi
    ''}
    ${lib.optionalString (cfg.tun.owner == null) ''
      uid=${toString cfg.tun.ownerUid}
      gid=${toString cfg.tun.ownerGid}
    ''}
    export FLCLASH_HELPER_OWNER_UID="$uid" FLCLASH_HELPER_OWNER_GID="$gid"
    exec ${lib.getExe' pkgs.util-linux "setpriv"} --regid "$gid" --clear-groups -- \
      ${cfg.package}/app/flclashx/FlClashXHelperService
  '';
in
{
  options.programs.flclashx = {
    enable = lib.mkEnableOption "FlClashX";

    package = lib.mkPackageOption pkgs "flclashx" { };

    tun = {
      enable = lib.mkEnableOption "FlClashX TUN helper service";

      owner = lib.mkOption {
        type = lib.types.nullOr lib.types.nonEmptyStr;
        default = null;
        example = "alice";
        description = ''
          Account allowed to connect to the privileged Helper. Its UID and
          primary GID are resolved through NSS when the service starts.
          The account must be available at that point and both IDs must be
          nonzero. Alternatively, set both ownerUid and ownerGid.
        '';
      };

      trustedInterface = lib.mkOption {
        type = lib.types.nullOr lib.types.nonEmptyStr;
        default = "FlClashX";
        description = ''
          TUN interface to trust in the firewall for the stacks selected in
          FlClashX. This allows stacks such as Mixed and System to reach the
          local Mihomo TCP listener. The firewall accepts all incoming
          traffic on this interface. Set this to the TUN device name
          configured in FlClashX, or to null if your selected stack works
          without the exception.
        '';
      };

      ownerUid = lib.mkOption {
        type = lib.types.nullOr (lib.types.ints.between 1 4294967294);
        default = null;
        description = "Numeric UID of the authorized Helper owner. Use with ownerGid instead of owner.";
      };

      ownerGid = lib.mkOption {
        type = lib.types.nullOr (lib.types.ints.between 1 4294967294);
        default = null;
        description = "Numeric primary GID of the authorized Helper owner. Use with ownerUid instead of owner.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = lib.optionals cfg.tun.enable [
      {
        assertion =
          if cfg.tun.owner == null then
            cfg.tun.ownerUid != null && cfg.tun.ownerGid != null
          else
            cfg.tun.ownerUid == null && cfg.tun.ownerGid == null;
        message = "FlClashX TUN requires either programs.flclashx.tun.owner or both ownerUid and ownerGid.";
      }
      {
        assertion = cfg.tun.owner != "root";
        message = "programs.flclashx.tun.owner must name a non-root user.";
      }
    ];

    environment.systemPackages = [ cfg.package ];

    programs.dconf.enable = lib.mkDefault true;

    networking.firewall.trustedInterfaces = lib.mkIf (
      cfg.tun.enable && cfg.tun.trustedInterface != null
    ) [ cfg.tun.trustedInterface ];

    systemd.services.flclashx-helper = lib.mkIf cfg.tun.enable {
      description = "FlClashX Helper Service";

      wantedBy = [ "multi-user.target" ];

      after = [
        "network-online.target"
        "nss-user-lookup.target"
        "nftables.service"
        "iptables.service"
      ];

      unitConfig = {
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };

      serviceConfig = {
        Type = "simple";
        ExecStart = startHelper;
        User = "root";

        RuntimeDirectory = "flclashx";
        RuntimeDirectoryMode = "0755";

        Restart = "on-failure";
        RestartSec = 5;
      };
    };
  };
}
