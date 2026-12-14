{
  nixpkgs,
  pkgs,
  module,
}:
let
  evaluate =
    options:
    (nixpkgs.lib.nixosSystem {
      system = pkgs.stdenv.hostPlatform.system;
      modules = [
        module
        {
          programs.flclashx = options;
          networking.firewall.trustedInterfaces = [ "existing" ];
        }
      ];
    }).config;
  enabled = {
    enable = true;
  };
  named = evaluate (
    enabled
    // {
      tun = {
        enable = true;
        owner = "runtime-user";
      };
    }
  );
  numeric = evaluate (
    enabled
    // {
      tun = {
        enable = true;
        ownerUid = 1000;
        ownerGid = 100;
        trustedInterface = "custom-tun";
      };
    }
  );
  optedOut = evaluate (
    enabled
    // {
      tun = {
        enable = true;
        owner = "runtime-user";
        trustedInterface = null;
      };
    }
  );
  disabled = evaluate enabled;
  failed =
    options:
    builtins.any (a: !a.assertion && pkgs.lib.hasPrefix "FlClashX TUN requires" a.message)
      (evaluate (
        enabled
        // {
          tun = options // {
            enable = true;
          };
        }
      )).assertions;
  rootRejected =
    builtins.any (a: !a.assertion && pkgs.lib.hasPrefix "programs.flclashx.tun.owner must" a.message)
      (evaluate (
        enabled
        // {
          tun = {
            enable = true;
            owner = "root";
          };
        }
      )).assertions;
  service = c: c.systemd.services.flclashx-helper.serviceConfig;
  trusted = c: c.networking.firewall.trustedInterfaces;
in
assert named.programs.flclashx.package.drvPath == (pkgs.callPackage ../default.nix { }).drvPath;
assert (service named).User == "root";
assert (service named).RuntimeDirectory == "flclashx";
assert (service named).ExecStart != (service numeric).ExecStart;
assert builtins.elem "FlClashX" (trusted named);
assert builtins.elem "custom-tun" (trusted numeric);
assert builtins.elem "existing" (trusted named);
assert !(builtins.elem "FlClashX" (trusted optedOut));
assert !(builtins.elem "FlClashX" (trusted disabled));
assert !(disabled.systemd.services ? flclashx-helper);
assert failed { };
assert failed { ownerUid = 1000; };
assert failed {
  owner = "runtime-user";
  ownerUid = 1000;
  ownerGid = 100;
};
assert rootRejected;
pkgs.runCommand "flclashx-module-evaluation" { } "touch $out"
