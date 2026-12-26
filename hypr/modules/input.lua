hl.config({
    input = {
        -- US and Polish (pl is the "programmer" one: US keys, AltGr+a gives ą).
        -- Super+Space switches (binds.lua), the bar shows EN or PL (bar/Layout.qml).
        kb_layout    = "us,pl",
        follow_mouse = 1,
        sensitivity  = 0,
        -- no mouse acceleration, on every device: a flat libinput profile is 1:1.
        -- (Not force_no_accel: it skips libinput and drops sub-pixel motion, so
        -- slow diagonal moves snap along one axis at a time.)
        accel_profile = "flat",
    },
})
