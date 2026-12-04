-- no-suspend (nix/pkgs/hyprland-no-suspend): Hyprland can leave a moved window
-- marked "suspended", so kitty and Qt apps stop drawing until a workspace
-- switch. Home-manager links the plugin, built for this Hyprland, here.
hl.plugin.load(os.getenv("HOME") .. "/.local/share/hyprland/plugins/libno-suspend.so")

-- HyprCapture (nix/flake.nix input): screenshot overlay with a frozen
-- desktop, selection editor and recording. Binds are in binds.lua.
hl.plugin.load(os.getenv("HOME") .. "/.local/share/hyprland/plugins/libhyprcapture.so")

-- Hyprland reads this file once before loading plugins and again after, so
-- only set HyprCapture's options once it exists; before that they'd be
-- unknown keys, and the errors stop the plugin from loading
if hl.plugin.hyprcapture then
    hl.config({
        plugin = {
            hyprcapture = {
                -- Dim and freeze every monitor, not only the one under the cursor
                overlay_scope = "all",
                fullscreen_scope = "current",
                save = true,
                clipboard = true,
                save_dir = "~/Pictures/Screenshots",
            },
        },
    })
end
