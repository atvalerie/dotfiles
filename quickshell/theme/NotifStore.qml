pragma Singleton
// Notification history (newest first), shared by the popups and the calendar panel,
// and Do Not Disturb: while it's on, new notifications go to the history without a
// popup or a sound (critical ones still show). It lasts until switched off, across
// shell reloads ($XDG_RUNTIME_DIR/cinder/dnd), but not across a reboot.
//   qs ipc call notifications dnd true|false
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var history: []
    function clear() { [...history].forEach(n => n.dismiss()); }
    property var times: ({})           // id -> when it arrived (ms)
    property int unseen: 0             // arrived since the side panel was last open

    readonly property bool dnd: dndFile.text().trim() === "on"
    function setDnd(on) { dndFile.setText(on ? "on\n" : ""); }
    FileView {
        id: dndFile
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/cinder/dnd"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }
}
