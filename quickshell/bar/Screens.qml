pragma Singleton
// Per-monitor state shared by the bar and the desktop widgets.
import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    function monitor(screen) { return Hyprland.monitorFor(screen); }
    function workspace(screen) { return monitor(screen)?.activeWorkspace ?? null; }
    function windows(screen) { return workspace(screen)?.toplevels?.values ?? []; }

    // "blend": empty workspace   "glass": windows, none at the top   "solid": one touches the bar
    function mode(screen) {
        const ws = windows(screen);
        if (ws.length === 0) return "blend";
        const top = screen.y + Style.barHeight + 4;
        for (const w of ws) {
            const at = w.lastIpcObject?.at;
            if (at && at[1] <= top) return "solid";
        }
        return "glass";
    }

    // fraction (0..1) of the rect (global px) covered by this screen's windows.
    // Overlaps are summed (two windows over the same spot can overcount: fine).
    function coverage(screen, x, y, w, h) {
        let area = 0;
        for (const win of windows(screen)) {
            const o = win.lastIpcObject;
            if (!o?.at || !o?.size) continue;
            const wx = o.at[0], wy = o.at[1], ww = o.size[0], wh = o.size[1];
            const ix = Math.max(0, Math.min(x + w, wx + ww) - Math.max(x, wx));
            const iy = Math.max(0, Math.min(y + h, wy + wh) - Math.max(y, wy));
            area += ix * iy;
        }
        return Math.min(1, area / Math.max(1, w * h));
    }

    // the focused window, only if it is on the workspace this screen shows
    function focusedWindow(screen) {
        const w = Hyprland.activeToplevel;
        const ws = workspace(screen);
        return w && ws && w.workspace?.id === ws.id ? w : null;
    }
}
