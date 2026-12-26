-- Every bind gets a "Category: description"; `keybinds` (SUPER+F1) lists them
-- from `hyprctl binds`, so the cheat sheet is always in sync with this file.
local p   = require("modules.programs")
local vnc = require("modules.vnc")
local mod = "SUPER"

local function bind(keys, dsp, desc, opts)
    opts = opts or {}
    opts.description = desc
    hl.bind(keys, dsp, opts)
end

-- Help
bind(mod .. " + F1", hl.dsp.exec_cmd(os.getenv("HOME") .. "/dotfiles/bin/keybinds --menu"), "Help: show this keybind list")

-- Apps
bind(mod .. " + Return", hl.dsp.exec_cmd(p.terminal),    "Apps: terminal (kitty)")
bind(mod .. " + E",      hl.dsp.exec_cmd(p.fileManager), "Apps: file manager (Dolphin)")
bind(mod .. " + R",      hl.dsp.exec_cmd("qs ipc call launcher toggle"), "Apps: app launcher")

-- Alt-Tab: hold Alt, Tab through recent windows on every workspace, let go to switch.
-- Hyprland owns the whole switch (key order is exact here, nothing can race);
-- quickshell/launcher/Switcher.qml only draws what it's told. The state lives only
-- while the "switcher" submap is active, so a new ALT+Tab always starts fresh.
local sw = { list = {}, sel = 1, seq = os.time() % 100000 * 1000 }   -- grows across reloads

local function addr(w)
    local a = tostring(w.address)
    if not a:match("^0x") then a = "0x" .. a end
    return a
end

local function tell(cmd)                 -- seq lets the shell drop a late message
    sw.seq = sw.seq + 1
    hl.exec_cmd("qs ipc call switcher " .. cmd:gsub("SEQ", tostring(sw.seq)))
end

local function show()
    local a = {}
    for i, w in ipairs(sw.list) do a[i] = addr(w) end
    tell("present SEQ " .. table.concat(a, ",") .. " " .. (sw.sel - 1))
end

local function step(d)
    return function()
        if hl.get_current_submap() ~= "switcher" then          -- a fresh switch
            local wins = {}
            for _, w in ipairs(hl.get_windows()) do
                if w.mapped and not w.hidden then wins[#wins + 1] = w end
            end
            local function h(w) local id = w.focus_history_id; return (id and id >= 0) and id or 1e9 end
            table.sort(wins, function(x, y) return h(x) < h(y) end)
            if #wins == 0 then return end
            sw.list = wins
            sw.sel = #wins == 1 and 1 or (d > 0 and 2 or #wins)
            hl.dispatch(hl.dsp.submap("switcher"))
        else
            sw.sel = (sw.sel - 1 + d) % #sw.list + 1
        end
        show()
    end
end

local function finish(go)
    return function()
        if hl.get_current_submap() ~= "switcher" then return end
        hl.dispatch(hl.dsp.submap("reset"))
        tell("dismiss SEQ")
        local w = sw.list[sw.sel]
        sw.list = {}
        if go and w then
            vnc.pull(w)          -- a window on the other side of VNC comes to you first
            hl.dispatch(hl.dsp.focus({ window = "address:" .. addr(w) }))
        end
    end
end

bind("ALT + Tab",         step(1),  "Windows: switch to the next recent window")
bind("ALT + SHIFT + Tab", step(-1), "Windows: switch back")
hl.define_submap("switcher", function()
    bind("ALT + Tab",         step(1),       "Switcher: next")
    bind("ALT + SHIFT + Tab", step(-1),      "Switcher: back")
    bind("ALT + Escape",      finish(false), "Switcher: cancel")
    bind("Escape",            finish(false), "Switcher: cancel")
end)

-- Letting go of Alt finishes the switch. Release binds can't do this: Hyprland only
-- fires one for a key pressed while the bind existed, and Alt was pressed before the
-- switch began. So watch the raw key instead (xkb codes: 64 left Alt, 108 right Alt;
-- state 1 pressed, 0 released).
local commit = finish(true)
if _G.__altTabKeys then pcall(function() _G.__altTabKeys:remove() end) end
_G.__altTabKeys = hl.on("input.keyboard.key", function(code, _, state)
    if state == 0 and (code == 64 or code == 108) then commit() end
end)
bind(mod .. " + space",  hl.dsp.exec_cmd("hyprctl switchxkblayout all next"), "Input: switch keyboard layout (US / Polish)")
bind(mod .. " + W",      hl.dsp.exec_cmd("qs ipc call widgets edit"), "Apps: edit desktop widgets")
bind(mod .. " + C",      hl.dsp.exec_cmd("qs ipc call calendar toggle"), "Apps: calendar and notifications")
bind(mod .. " + L",      hl.dsp.exec_cmd("qs ipc call lock lock"),       "Apps: lock the screen")
-- Notification hotkeys: the newest card with actions shows these as key chips
-- (Discord: 1 read, 2 reply, 3 mute). Super binds win over a fullscreen game.
for i = 1, 4 do
    bind(mod .. " + ALT + " .. i, hl.dsp.exec_cmd("qs ipc call notifications act " .. i), "Notifications: run action " .. i)
end
-- The LED strip (bin/light)
local LIGHT = os.getenv("HOME") .. "/dotfiles/bin/light"
bind(mod .. " + ALT + L",     hl.dsp.exec_cmd(LIGHT .. " toggle"),   "Light: LED strip on / off")
bind(mod .. " + ALT + equal", hl.dsp.exec_cmd(LIGHT .. " bright +10"), "Light: brighter", { repeating = true })
bind(mod .. " + ALT + minus", hl.dsp.exec_cmd(LIGHT .. " bright -10"), "Light: dimmer",   { repeating = true })
-- a global shortcut Quickshell listens for: no process to start, so it opens at once
bind(mod .. " + A", hl.dsp.global("quickshell:controlcenter"), "Shell: control center")
bind(mod .. " + N", hl.dsp.global("quickshell:sidepanel"), "Shell: side panel (notifications and widgets)")
bind(mod .. " + D", hl.dsp.global("quickshell:dnd"), "Notifications: Do Not Disturb on / off")
bind(mod .. " + M", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), "Media: mute mic")
local PRIV = os.getenv("HOME") .. "/dotfiles/bin/privacy"
bind(mod .. " + SHIFT + P", hl.dsp.exec_cmd(PRIV .. " status | grep -q manual && " .. PRIV .. " off manual || " .. PRIV .. " on manual"),
     "Shell: privacy mode on / off")
bind(mod .. " + ALT + R", hl.dsp.exec_cmd("qs ipc call notifications reply"),   "Notifications: type a reply")
bind(mod .. " + ALT + X", hl.dsp.exec_cmd("qs ipc call notifications dismiss"), "Notifications: dismiss the newest")
bind("Print",            hl.dsp.exec_cmd(p.screenshot),  "Apps: screenshot a region (then edit/save)")
bind("SHIFT + Print",    hl.dsp.exec_cmd(p.screenshot .. " screen"), "Apps: screenshot this monitor")
bind("CTRL + Print",     hl.dsp.exec_cmd(p.screenshot .. " all"),    "Apps: screenshot all monitors")

-- Windows
bind(mod .. " + Q", hl.dsp.window.close(),                     "Windows: close")
bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }), "Windows: toggle floating / tiled")
bind(mod .. " + F", hl.dsp.window.fullscreen(),                "Windows: fullscreen")
bind(mod .. " + P", hl.dsp.window.pseudo(),                    "Windows: pseudo-tile (keep size in tile)")
bind(mod .. " + J", hl.dsp.layout("togglesplit"),              "Windows: flip tiling split direction")

-- Focus
bind(mod .. " + left",  hl.dsp.focus({ direction = "left" }),  "Focus: window to the left")
bind(mod .. " + right", hl.dsp.focus({ direction = "right" }), "Focus: window to the right")
bind(mod .. " + up",    hl.dsp.focus({ direction = "up" }),    "Focus: window above")
bind(mod .. " + down",  hl.dsp.focus({ direction = "down" }),  "Focus: window below")

-- Workspaces (on the VNC output the same keys mean 11-20, see modules/vnc.lua)
for i = 1, 10 do
    local key = i % 10
    bind(mod .. " + " .. key,         function() hl.dispatch(hl.dsp.focus({ workspace = vnc.ws(i) })) end,       "Workspaces: go to " .. i)
    bind(mod .. " + SHIFT + " .. key, function() hl.dispatch(hl.dsp.window.move({ workspace = vnc.ws(i) })) end, "Workspaces: move window to " .. i)
end
bind(mod .. " + X", vnc.swap, "Windows: send to the other side (desk / VNC)")
bind(mod .. " + S",          hl.dsp.workspace.toggle_special("magic"),           "Workspaces: show/hide scratchpad")
bind(mod .. " + SHIFT + S",  hl.dsp.window.move({ workspace = "special:magic" }), "Workspaces: move window to scratchpad")
bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }),                 "Workspaces: next (scroll)")
bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }),                 "Workspaces: previous (scroll)")

-- Mouse move/resize
bind(mod .. " + mouse:272", hl.dsp.window.drag(),   "Mouse: drag to move window",   { mouse = true })
bind(mod .. " + mouse:273", hl.dsp.window.resize(), "Mouse: drag to resize window", { mouse = true })

-- Media / volume
local function L()  return { locked = true } end
local function LR() return { locked = true, repeating = true } end
bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), "Media: volume up",   LR())
bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      "Media: volume down", LR())
bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     "Media: mute",        L())
bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   "Media: mute mic",    L())
bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       "Media: next track",     L())
bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), "Media: play / pause",   L())
bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), "Media: play / pause",   L())
bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   "Media: previous track", L())

-- Monitor brightness over DDC/CI (bin/brightness paces the slow Samsung)
local BRI = os.getenv("HOME") .. "/dotfiles/bin/brightness"
bind("SUPER + F6", hl.dsp.exec_cmd(BRI .. " +5"), "Monitors: brightness up",   LR())
bind("SUPER + F5", hl.dsp.exec_cmd(BRI .. " -5"), "Monitors: brightness down", LR())
bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(BRI .. " +5"), "Monitors: brightness up",   LR())
bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(BRI .. " -5"), "Monitors: brightness down", LR())
