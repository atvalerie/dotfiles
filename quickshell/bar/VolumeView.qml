// Volume view, for the popup under the volume widget:
//   Output   slider, mute, and the output devices (click one to switch to it)
//   Input    slider with a live level, mute, and the input devices
//   Apps     every app playing sound, each with its own slider and mute
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.theme

Item {
    id: root
    property bool want: true               // shown right now (live meters run only then)
    height: childrenRect.height

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio)
    readonly property var sinks: nodes.filter(n => n.isSink && !n.isStream)
    readonly property var sources: nodes.filter(n => !n.isSink && !n.isStream)
    // apps playing sound (not recorders like cava, nor our own level meter)
    readonly property var apps: nodes.filter(n => n.type === PwNodeType.AudioOutStream)

    PwObjectTracker { objects: [root.sink, root.source].concat(root.apps) }
    PwNodePeakMonitor { id: micLevel; node: root.source; enabled: root.want }

    function label(n) { return n?.nickname || n?.description || n?.name || ""; }
    // the app behind a stream: its binary (or name) finds the desktop entry
    function appId(n) {
        const p = n?.properties ?? {};
        return p["application.process.binary"] || p["application.name"] || n?.name || "";
    }
    function appName(n) {
        const p = n?.properties ?? {};
        return Apps.name(appId(n), p["application.name"] || n?.description || n?.name || "");
    }

    Column {
        width: parent.width
        spacing: 16

        // ---- output
        Section {
            title: "Output"
            node: root.sink
            glyph: "\u{F057E}"
            mutedGlyph: "\u{F0581}"
            devices: root.sinks
            onPick: n => Pipewire.preferredDefaultAudioSink = n
        }

        // ---- input
        Section {
            title: "Input"
            node: root.source
            glyph: "\u{F036C}"
            mutedGlyph: "\u{F036D}"
            devices: root.sources
            level: micLevel.peak
            onPick: n => Pipewire.preferredDefaultAudioSource = n
        }

        // ---- apps
        Column {
            width: parent.width
            spacing: 8
            visible: root.apps.length > 0
            PopupText { text: "Apps"; size: 13; weight: 600; color: Theme.c.textMute }
            Repeater {
                model: root.apps
                Row {
                    required property var modelData
                    width: parent.width
                    spacing: 10
                    AppIcon {
                        width: 28; height: 28
                        anchors.verticalCenter: parent.verticalCenter
                        appId: root.appId(modelData)
                    }
                Column {
                    width: parent.width - 38
                    spacing: 2
                    Item {
                        width: parent.width; height: 18
                        PopupText {
                            width: parent.width - pct.width - 8
                            text: root.appName(modelData)
                            size: 13
                            color: modelData.audio.muted ? Theme.c.textMute : Theme.c.text
                        }
                        PopupText {
                            id: pct
                            anchors.right: parent.right
                            text: Math.round(modelData.audio.volume * 100) + "%"
                            size: 12; color: Theme.c.textMute
                        }
                    }
                    Row {
                        width: parent.width
                        spacing: 10
                        PopupGlyph {
                            width: 18; height: 18
                            text: modelData.audio.muted ? "\u{F0581}" : "\u{F057E}"
                            font.pixelSize: 14
                            color: modelData.audio.muted ? Theme.c.error : Theme.c.textDim
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: modelData.audio.muted = !modelData.audio.muted
                            }
                        }
                        Slider {
                            width: parent.width - 28
                            anchors.verticalCenter: parent.verticalCenter
                            value: modelData.audio.volume
                            fill: modelData.audio.muted ? Theme.c.textMute : Theme.c.accent
                            onMoved: v => modelData.audio.volume = v
                        }
                    }
                }
                }
            }
        }
    }

    // one device section: heading with the percentage, mute + slider (with a level
    // underneath for inputs), then the devices of that kind when there's a choice
    component Section: Column {
        id: sec
        property string title
        property var node
        property string glyph
        property string mutedGlyph
        property var devices: []
        property real level: -1
        signal pick(var n)
        readonly property bool muted: node?.audio?.muted ?? false

        width: parent.width
        spacing: 6

        Item {
            width: parent.width; height: 18
            PopupText { text: sec.title; size: 13; weight: 600; color: Theme.c.textMute }
            PopupText {
                anchors.right: parent.right
                text: sec.muted ? "muted" : Math.round((sec.node?.audio?.volume ?? 0) * 100) + "%"
                size: 13
                color: sec.muted ? Theme.c.error : Theme.c.text
            }
        }
        Row {
            width: parent.width
            spacing: 10
            PopupButton {
                width: 34; height: 28
                glyph: sec.muted ? sec.mutedGlyph : sec.glyph
                on: sec.muted
                onColor: Theme.c.error
                onClicked: if (sec.node?.audio) sec.node.audio.muted = !sec.node.audio.muted
            }
            Column {
                width: parent.width - 44
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Slider {
                    width: parent.width
                    value: sec.node?.audio?.volume ?? 0
                    fill: sec.muted ? Theme.c.textMute : Theme.c.accent
                    onMoved: v => { if (sec.node?.audio) sec.node.audio.volume = v; }
                }
                Rectangle {                     // input level
                    visible: sec.level >= 0
                    width: parent.width; height: 2
                    color: Theme.c.overlay
                    Rectangle {
                        width: parent.width * Math.min(1, Math.max(0, sec.level))
                        height: parent.height
                        color: sec.muted ? Theme.c.textMute : Theme.c.success
                        Behavior on width { NumberAnimation { duration: 60 } }
                    }
                }
            }
        }
        Column {
            width: parent.width
            visible: sec.devices.length > 1
            Repeater {
                model: sec.devices
                Rectangle {
                    required property var modelData
                    readonly property bool current: modelData === sec.node
                    width: parent.width; height: 26
                    color: dm.containsMouse ? Qt.alpha(Theme.c.text, 0.06) : "transparent"
                    Rectangle {                 // accent edge on the one in use
                        width: 2; height: parent.height
                        color: parent.current ? Theme.c.accent : "transparent"
                    }
                    PopupText {
                        anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 6
                                  verticalCenter: parent.verticalCenter }
                        text: root.label(modelData)
                        size: 13
                        color: parent.current ? Theme.c.text : Theme.c.textDim
                    }
                    MouseArea {
                        id: dm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sec.pick(modelData)
                    }
                }
            }
        }
    }
}
