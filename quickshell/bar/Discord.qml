// Discord in the bar, only while there's something to show:
//   in voice: mic (click: mute)   headphones (click: deafen)   channel   ping
//   streaming: screen icon and how many are watching
//   unread DMs: the Discord glyph and the count
// Clicking the channel or the count opens the Discord popup.
import QtQuick
import Quickshell
import qs.theme

Row {
    id: root
    required property var screen
    readonly property var d: DiscordState
    visible: d.online && (d.voice !== null || d.unread > 0)
    spacing: 12
    rightPadding: 10

    function popup() { Popup.toggle("discord", root.screen, root.mapToItem(null, root.width / 2, 0).x); }

    function pingColor(ms) {
        return ms <= 0 ? Theme.c.textMute : ms < 80 ? Theme.c.success : ms < 160 ? Theme.c.warn : Theme.c.error;
    }

    // ---- voice
    Row {
        visible: root.d.voice !== null
        spacing: 10
        anchors.verticalCenter: parent.verticalCenter

        Btn {
            glyph: root.d.muted || root.d.deafened ? "\u{F036D}" : "\u{F036C}"
            tint: root.d.muted || root.d.deafened ? Theme.c.error : Theme.c.textDim
            onClicked: root.d.send("mute")
        }
        Btn {
            glyph: root.d.deafened ? "\u{F07CE}" : "\u{F02CB}"
            tint: root.d.deafened ? Theme.c.error : Theme.c.textDim
            onClicked: root.d.send("deafen")
        }
        Item {
            implicitWidth: chan.implicitWidth
            implicitHeight: Style.barHeight
            Row {
                id: chan
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 180)
                    text: root.d.voice?.channel ?? ""
                    textFormat: Text.PlainText
                    color: Theme.c.text
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (root.d.voice?.ping ?? 0) > 0 ? root.d.voice.ping + "ms" : ""
                    color: root.pingColor(root.d.voice?.ping ?? 0)
                    font.pointSize: Style.fontSize - 1
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.popup()
            }
        }
        Btn {
            visible: root.d.stream !== null
            glyph: "\u{F1483}"
            tint: Theme.c.accent
            label: String(root.d.stream?.viewers ?? 0)
            onClicked: root.popup()
        }
    }

    // ---- unread DMs
    Btn {
        visible: root.d.unread > 0
        anchors.verticalCenter: parent.verticalCenter
        glyph: "\u{F0369}"
        tint: Theme.c.accent
        label: String(root.d.unread)
        onClicked: root.popup()
    }

    component Btn: Item {
        id: b
        property string glyph
        property string label: ""
        property color tint: Theme.c.textDim
        signal clicked()
        implicitWidth: r.implicitWidth
        implicitHeight: Style.barHeight
        Row {
            id: r
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            Glyph { anchors.verticalCenter: parent.verticalCenter; text: b.glyph; color: b.tint }
            Label {
                visible: b.label !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: b.label
                color: b.tint
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: b.clicked()
        }
    }
}
