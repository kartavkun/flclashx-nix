{ pkgs, package }:
pkgs.runCommand "flclashx-desktop-check"
  {
    nativeBuildInputs = [
      pkgs.desktop-file-utils
      pkgs.binutils
    ];
  }
  ''
    desktop=${package}/share/applications/com.follow.clashx.desktop
    bundle=${package}/app/flclashx
    desktop-file-validate "$desktop"
    grep -Fx 'Exec=FlClashX %u' "$desktop"
    grep -Fx 'Icon=com.follow.clashx' "$desktop"
    grep -Ex 'Categories=Network;?' "$desktop"
    for scheme in clash clashmeta flclash flclashx clashx; do
      grep -Eq "^MimeType=(.*;)?x-scheme-handler/$scheme(;|$)" "$desktop"
    done

    # Flutter plugins are loaded by the GUI, whose RUNPATH supplies the engine.
    # Check the executable's dependency graph and the independently loaded
    # Rust API without relying on a host LD_LIBRARY_PATH.
    for binary in "$bundle/FlClashX" "$bundle/FlClashXHelperService" "$bundle/lib/librust_api.so"; do
      env -u LD_LIBRARY_PATH ${pkgs.glibc.bin}/bin/ldd "$binary" > dependencies.txt
      if grep -F 'not found' dependencies.txt; then
        echo "Unresolved shared library of $binary" >&2
        exit 1
      fi
    done
    test -s ${package}/share/pixmaps/com.follow.clashx.png
    test -x ${package}/bin/FlClashX

    for binary in "$bundle/FlClashX" "$bundle/FlClashXHelperService" "$bundle"/lib/*.so; do
      readelf -d "$binary" > dynamic.txt
      if grep -E '\((RPATH|RUNPATH)\).*\[/build/|\((RPATH|RUNPATH)\).*:/build/' dynamic.txt; then
        echo "Build directory in RPATH of $binary" >&2
        exit 1
      fi
    done

    # These commands must fail before reaching the upstream systemctl calls.
    for operation in install uninstall; do
      if "$bundle/FlClashXHelperService" "$operation" > helper.log 2>&1; then
        echo "Nix-managed Helper unexpectedly accepted $operation" >&2
        exit 1
      fi
      grep -F 'managed through NixOS configuration' helper.log
    done
    touch "$out"
  ''
