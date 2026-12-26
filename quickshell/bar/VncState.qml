pragma Singleton
// The VNC session (bin/vnc), from the watcher's $XDG_RUNTIME_DIR/cinder-vnc/state.json.
// No file means no session. Read every 3 s (the watcher rewrites it as often).
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property string bin: Quickshell.env("HOME") + "/dotfiles/bin/vnc"
    readonly property var state: {
        const t = file.text().trim();
        if (!t) return null;
        try { return JSON.parse(t); } catch (e) { return null; }
    }
    readonly property bool active: state !== null
    readonly property var clients: state?.clients ?? []
    readonly property var gate: state?.gate ?? []
    readonly property bool connected: clients.length > 0

    FileView {
        id: file
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/cinder-vnc/state.json"
        printErrors: false
    }
    Timer { interval: 3000; running: true; repeat: true; onTriggered: file.reload() }

    Process { id: cmd; onExited: file.reload() }
    function run(what) { cmd.command = [root.bin, what]; cmd.running = true; }
}
