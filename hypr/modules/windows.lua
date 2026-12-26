-- Floating by default; toggle a window into the tiling layout when wanted.
hl.window_rule({
    name  = "float-by-default",
    match = { class = ".*" },
    float  = true,
    center = true,
})

hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    -- Fix some dragging issues with XWayland
    name  = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})

-- Frosted launcher / menus (fuzzel uses the "launcher" layer namespace)
hl.layer_rule({
    name  = "blur-launcher",
    match = { namespace = "^launcher$" },
    blur  = true,
    ignore_alpha = 0.1,
})

-- Frosted glass behind the Quickshell bar
hl.layer_rule({
    name  = "blur-bar",
    match = { namespace = "^qs-bar$" },
    blur  = true,
    ignore_alpha = 0.1,
})

-- Games: show frames immediately (screen tearing) for the lowest input lag.
-- Only applies while the game is fullscreen. Gamescope wraps CS2 here.
hl.window_rule({
    name      = "games-tearing",
    match     = { class = "^(gamescope|cs2|steam_app_.*)$" },
    immediate = true,
})

-- Frosted glass behind desktop widget cards
hl.layer_rule({
    name  = "blur-widgets",
    match = { namespace = "^qs-widget$" },
    blur  = true,
    ignore_alpha = 0.1,
})

hl.layer_rule({
    name  = "blur-notifications",
    match = { namespace = "^qs-notif$" },
    blur  = true,
    ignore_alpha = 0.1,
})

hl.layer_rule({
    name  = "blur-sidepanel",
    match = { namespace = "^qs-sidepanel$" },
    blur  = true,
    ignore_alpha = 0.1,
})

hl.layer_rule({
    name  = "blur-toasts",
    match = { namespace = "^qs-toast$" },
    blur  = true,
    ignore_alpha = 0.1,
})

hl.layer_rule({
    name  = "blur-popups",
    match = { namespace = "^qs-popup$" },
    blur  = true,
    ignore_alpha = 0.1,
})

hl.layer_rule({
    name  = "blur-launcher",
    match = { namespace = "^qs-launcher$" },
    blur  = true,
    ignore_alpha = 0.1,
})

hl.layer_rule({
    name  = "blur-switcher",
    match = { namespace = "^qs-switcher$" },
    blur  = true,
    ignore_alpha = 0.1,
})

-- Capture overlay: up at once, no fade (it shows the frozen screen)
hl.layer_rule({
    name    = "capture-overlay",
    match   = { namespace = "^qs-capture$" },
    no_anim = true,
})

-- Capture thumbnails in the corner
hl.layer_rule({
    name  = "blur-shot",
    match = { namespace = "^qs-shot$" },
    blur  = true,
    ignore_alpha = 0.1,
})

hl.window_rule({
    -- a fullscreen game or video counts as activity, so hypridle doesn't lock or
    -- blank the screens while you play with a controller or just watch
    name  = "fullscreen-keeps-awake",
    match = { fullscreen = true },
    idle_inhibit = "fullscreen",
})
