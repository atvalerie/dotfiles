// Live card: the VNC session, and who is connected.
// Shared by the control center and the side panel; clicked() is the caller's.
import QtQuick
import qs.theme
import qs.bar

Tile {
    readonly property var v: VncState
    Square { id: vsq; anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
             glyph: "\u{F0379}"
             fill: v.connected ? Theme.c.accent : Qt.alpha(Theme.c.text, 0.08)
             ink: v.connected ? Theme.c.bg : Theme.c.text }
    Column {
        anchors { left: vsq.right; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        Head { width: parent.width; text: "Remote Desktop" }
        Detail { width: parent.width; text: v.connected ? v.clients.map(c => c.address).join(", ") : "Open, nobody connected" }
    }
}
