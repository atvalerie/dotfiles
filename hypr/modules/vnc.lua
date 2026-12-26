-- Remote desktop: a headless output just for VNC (bin/vnc creates and removes it).
-- wayvnc only resizes outputs named HEADLESS-*, so the client window sets its size.
-- It has its own workspaces, 11-20. While the VNC output is focused, SUPER+1..0 mean
-- 11..20, so the same keys work at the desk and remotely.
--
-- Windows cross over in two ways:
--   SUPER+X     send the focused window to the other side (desk <-> VNC)
--   Alt-Tab     picking a window on the other side pulls it to where you are
-- A window sent to VNC remembers its desk workspace and goes back there.
-- bin/vnc calls M.home_all() through `hyprctl dispatch` when a session closes.
local M = {}

M.output = "HEADLESS-VNC"
M.base   = 10                 -- VNC workspace = desk workspace + base
-- where windows go when their old workspace is gone: the largest real monitor
-- (the shell's "mainMonitor" setting is for the shell, this follows the same default)
function M.desk()
    local best
    for _, m in ipairs(hl.get_monitors() or {}) do
        if m.name ~= M.output and (not best or m.width * m.height > best.width * best.height) then best = m end
    end
    return best and best.name or ""
end

-- Far from the real monitors so the local cursor can never wander onto it. bin/vnc sets
-- the size (place) before it creates the output. wayvnc runs with resizing off: a client
-- resize goes through wlr-output-management, which drops the output at 0,0 on top of
-- DP-1, and Hyprland then ignores every rule and change for it.
function M.place(mode)
    local m = hl.get_monitor(M.output)
    mode = mode or (m and (m.width .. "x" .. m.height)) or "1920x1080"
    hl.monitor({ output = M.output, mode = mode .. "@60", position = "20000x0", scale = 1 })
end
M.place()
if _G.__vncLayout then pcall(function() _G.__vncLayout:remove() end); _G.__vncLayout = nil end
for i = 1, 10 do
    hl.workspace_rule({ workspace = tostring(M.base + i), monitor = M.output, default = (i == 1) })
end

-- window address -> desk workspace it came from. _G survives config reloads.
_G.__vncOrigin = _G.__vncOrigin or {}
local origin = _G.__vncOrigin

local function addr(w)
    local a = tostring(w.address)
    if not a:match("^0x") then a = "0x" .. a end
    return a
end

function M.exists() return hl.get_monitor(M.output) ~= nil end

function M.is_vnc(mon) return mon ~= nil and mon.name == M.output end

function M.on_vnc() return M.is_vnc(hl.get_active_monitor()) end

-- the workspace number SUPER+i means right now
function M.ws(i) return M.on_vnc() and (M.base + i) or i end

local function shown_on(name, fallback)
    local m = hl.get_monitor(name)
    local ws = m and m.active_workspace
    return (ws and ws.id) or fallback
end

local function send(w, ws)
    hl.dispatch(hl.dsp.window.move({ workspace = ws, follow = false, window = "address:" .. addr(w) }))
end

local function to_vnc(w)
    if w.workspace and not w.workspace.special then origin[addr(w)] = w.workspace.id end
    send(w, shown_on(M.output, M.base + 1))
end

local function to_desk(w)
    local a = addr(w)
    local back = origin[a]
    origin[a] = nil
    if not back or back > M.base then back = shown_on(M.desk(), 1) end
    send(w, back)
end

local function crosses(w)
    return w and w.workspace and not w.workspace.special and M.exists()
end

-- SUPER+X
function M.swap()
    local w = hl.get_active_window()
    if not crosses(w) then return end
    if M.is_vnc(w.monitor) then to_desk(w) else to_vnc(w) end
end

-- Alt-Tab: make the picked window reachable from the side you're on
function M.pull(w)
    if not crosses(w) then return end
    local here, there = M.on_vnc(), M.is_vnc(w.monitor)
    if here and not there then to_vnc(w)
    elseif there and not here then to_desk(w) end
end

-- session closing: every window on VNC goes back to the desk
function M.home_all()
    if not M.exists() then return end
    for _, w in ipairs(hl.get_windows()) do
        if M.is_vnc(w.monitor) and w.workspace and not w.workspace.special then to_desk(w) end
    end
end

_G.cinder_vnc = M
return M
