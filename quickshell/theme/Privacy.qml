pragma Singleton
// Privacy mode: on while anything might show the screen to other people (a VNC
// client is connected, later a Discord stream). Private things hide while it's on:
// notification bodies and images, the fastfetch logo.
//
// bin/privacy keeps the reasons, one per line, in $XDG_RUNTIME_DIR/cinder/privacy
// and pokes `qs ipc call privacy reload`, so a shell restart picks the state up too.
//   qs ipc call privacy status
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property string path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/cinder/privacy"
    readonly property var reasons: file.text().split("\n").map(l => l.trim()).filter(l => l !== "")
    readonly property bool active: reasons.length > 0

    FileView {
        id: file
        path: root.path
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    IpcHandler {
        target: "privacy"
        function reload(): void { file.reload(); }
        function status(): string { return root.active ? "on: " + root.reasons.join(", ") : "off"; }
    }
}
