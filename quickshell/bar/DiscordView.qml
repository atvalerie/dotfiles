// Discord view, for the popup under the bar's Discord widget:
//   voice   channel, ping, who's in it (speaking edge, muted / deafened / live / camera)
//           mute, deafen, camera, stop stream, open, disconnect
//   stream  how many are watching, and who
//   unread  DMs with unread messages, newest first; click one to open it in Discord
import QtQuick
import Quickshell
import qs.theme

Item {
    id: root
    property bool want: true
    readonly property var d: DiscordState
    height: body.implicitHeight

    function pingColor(ms) {
        return ms <= 0 ? Theme.c.textMute : ms < 80 ? Theme.c.success : ms < 160 ? Theme.c.warn : Theme.c.error;
    }

    Column {
        id: body
        width: parent.width
        spacing: 18

        // ------------------------------------------------ voice
        Column {
            visible: root.d.voice !== null
            width: parent.width
            spacing: 10

            Item {
                width: parent.width; height: 24
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    T { text: root.d.voice?.channel ?? ""; size: 15; weight: 600
                        width: Math.min(implicitWidth, 150); elide: Text.ElideRight }
                    T { text: root.d.voice?.guild ?? ""; size: 12; color: Theme.c.textMute
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, 70); elide: Text.ElideRight }
                }
                T {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: (root.d.voice?.ping ?? 0) > 0 ? root.d.voice.ping + " ms" : "connecting"
                    size: 13
                    color: root.pingColor(root.d.voice?.ping ?? 0)
                }
            }

            Repeater {
                model: root.d.voice?.members ?? []
                Item {
                    required property var modelData
                    width: body.width; height: 28
                    Rectangle {                     // avatar, green edge while speaking
                        id: av
                        width: 28; height: 28
                        color: Theme.c.overlay
                        Image {
                            anchors { fill: parent; margins: 2 }
                            source: modelData.avatar
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        border.width: 2
                        border.color: modelData.speaking ? Theme.c.success : "transparent"
                    }
                    T {
                        anchors { left: av.right; leftMargin: 10; verticalCenter: parent.verticalCenter
                                  right: icons.left; rightMargin: 8 }
                        text: modelData.name
                        elide: Text.ElideRight
                        color: modelData.speaking ? Theme.c.text : Theme.c.textDim
                    }
                    Row {
                        id: icons
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 8
                        G { visible: modelData.streaming; text: "\u{F1483}"; color: Theme.c.accent }
                        G { visible: modelData.video; text: "\u{F0567}"; color: Theme.c.accent }
                        G { visible: modelData.mute && !modelData.deaf; text: "\u{F036D}"; color: Theme.c.error }
                        G { visible: modelData.deaf; text: "\u{F07CE}"; color: Theme.c.error }
                    }
                }
            }

            Row {                                   // controls, sharing the full width
                width: parent.width
                spacing: 6
                topPadding: 4
                Ctl { glyph: root.d.muted ? "\u{F036D}" : "\u{F036C}"; on: root.d.muted
                      tip: "Mute"; onClicked: root.d.send("mute") }
                Ctl { glyph: root.d.deafened ? "\u{F07CE}" : "\u{F02CB}"; on: root.d.deafened
                      tip: "Deafen"; onClicked: root.d.send("deafen") }
                Ctl { glyph: root.d.me?.video ? "\u{F0567}" : "\u{F0568}"; on: root.d.me?.video ?? false
                      onColor: Theme.c.accent; tip: "Camera"; onClicked: root.d.send("video") }
                Ctl { glyph: "\u{F1483}"; on: root.d.stream !== null; onColor: Theme.c.accent
                      tip: root.d.stream ? "Stop stream" : "Share screen"
                      onClicked: {
                          if (root.d.stream) { root.d.send("stopStream"); return; }
                          root.d.send("startStream"); root.d.open(); Popup.close();
                      } }
                Ctl { glyph: "\u{F03F5}"; on: true; onColor: Theme.c.error; tip: "Disconnect"
                      onClicked: root.d.send("disconnect") }
            }
        }

        // ------------------------------------------------ stream
        Column {
            visible: root.d.stream !== null
            width: parent.width
            spacing: 4
            T {
                text: {
                    const n = root.d.stream?.viewers ?? 0;
                    return "Live - " + n + (n === 1 ? " viewer" : " viewers");
                }
                size: 14; weight: 600; color: Theme.c.accent
            }
            T {
                visible: text !== ""
                width: parent.width
                text: (root.d.stream?.viewerNames ?? []).join(",  ")
                size: 13; color: Theme.c.textDim
                wrapMode: Text.Wrap
            }
        }

        // ------------------------------------------------ who DMed you
        Column {
            visible: root.d.dms.length > 0
            width: parent.width
            spacing: 6
            T { text: "Unread Messages"; size: 14; weight: 600; color: Theme.c.accent }
            Repeater {
                model: root.d.dms
                Rectangle {
                    required property var modelData
                    width: body.width; height: 28
                    color: dmMouse.containsMouse ? Qt.alpha(Theme.c.text, 0.06) : "transparent"
                    Rectangle {
                        id: dav
                        width: 28; height: 28
                        color: Theme.c.overlay
                        Image {
                            anchors { fill: parent; margins: 2 }
                            source: modelData.avatar
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        G { anchors.centerIn: parent; visible: modelData.avatar === ""
                            text: "\u{F000E}"; font.pixelSize: 14 }
                    }
                    T {
                        anchors { left: dav.right; leftMargin: 10; right: cnt.left; rightMargin: 8
                                  verticalCenter: parent.verticalCenter }
                        text: modelData.name
                        elide: Text.ElideRight
                    }
                    T {
                        id: cnt
                        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                        text: String(modelData.count)
                        weight: 500
                        color: Theme.c.accent
                    }
                    MouseArea {
                        id: dmMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { root.d.open(modelData.id); Popup.close(); }
                    }
                }
            }
        }

        T {
            visible: root.d.voice === null && root.d.dms.length === 0
            text: "Nothing new"
            color: Theme.c.textMute
        }
    }

    component T: Text {
        property int size: 14
        property int weight: 500
        font { family: Style.font; pixelSize: size; weight: weight }
        color: Theme.c.text
        textFormat: Text.PlainText
    }
    component G: Text {
        font { family: Style.mono; pixelSize: 16 }
        color: Theme.c.textDim
        verticalAlignment: Text.AlignVCenter
    }
    component Ctl: Rectangle {
        id: c
        property string glyph
        property string tip
        property bool on: false
        property color onColor: Theme.c.error
        signal clicked()
        width: parent ? (parent.width - parent.spacing * (parent.children.length - 1)) / parent.children.length : 42
        height: 32
        color: on ? Qt.alpha(onColor, 0.18) : m.containsMouse ? Theme.c.overlay : "transparent"
        border.width: 1
        border.color: on ? onColor : Theme.c.border
        G { anchors.centerIn: parent; text: c.glyph; font.pixelSize: 16; color: c.on ? c.onColor : Theme.c.text }
        MouseArea {
            id: m
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: c.clicked()
        }
    }
}
