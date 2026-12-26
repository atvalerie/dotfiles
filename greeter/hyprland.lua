-- Hyprland for the login screen (greetd runs it as the `greeter` user; see
-- bin/install-greeter). Reads only the system copy in /usr/local/share/cinder:
-- the greeter can't see into your home folder. Your monitor layout, no
-- animations, then the Quickshell greeter; when it exits (logged in, the
-- session is handed to greetd) this Hyprland exits too.
local root = "/usr/local/share/cinder"
package.path = root .. "/hypr/?.lua;" .. package.path
require("modules.monitors")

hl.env("CINDER_ROOT", root)
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

hl.config({
    input = { kb_layout = "us", follow_mouse = 1, accel_profile = "flat" },
    animations = { enabled = false },
    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        force_default_wallpaper  = 0,
        background_color         = "rgb(1a110c)",
    },
})

hl.on("hyprland.start", function()
    hl.exec_cmd("quickshell -p " .. root .. "/quickshell/greeter.qml; hyprctl dispatch 'hl.dsp.exit()'")
end)
