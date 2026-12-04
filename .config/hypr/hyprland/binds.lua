local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- Example binds, see https://wiki.hypr.land/Configuring/Basics/Binds/ for more
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("kitty"))
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd("dolphin"))
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + I", hl.dsp.exec_cmd("qs -p ~/.config/quickshell/windows/settings.qml"))
hl.bind(mainMod .. " + G", hl.dsp.exec_cmd("qs ipc call overlay toggle"))
hl.bind(mainMod .. " + H", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("cliphist list | vicinae dmenu | cliphist decode | wl-copy"))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd("vicinae toggle"))

-- Move focus with mainMod + arrow keys
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0

    -- Focus or move active window to a workspace on the main monitor with mainMod + [0-9] (workspaces 1-10)
    hl.bind(mainMod .. " + " .. key,               hl.dsp.focus({ workspace = i}))
    hl.bind(mainMod .. " + SHIFT + " .. key,       hl.dsp.window.move({ workspace = i }))

    -- Focus or move active window to a workspace on the secondary monitor with mainMod + ALT + [0-9]) (workspaces 11-20)
    hl.bind(mainMod .. " + ALT + " .. key,         hl.dsp.focus({ workspace = i + 10, monitor = "desc:Acer Technologies ED320QR P 322503FF13W01" }))
    hl.bind(mainMod .. " + SHIFT + ALT + " .. key, hl.dsp.window.move({ workspace = i + 10, monitor = "desc:Acer Technologies ED320QR P 322503FF13W01" }))
end

-- Example special workspace (scratchpad)
hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("magic"))

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "r+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "r-1" }))

local function zoom(offset)
    local current = hl.get_config("cursor.zoom_factor")
    hl.config({ cursor = { zoom_factor = math.max(1.0, current + offset) } })
end
hl.bind(mainMod .. " + SHIFT + mouse_down", function() zoom(-0.5) end)
hl.bind(mainMod .. " + SHIFT + mouse_up",   function() zoom(0.5) end)

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 2%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 2%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })

-- Requires playerctl
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next & qs ipc call media updateState"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause & qs ipc call media updateState"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause & qs ipc call media updateState"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous & qs ipc call media updateState"),   { locked = true })

-- Custom
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("hyprlock"))
-- Screenshots (HyprCapture, plugins.lua): drag a region, click a window or
-- click the background for a whole monitor. Copied and saved to
-- ~/Pictures/Screenshots. The function defers the lookup until the plugin
-- has loaded.
hl.bind(mainMod .. " + SHIFT + S", function() hl.plugin.hyprcapture.open() end)
-- Same, then open the annotation editor
hl.bind(mainMod .. " + CTRL + S",  function() hl.plugin.hyprcapture.open_editor() end)
-- Whole monitor under the cursor
hl.bind("Print",                   function() hl.plugin.hyprcapture.open("fullscreen") end)
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd("hyprpicker"))
hl.bind(mainMod .. " + SHIFT + M", hl.dsp.exec_cmd("hypruler"))
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd("monitors-power toggle"), { locked = true })