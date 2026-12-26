// Now playing: a small cover (click: play / pause, dimmed with a play sign while paused;
// a plain icon when there's no cover), the song, and the artist dimmed after a hyphen.
// Clicking the text opens the media popup. Scroll for
// next / previous. Hidden when idle.
import QtQuick
import Quickshell
import qs.theme

Item {
    id: root
    required property var screen
    readonly property var player: MediaState.player
    property real room: 500                 // the most it may take; the song gets what the artist leaves
    visible: MediaState.hasTrack
    implicitWidth: row.implicitWidth
    implicitHeight: Style.barHeight

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        Glyph {                                       // play / pause, when there's no cover
            visible: art.status !== Image.Ready
            text: root.player?.isPlaying ? "\u{F03E4}" : "\u{F040A}"
            color: Theme.c.accent
            anchors.verticalCenter: parent.verticalCenter
            MouseArea {
                anchors { fill: parent; margins: -4 }
                cursorShape: Qt.PointingHandCursor
                onClicked: root.player?.togglePlaying()
            }
        }
        Item {                                        // the song, then the artist dimmed
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: track.implicitWidth
            implicitHeight: Style.barHeight
            MouseArea {                               // under the cover's own button
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Popup.toggle("media", root.screen, root.mapToItem(null, root.width / 2, 0).x)
            }
            Row {
                id: track
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Rectangle {                           // the cover is the play / pause button:
                    visible: art.status === Image.Ready   // dimmed with a play sign while paused
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16; height: 16
                    color: Theme.c.overlay
                    Image {
                        id: art
                        anchors.fill: parent
                        source: root.player?.trackArtUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize { width: 32; height: 32 }
                        opacity: root.player?.isPlaying ? 1 : 0.35
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                    }
                    InkGlyph {
                        anchors.centerIn: parent
                        visible: !(root.player?.isPlaying ?? false)
                        text: "\u{F040A}"
                        size: 12
                        color: Theme.c.text
                    }
                    MouseArea {
                        anchors { fill: parent; margins: -3 }
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.player?.togglePlaying()
                    }
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    id: song
                    width: Math.max(0, Math.min(implicitWidth, root.room - 22 - artist.width - track.spacing * 2))
                    text: root.player?.trackTitle ?? ""
                    textFormat: Text.PlainText
                    color: Theme.c.text
                }
                Label {
                    id: artist
                    visible: text !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: visible ? Math.min(implicitWidth, 200) : 0
                    text: root.player?.trackArtist ? "-  " + root.player.trackArtist : ""
                    textFormat: Text.PlainText
                    color: Theme.c.textDim
                }
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: w => w.angleDelta.y < 0 ? root.player?.next() : root.player?.previous()
    }
}
