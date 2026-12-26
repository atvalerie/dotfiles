pragma Singleton
// Which bar popup is open, and on which screen. toggle("calendar", screen).
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property string open: ""
    property var screen: null
    property real at: -1        // x (screen coords) the popup centres under, -1 for its default
    property real closedAt: 0
    // while true, popups ignore clicks outside (a screenshot selection is "outside")
    property bool hold: false
    // set by `qs ipc call popups snapshot <name> <file>`: the popup saves itself there
    property string shot: ""
    // where the open popup is on its screen (x, y, width, height), so notifications
    // can step aside; empty while none is open
    property rect panel: Qt.rect(0, 0, 0, 0)
    // a page for the control center to open on (the side panel's live cards set it)
    property string page: ""
    function toggle(name, scr, x) {
        // a click on the opener also counts as "outside" and closes it first: don't reopen
        if (open === "" && Date.now() - closedAt < 250) return;
        if (open === name && screen === scr) { close(); return; }
        screen = scr;
        at = x ?? -1;
        open = name;
    }
    function close() {
        if (open === "") return;
        open = "";
        closedAt = Date.now();
    }

    IpcHandler {
        target: "popups"
        function hold(on: bool): void { root.hold = on; }
        function close(): void { root.close(); }
        // open a popup on the first screen (right side) and render it to a PNG
        function snapshot(name: string, file: string): void {
            root.close(); root.closedAt = 0;
            root.shot = file;
            root.toggle(name, Quickshell.screens[0], -1);
        }
    }
}
