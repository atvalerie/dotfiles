-- Floating windows that come out bigger than their monitor get shrunk to fit and centred.
-- Apps remember their size (a browser last used on the 2560x1440 DP-2 reopens at that
-- size on DP-1 or the VNC output), and with floating by default they spill off screen.
-- Runs when a window opens (again shortly after, since browsers size themselves late)
-- and when it lands on another workspace (SUPER+SHIFT+n, SUPER+X, Alt-Tab pulls).
local MARGIN = 0.95                    -- at most this much of the usable area

local function fit(w)
    if not w or not w.mapped or not w.floating then return end
    if w.fullscreen and w.fullscreen ~= 0 then return end
    local m = w.monitor
    if not m then return end
    local r = m.reserved or {}
    local aw = (m.width  - (r.left or 0) - (r.right or 0)) * MARGIN
    local ah = (m.height - (r.top or 0) - (r.bottom or 0)) * MARGIN
    local sw, sh = w.size.x, w.size.y
    if sw <= aw and sh <= ah then return end
    local sel = "address:" .. (tostring(w.address):match("^0x") and w.address or "0x" .. w.address)
    hl.dispatch(hl.dsp.window.resize({ x = math.floor(math.min(sw, aw)), y = math.floor(math.min(sh, ah)), window = sel }))
    hl.dispatch(hl.dsp.window.center({ window = sel }))
end

local function soon(w)
    if not w then return end
    local addr = w.address
    fit(w)
    hl.timer(function() fit(hl.get_window("address:" .. (tostring(addr):match("^0x") and addr or "0x" .. addr))) end,
             { timeout = 250, type = "oneshot" })
end

for _, key in ipairs({ "__fitOpen", "__fitMove" }) do
    if _G[key] then pcall(function() _G[key]:remove() end) end
end
_G.__fitOpen = hl.on("window.open", soon)
_G.__fitMove = hl.on("window.move_to_workspace", soon)
