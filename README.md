# FlClashX for NixOS

This repository packages [FlClashX](https://github.com/flclashx/FlClashX) 0.5.12 for Linux. It builds the Flutter GUI, Mihomo Core, Rust Helper, and Rust API from source. It also provides a NixOS module for the privileged TUN service. Upstream releases, profiles, and application settings remain under FlClashX's control. The package adds Nix-managed installation, a desktop entry, and an integrity check for the installed bundle.

## Install or run with a flake

Use a local checkout, or replace `.` with the flake reference for the repository you want to install.

```sh
nix run .
nix profile install .
```

For a NixOS configuration, add the repository as an input and import its module. Replace the example path with the path or Git reference for your checkout.

```nix
# In the system flake's inputs
flclashx.url = "path:/path/to/flclashx-nix";

# In nixpkgs.lib.nixosSystem's modules list
inputs.flclashx.nixosModules.default
```

For the GUI and System Proxy alone:

```nix
programs.flclashx.enable = true;
```

For TUN, choose the desktop user that may control the Helper:

```nix
programs.flclashx = {
  enable = true;
  tun = {
    enable = true;
    owner = "alice";
  };
};
```

The service resolves the owner's UID and primary GID through NSS at startup. This also works for dynamically allocated NixOS IDs. The account must be resolvable when the service starts, with nonzero UID and primary GID. For accounts whose IDs must be supplied explicitly, set both `ownerUid` and `ownerGid` and omit `owner`.

Apply the configuration through your normal NixOS deployment process. Use the installed `FlClashX` when testing the service, because the GUI and Helper must agree on the Core hash.

## Build from source

```sh
nix build .#flclashx
nix build .#core .#helper .#rust-api
```

For a build independent of flakes, point `NIX_PATH` at a compatible Nixpkgs checkout and run:

```sh
nix-build -I nixpkgs=/path/to/nixpkgs -E '(import <nixpkgs> {}).callPackage ./default.nix {}'
```

`nix-build -I nixpkgs=/path/to/nixpkgs build.nix` uses the local `./upstream` checkout for development. The standard package fetches the source at a fixed commit and uses pinned Go, Cargo, and Dart dependency inputs. The flake pins the Nixpkgs used for this project's builds. The bundle's post-fixup install check compares the original Core, installed Core, manifest, and the hash compiled into the installed Helper.

| Architecture | Verification |
| --- | --- |
| `aarch64-linux` | The package and its build checks pass on Apple M1. An earlier build of FlClashX 0.5.12 was exercised on NixOS with Asahi Linux and Hyprland, including System Proxy and the System, Mixed, and gVisor TUN stacks. |
| `x86_64-linux` | Package and module are available for evaluation and native CI builds. Desktop and TUN runtime testing is pending. |

## Linux desktop and networking

FlClashX ships an application menu entry and an upstream icon. The entry advertises the upstream subscription schemes `clash`, `clashmeta`, `flclash`, `flclashx`, and `clashx`. The desktop handles default application selection. If a previous install registered a per-user handler, choose FlClashX again in your desktop settings or use `xdg-mime default com.follow.clashx.desktop x-scheme-handler/flclashx` for that scheme.

System Proxy uses the upstream desktop backend. Desktop settings, such as GNOME's GSettings proxy keys, only affect applications that consume those settings. Desktop-specific tools and a working session bus may be needed. On lightweight sessions, applications with their own proxy configuration may need to be pointed at FlClashX's local proxy port. TUN handles traffic through the OS routing table and does not depend on applications honoring these desktop settings.

The GUI runs as the signed-in user. The NixOS module runs Helper as root with the selected primary group. The Unix socket is group-accessible (`0660`), and Helper also checks the peer's UID. Helper and Core are loaded from the same immutable package. Upstream's Core verification remains enabled.

With TUN enabled, the module adds `FlClashX` to `networking.firewall.trustedInterfaces`. NixOS accepts all incoming traffic from that interface, including traffic to local services. The exception is limited to that interface. It allows the TCP listeners used by Mixed and System to receive traffic from TUN. Set `programs.flclashx.tun.trustedInterface` to the configured TUN name if you change it in FlClashX, or to `null` to omit the exception. gVisor worked without the exception in the tested setup.

The application can report new upstream releases. Install package updates through Nix, for example by updating the Flake input of a NixOS configuration once that input has a newer version. The GUI does not install updates or register its own replacement desktop handler. The bundled Helper does not install or uninstall a service. Enable, upgrade, and remove it through the NixOS module.

## Diagnose a test run

```sh
systemctl status flclashx-helper.service --no-pager
journalctl -u flclashx-helper.service -b -n 80 --no-pager
ls -l /run/flclashx/helper.sock
ip -s link show dev FlClashX
ip -4 rule show
curl -4v --noproxy '*' --max-time 15 https://ipinfo.io/ip
```

- If Helper fails at startup, inspect the journal and check the account with `getent passwd alice`. For a Core hash mismatch, restart the GUI from the system package and check that the service points to the same package generation.
- Test TUN with System Proxy and other TUN clients disabled. Compare interface counters before and after a request and check the rule selected by Mihomo. A request routed as `DIRECT` can retain the normal public IP.
- If gVisor works and Mixed or System times out, check whether the configured TUN interface name matches `trustedInterface`.
- For a build-only verification, use `nix flake check --no-build --all-systems` to evaluate or `nix flake check` to build checks for the current architecture. Native CI builds each architecture separately. GUI behavior, subscription delivery, and live networking require a desktop session and are manual tests.

## Upstream and licensing

This is downstream packaging for the [FlClashX source release](https://github.com/flclashx/FlClashX/tree/v0.5.12). See [LICENSE.md](LICENSE.md) for provenance, license scope, and the outstanding release licensing decision.
