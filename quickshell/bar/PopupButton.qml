// A square popup button with an icon (and optional label). `on` lights it in onColor.
// In a Row with fill: true, the buttons share the row's width.
import QtQuick
import qs.theme

Rectangle {
    id: c
    property string glyph
    property string label: ""
    property bool on: false
    property bool fill: false
    property color onColor: Theme.c.accent
    property int glyphSize: 16
    signal clicked()
    width: fill && parent ? (parent.width - parent.spacing * (parent.children.length - 1)) / parent.children.length
                          : Math.max(42, row.implicitWidth + 20)
    height: 32
    color: on ? Qt.alpha(onColor, 0.18) : m.containsMouse ? Theme.c.overlay : "transparent"
    border.width: 1
    border.color: on ? onColor : Theme.c.border
    opacity: enabled ? 1 : 0.4
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        PopupGlyph {
            anchors.verticalCenter: parent.verticalCenter
            text: c.glyph
            font.pixelSize: c.glyphSize
            color: c.on ? c.onColor : Theme.c.text
        }
        PopupText {
            visible: c.label !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: c.label
            size: 13
            color: c.on ? c.onColor : Theme.c.text
        }
    }
    MouseArea {
        id: m
        anchors.fill: parent
        hoverEnabled: true
        enabled: c.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: c.clicked()
    }
}
