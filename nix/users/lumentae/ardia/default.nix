{ pkgs, lib, ... }:

# Keeps the Ardia browser (dev.ardia.Ardia, installed as a user Flatpak from
# its GitHub release bundle) from contacting ardia.dev.
#
# Ardia talks to ardia.dev from two places:
# - the Chromium engine (remote kill switches): ardia-flags.conf makes
#   ardia.dev unresolvable there and keeps the engine off the proxy below;
# - the Rust app layer (libardia_app.so), which posts a daily "opened today"
#   ping to https://ardia.dev/otel/v1/logs even with sharing off. It resolves
#   with glibc but honours *_PROXY, so the Flatpak override sends it through
#   ardia-blocker, which refuses ardia.dev and tunnels every other host.
#   With the proxy down, those requests fail rather than go out directly.
#
# Sharing (off by default) and update checks are Ardia settings it rewrites
# itself, so they stay in the app: Settings > General.
# ardia.dev still opens in other browsers, just not inside Ardia.
#
# It also gives Ardia's UI the fonts it was designed for (see uiFonts).
let
  port = 18080;
  proxy = "http://127.0.0.1:${toString port}";
  noProxy = "localhost,127.0.0.1,::1";

  appDir = ".var/app/dev.ardia.Ardia";

  # Read by cobalt, the Flatpak launcher, with shell quoting, one flag per line
  flags = pkgs.writeText "ardia-flags.conf" ''
    --no-proxy-server
    '--host-resolver-rules=MAP ardia.dev ~NOTFOUND, MAP *.ardia.dev ~NOTFOUND'
  '';

  # Ardia's UI (GPUI, Zed's toolkit) asks for the macOS fonts ".SystemUIFont"
  # and "Menlo" and matches family names literally, ignoring fontconfig.
  # ".SystemUIFont" resolves to the first of Helvetica, Ubuntu, Adwaita Sans,
  # Cantarell, Noto Sans, ... that exists, so SF Pro Text goes in as
  # "Adwaita Sans" (unlike Helvetica, a name websites rarely ask for) and
  # Cascadia Mono as "Menlo". Only in Ardia's private font folder.
  sfPro = pkgs.callPackage ../../../pkgs/sf-pro/package.nix { };
  uiFonts = pkgs.runCommand "ardia-ui-fonts"
    { nativeBuildInputs = [ (pkgs.python3.withPackages (ps: [ ps.fonttools ])) ]; }
    ''
      mkdir -p $out
      for w in Light Regular Medium Semibold Bold; do
        python3 ${./rename-font.py} \
          ${sfPro}/share/fonts/opentype/SF-Pro-Text-$w.otf $out/AdwaitaSans-$w.otf "Adwaita Sans"
      done
      for w in Regular Bold; do
        python3 ${./rename-font.py} \
          ${pkgs.cascadia-code}/share/fonts/opentype/CascadiaMono-$w.otf $out/Menlo-$w.otf Menlo
      done
    '';
in
{
  systemd.user.services.ardia-blocker = {
    Unit.Description = "Local proxy that keeps Ardia from contacting ardia.dev";
    Service = {
      ExecStart = "${pkgs.python3}/bin/python3 -I ${./ardia-blocker.py}";
      Environment = [ "ARDIA_BLOCKER_PORT=${toString port}" ];
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "default.target" ];
  };

  # These paths were first set up by hand; force lets activation replace them
  xdg.configFile."systemd/user/ardia-blocker.service".force = true;
  xdg.configFile."systemd/user/default.target.wants/ardia-blocker.service".force = true;

  # Files read inside the sandbox must be real copies: home.file would make
  # them links into /nix/store, which the sandbox can't see.
  # $XDG_DATA_HOME/fonts in the sandbox is ${appDir}/data/fonts.
  home.activation.ardiaSandboxFiles = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run install -D -m644 ${flags} "$HOME/${appDir}/config/ardia-flags.conf"
    run rm -rf "$HOME/${appDir}/data/fonts/ardia-ui"
    run install -D -m644 -t "$HOME/${appDir}/data/fonts/ardia-ui" ${uiFonts}/*
  '';

  # Same file `flatpak override --user` writes; managed here, so change it here
  xdg.dataFile."flatpak/overrides/dev.ardia.Ardia".force = true;
  xdg.dataFile."flatpak/overrides/dev.ardia.Ardia".text = ''
    [Environment]
    HTTPS_PROXY=${proxy}
    HTTP_PROXY=${proxy}
    ALL_PROXY=${proxy}
    https_proxy=${proxy}
    http_proxy=${proxy}
    all_proxy=${proxy}
    NO_PROXY=${noProxy}
    no_proxy=${noProxy}
  '';
}
