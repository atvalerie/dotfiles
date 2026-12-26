// A toolbar button in the capture editor: a glyph, optionally with a label.
import QtQuick
import qs.theme
import qs.bar

Rectangle {
    id: b
    property string glyph: ""
    property string label: ""
    property bool active: false
    property bool primary: false
    property bool dim: false
    readonly property bool hovered: hov.containsMouse
    signal clicked()

    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    width: label ? row.implicitWidth + 24 : 34
    height: 32
    color: primary ? (hovered ? Theme.c.accent2 : Theme.c.accent)
         : active ? Qt.alpha(Theme.c.accent, 0.18)
         : hovered ? Qt.alpha(Theme.c.text, 0.07) : "transparent"
    border.width: primary || active ? 1 : 0
    border.color: primary ? Theme.c.accent : Theme.c.accent
    opacity: dim ? 0.4 : 1

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 7
        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            text: b.glyph
            font.pointSize: 13
            color: b.primary ? Theme.c.onAccent : b.active ? Theme.c.accent : Theme.c.text
        }
        Text {
            visible: b.label !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: b.label
            color: b.primary ? Theme.c.onAccent : Theme.c.text
            font { family: Style.font; pixelSize: 13; weight: 600 }
        }
    }
    MouseArea { id: hov; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
}
