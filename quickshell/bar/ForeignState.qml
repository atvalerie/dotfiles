pragma Singleton
// Windows of another Linux user, from bin/foreign-user: $XDG_RUNTIME_DIR/cinder-foreign/state.json
// maps window address ("0x...") to the owner's name. No file means none.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    readonly property var map: {
        const t = file.text().trim();
        if (!t) return ({});
        try { return JSON.parse(t); } catch (e) { return ({}); }
    }
    // owner of a Hyprland window address (with or without 0x), or "" for our own
    function owner(address) {
        if (!address) return "";
        const a = String(address);
        return map[a.startsWith("0x") ? a : "0x" + a] ?? "";
    }

    FileView {
        id: file
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/cinder-foreign/state.json"
        printErrors: false
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }
}
