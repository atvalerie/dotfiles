// One capture in the corner. Drag it into any app to drop the file there,
// click it to draw on it, or use the buttons on hover. Goes away after a while unless hovered.
import QtQuick
import Quickshell
import qs.theme
import qs.bar

Item {
    id: thumb
    property string shot: ""
    signal dismissed()
    signal edit()
    readonly property url url: "file://" + shot
    height: visible ? frame.height : 0

    function open(cmd) { Quickshell.execDetached(cmd); }

    Timer {
        id: life
        interval: 7000
        running: !hover.hovered && !drag.active
        onTriggered: thumb.dismissed()
    }

    Rectangle {
        id: frame
        width: parent.width
        height: Math.round(Math.min(170, Math.max(60, pic.implicitHeight * (width - 2) / Math.max(1, pic.implicitWidth)))) + 2
        color: Qt.alpha(Theme.c.surface, Theme.glass.popup ?? 0.85)
        border.width: 1
        border.color: hover.hovered ? Theme.c.borderActive : Theme.c.border
        // slides in from the right
        x: shown ? 0 : width + 20
        property bool shown: false
        Component.onCompleted: shown = true
        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        Image {
            id: pic
            anchors { fill: parent; margins: 1 }
            source: thumb.url
            fillMode: Image.PreserveAspectFit
            sourceSize.width: 520
            asynchronous: true
        }

        // drag the file out
        Item {
            id: dragSrc
            anchors.fill: parent
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction
            Drag.mimeData: ({ "text/uri-list": thumb.url + "\r\n" })
            Drag.imageSource: thumb.url
            Drag.imageSourceSize: Qt.size(pic.paintedWidth / 2, pic.paintedHeight / 2)
            Drag.hotSpot: Qt.point(pic.paintedWidth / 4, pic.paintedHeight / 4)
            Drag.active: drag.active
            Drag.onDragFinished: action => { if (action !== Qt.IgnoreAction) thumb.dismissed(); }
        }
        DragHandler { id: drag; target: null }
        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: { thumb.edit(); thumb.dismissed(); } }

        // buttons on hover
        Row {
            anchors { right: parent.right; top: parent.top; margins: 6 }
            spacing: 4
            opacity: hover.hovered ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
            Repeater {
                model: [
                    { glyph: "\u{F024B}", tip: "Show in folder", act: () => thumb.open(["dolphin", "--select", thumb.shot]) },
                    { glyph: "\u{F01B4}", tip: "Delete", act: () => { thumb.open(["rm", "-f", thumb.shot]); thumb.dismissed(); } },
                    { glyph: "\u{F0156}", tip: "Close", act: () => thumb.dismissed() },
                ]
                Rectangle {
                    required property var modelData
                    width: 26; height: 26
                    color: btn.hovered ? Theme.c.accent : Qt.alpha(Theme.c.surface, 0.9)
                    border.width: 1; border.color: Theme.c.border
                    Glyph {
                        anchors.centerIn: parent
                        text: modelData.glyph
                        color: btn.hovered ? Theme.c.onAccent : Theme.c.text
                    }
                    HoverHandler { id: btn }
                    TapHandler { onTapped: modelData.act() }
                }
            }
        }
    }
}
