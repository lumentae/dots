# Hyprland plugin that stops Hyprland from marking windows "suspended"; see
# main.cpp for why. Built against the Hyprland in this config, so the two
# always match.
{ hyprlandPlugins }:

hyprlandPlugins.mkHyprlandPlugin {
  pluginName = "no-suspend";
  version = "1.0";
  src = ./.;
  meta.description = "Never mark Hyprland windows as suspended";

  buildPhase = ''
    runHook preBuild
    $CXX -shared -fPIC -std=c++2c -O2 main.cpp -o no-suspend.so \
      $(pkg-config --cflags pixman-1 libdrm hyprland pangocairo libinput libudev wayland-server xkbcommon)
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 no-suspend.so $out/lib/libno-suspend.so
    runHook postInstall
  '';
}
