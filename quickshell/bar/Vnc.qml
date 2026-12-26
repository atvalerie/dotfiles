// VNC in the bar, only while a session runs (bin/vnc): who's connected, or "waiting".
// Click: the VNC popup (details, disconnect, end session).
import QtQuick
import Quickshell
import qs.theme

Item {
    id: root
    required property var screen
    readonly property var v: VncState
    visible: v.active
    implicitWidth: r.implicitWidth + 10
    implicitHeight: Style.barHeight
    readonly property color tint: v.connected ? Theme.c.accent : Theme.c.textMute

    Row {
        id: r
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        Glyph { anchors.verticalCenter: parent.verticalCenter; text: "\u{F0379}"; color: root.tint }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: root.v.connected ? root.v.clients[0].address : "waiting"
            color: root.tint
        }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Popup.toggle("vnc", root.screen, root.mapToItem(null, root.width / 2, 0).x)
    }
}
