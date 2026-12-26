// Now playing. Cover art sits tinted into the palette and wakes up to its
// real colours on hover (like macOS desktop widgets).
//   sizes: s art (click: play/pause)   m art + details   l big art on top
//   styles: card   bare   art (art fills the widget, text over a fade)
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.theme
import qs.bar
import qs.background

Item {
    id: root
    property string size: "m"
    property bool active: true
    property string style: "card"
    property string align: "right"
    property bool hovered: false
    readonly property bool fill: style === "art"

    readonly property var players: Mpris.players.values
    readonly property var player: players.find(p => p.isPlaying) ?? players[0] ?? null
    readonly property bool has: player !== null && (player.trackTitle ?? "") !== ""
    readonly property real progress: player && player.length > 0 ? Math.min(1, player.position / player.length) : 0
    property real tint: hovered ? 0 : 1
    Behavior on tint { NumberAnimation { duration: 450; easing.type: Easing.OutQuad } }

    Timer {                                     // MPRIS position only updates when asked
        interval: 1000; repeat: true
        running: root.active && (root.player?.isPlaying ?? false)
        onTriggered: root.player.positionChanged()
    }
    function fmt(s) {
        s = Math.max(0, Math.floor(s));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    Column {
        visible: !root.has
        anchors.centerIn: parent
        spacing: 6
        Glyph { anchors.horizontalCenter: parent.horizontalCenter; text: "󰝚"; font.pointSize: 22; color: WStyle.mute }
        WText { anchors.horizontalCenter: parent.horizontalCenter; text: "Nothing playing"; role: "small" }
    }

    Item {
        visible: root.has
        anchors.fill: parent

        Item {
            id: artBox
            width: root.fill || root.size !== "m" ? parent.width : parent.height
            height: root.fill ? parent.height : root.size === "l" ? parent.height - info.height - 14 : width
            Rectangle { anchors.fill: parent; color: Theme.c.overlay }
            Glyph { anchors.centerIn: parent; text: "󰝚"; font.pointSize: 28; color: WStyle.mute; visible: art.status !== Image.Ready }
            TintedImage {
                id: art
                anchors.fill: parent
                source: root.player?.trackArtUrl ?? ""
                amount: root.tint
                // painted with the sky's current colours (follows the time of day): its hue,
                // but highlights kept light and shadows kept dark so the art stays readable
                shadow: Qt.hsla(Sky.c1.hslHue, Sky.c1.hslSaturation, Math.min(0.08, Sky.c1.hslLightness), 1)
                light: Qt.hsla(Sky.c3.hslHue, Math.min(0.75, Sky.c3.hslSaturation), Math.max(0.74, Sky.c3.hslLightness), 1)
            }
            Rectangle {                                         // s: play/pause on hover
                anchors.fill: parent
                visible: root.size === "s" && root.hovered
                color: Qt.alpha(Theme.c.bg, 0.5)
                Glyph { anchors.centerIn: parent; font.pointSize: 26; color: Theme.c.text
                        text: root.player?.isPlaying ? "󰏤" : "󰐊" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.player?.togglePlaying() }
            }
        }

        Rectangle {                                             // art style: fade under the text
            visible: root.fill && root.size !== "s"
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: info.height + 56
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(Theme.c.bg, 0) }
                GradientStop { position: 0.5; color: Qt.alpha(Theme.c.bg, 0.8) }
                GradientStop { position: 1; color: Qt.alpha(Theme.c.bg, 0.94) }
            }
        }

        Item {
            id: info
            visible: root.size !== "s"
            x: root.fill ? WStyle.pad : root.size === "m" ? artBox.width + 16 : 0
            width: root.fill ? parent.width - 2 * WStyle.pad : parent.width - x
            height: root.size === "m" && !root.fill ? parent.height : 136
            y: root.fill ? parent.height - height - 12 : root.size === "m" ? 0 : parent.height - height

            WText {
                id: title
                width: parent.width; role: "title"
                wrapMode: Text.WordWrap; maximumLineCount: 2
                text: root.player?.trackTitle ?? ""
            }
            WText {
                anchors { top: title.bottom; topMargin: 2 }
                width: parent.width; role: "body"
                text: root.player?.trackArtist ?? ""
            }

            Column {
                anchors.bottom: parent.bottom
                width: parent.width
                spacing: 6
                Item {                                          // progress
                    width: parent.width; height: 10
                    visible: (root.player?.lengthSupported ?? false) && root.player.length > 0
                    Rectangle { y: 4; width: parent.width; height: 2; color: Qt.alpha(Theme.c.text, 0.15) }
                    Rectangle { y: 4; width: parent.width * root.progress; height: 2
                                color: root.hovered ? Theme.c.accent : Theme.c.text }
                    MouseArea {
                        anchors.fill: parent
                        enabled: root.player?.canSeek ?? false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: m => root.player.position = root.player.length * m.x / width
                    }
                }
                Item {
                    width: parent.width; height: 26
                    WText { anchors.verticalCenter: parent.verticalCenter; role: "small"; text: root.fmt(root.player?.position ?? 0) }
                    Row {
                        anchors.centerIn: parent
                        spacing: 20
                        Repeater {
                            model: [
                                { g: "󰒮", f: () => root.player.previous(), ok: () => root.player?.canGoPrevious },
                                { g: root.player?.isPlaying ? "󰏤" : "󰐊", f: () => root.player.togglePlaying(), ok: () => true },
                                { g: "󰒭", f: () => root.player.next(), ok: () => root.player?.canGoNext },
                            ]
                            Glyph {
                                required property var modelData
                                text: modelData.g
                                font.pointSize: 15
                                color: ctl.containsMouse ? Theme.c.accent : Theme.c.text
                                opacity: modelData.ok() ? 1 : 0.35
                                MouseArea {
                                    id: ctl
                                    anchors.fill: parent; anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: parent.modelData.f()
                                }
                            }
                        }
                    }
                    WText { anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            role: "small"
                            text: root.fmt(root.player?.length ?? 0) }
                }
            }
        }
    }
}
