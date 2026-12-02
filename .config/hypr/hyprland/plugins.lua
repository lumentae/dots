-- no-suspend (nix/pkgs/hyprland-no-suspend): Hyprland can leave a moved window
-- marked "suspended", so kitty and Qt apps stop drawing until a workspace
-- switch. Home-manager links the plugin, built for this Hyprland, here.
hl.plugin.load(os.getenv("HOME") .. "/.local/share/hyprland/plugins/libno-suspend.so")
