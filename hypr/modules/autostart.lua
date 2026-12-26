-- Long-running session services.
hl.on("hyprland.start", function()
    -- Screen sharing: hand systemd this session's display first, then (re)start the
    -- portals. Started before that, the Hyprland portal can't reach the compositor,
    -- the main portal gives up on it, and every app sees no ScreenCast at all
    -- (Discord: "no usable ScreenCast portal") until the portals restart.
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE DISPLAY"
        .. " && systemctl --user restart xdg-desktop-portal-hyprland && sleep 1 && systemctl --user restart xdg-desktop-portal")
    -- compile shaders if changed, then start the shell (background, later bars)
    hl.exec_cmd(os.getenv("HOME") .. "/dotfiles/bin/build-shaders; quickshell")
    hl.exec_cmd("wl-paste --type text  --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    -- audio effects in the background (no window; open it from the launcher)
    hl.exec_cmd("easyeffects --service-mode --hide-window")
    -- lock after 10 idle minutes, screens off after 15 (hypr/hypridle.conf)
    hl.exec_cmd("hypridle")
    -- password prompt for apps that ask for root through pkexec
    hl.exec_cmd("/usr/lib/hyprpolkitagent/hyprpolkitagent")
    -- tag windows of other Linux users (red border, bar marker)
    hl.exec_cmd(os.getenv("HOME") .. "/dotfiles/bin/foreign-user")
end)
