// Media view, for the popup under the now-playing widget:
//   cover art, title, artist, album
//   seek bar with times (drag or click to seek, when the player allows it)
//   shuffle   previous   play / pause   next   repeat
//   player switch, when more than one player is around
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.theme

Item {
    id: root
    property bool want: true               // shown right now (live meters run only then)
    height: childrenRect.height
    readonly property var p: MediaState.player

    // MPRIS doesn't push the position while playing; ask for it while we're showing it
    Timer {
        interval: 500; repeat: true
        running: root.want && (root.p?.isPlaying ?? false)
        onTriggered: root.p.positionChanged()
    }

    Column {
        width: parent.width
        spacing: 14

        // ---- track
        Row {
            width: parent.width
            spacing: 14
            Rectangle {
                width: 92; height: 92
                color: Theme.c.overlay
                Image {
                    id: art
                    anchors.fill: parent
                    source: root.p?.trackArtUrl ?? ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize { width: 184; height: 184 }
                }
                PopupGlyph {
                    anchors.centerIn: parent
                    visible: art.status !== Image.Ready
                    text: "\u{F0387}"
                    font.pixelSize: 32
                    color: Theme.c.textMute
                }
            }
            Column {
                width: parent.width - 92 - parent.spacing
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                PopupText {
                    width: parent.width
                    text: root.p?.trackTitle ?? ""
                    size: 16; weight: 600
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                }
                PopupText {
                    width: parent.width
                    visible: text !== ""
                    text: root.p?.trackArtist ?? ""
                    color: Theme.c.textDim
                }
                PopupText {
                    width: parent.width
                    visible: text !== ""
                    text: root.p?.trackAlbum ?? ""
                    size: 12
                    color: Theme.c.textMute
                }
            }
        }

        // ---- seek
        Column {
            width: parent.width
            spacing: 4
            visible: (root.p?.lengthSupported ?? false) && (root.p?.length ?? 0) > 0
            Slider {
                id: seek
                width: parent.width
                enabled: root.p?.canSeek ?? false
                // while dragging, follow the hand instead of the (lagging) player
                property real dragged: -1
                value: active && dragged >= 0 ? dragged : (root.p?.position ?? 0) / Math.max(1, root.p?.length ?? 1)
                step: 5 / Math.max(1, root.p?.length ?? 1)
                onMoved: v => { dragged = v; if (root.p) root.p.position = v * root.p.length; }
                onActiveChanged: if (!active) dragged = -1
            }
            Item {
                width: parent.width; height: 16
                PopupText { text: MediaState.time(root.p?.position ?? 0); size: 12; color: Theme.c.textMute }
                PopupText { anchors.right: parent.right; text: MediaState.time(root.p?.length ?? 0); size: 12; color: Theme.c.textMute }
            }
        }

        // ---- controls
        Row {
            width: parent.width
            spacing: 6
            PopupButton {
                fill: true
                enabled: root.p?.shuffleSupported ?? false
                glyph: "\u{F049F}"
                on: root.p?.shuffle ?? false
                onClicked: root.p.shuffle = !root.p.shuffle
            }
            PopupButton {
                fill: true
                enabled: root.p?.canGoPrevious ?? false
                glyph: "\u{F04AE}"
                onClicked: root.p.previous()
            }
            PopupButton {
                fill: true
                enabled: root.p?.canTogglePlaying ?? false
                glyph: root.p?.isPlaying ? "\u{F03E4}" : "\u{F040A}"
                glyphSize: 18
                on: true
                onClicked: root.p.togglePlaying()
            }
            PopupButton {
                fill: true
                enabled: root.p?.canGoNext ?? false
                glyph: "\u{F04AD}"
                onClicked: root.p.next()
            }
            PopupButton {
                fill: true
                enabled: root.p?.loopSupported ?? false
                readonly property int loop: root.p?.loopState ?? MprisLoopState.None
                glyph: loop === MprisLoopState.Track ? "\u{F0458}" : loop === MprisLoopState.Playlist ? "\u{F0456}" : "\u{F0457}"
                on: loop !== MprisLoopState.None
                // none, then the whole list, then this track
                onClicked: root.p.loopState = loop === MprisLoopState.None ? MprisLoopState.Playlist
                                            : loop === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
            }
        }

        // ---- players
        Flow {
            width: parent.width
            spacing: 6
            visible: MediaState.players.length > 1
            Repeater {
                model: MediaState.players
                PopupButton {
                    required property var modelData
                    glyph: modelData.isPlaying ? "\u{F040A}" : "\u{F03E4}"
                    glyphSize: 13
                    label: modelData.identity || modelData.dbusName
                    on: modelData === MediaState.player
                    onClicked: MediaState.chosen = modelData.dbusName
                }
            }
        }
    }
}
