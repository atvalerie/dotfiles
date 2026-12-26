pragma Singleton
// Desktop entry lookup for a window class, binary or app name: Quickshell's heuristic
// first, then initials for games Steam names in full ("cs2" -> "Counter-Strike 2").
import QtQuick
import Quickshell

Singleton {
    function initials(name) {
        return (name.match(/[A-Za-z]+|[0-9]+/g) ?? []).map(w => /^[0-9]/.test(w) ? w : w[0]).join("").toLowerCase();
    }
    function entry(id) {
        if (!id) return null;
        const e = DesktopEntries.heuristicLookup(id);
        if (e) return e;
        const key = id.toLowerCase();
        return DesktopEntries.applications.values.find(a => initials(a.name) === key) ?? null;
    }
    function name(id, fallback) { return entry(id)?.name || fallback || id; }
    function icon(id) { return entry(id)?.icon || (id ?? "").toLowerCase(); }
}
