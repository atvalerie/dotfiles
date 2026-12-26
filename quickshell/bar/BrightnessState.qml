pragma Singleton
// Monitor brightness (bin/brightness, one level through every monitor's matched curve)
// for the bar, its popup and the control center. set(v) while dragging sends at most
// every 150 ms, and the script applies the newest.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property int current: parseInt(level.text().trim()) || 0
    property int wanted: -1
    readonly property bool busy: send.running
    readonly property int shown: busy && wanted >= 0 ? wanted : current
    function set(v) { wanted = Math.round(v); if (!send.running) send.start(); }

    FileView {
        id: level
        path: Quickshell.env("HOME") + "/.cache/brightness/level"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
    }
    Process { id: cmd }
    Timer {
        id: send
        interval: 150
        onTriggered: {
            cmd.command = [Quickshell.env("HOME") + "/dotfiles/bin/brightness", String(root.wanted)];
            cmd.running = true;
        }
    }
}
