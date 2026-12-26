// Control center: SliderTile.
import QtQuick
import qs.theme
import qs.bar

Tile {
    id: st
    clickable: false
    property string title
    property string sub
    property string value
    property string page: ""
    property string glyph
    property color glyphColor: Theme.c.textDim
    property real level: 0
    property bool dim: false
    signal glyphClicked()
    signal moved(real v)
    signal openPage(string page)
    Column {
        anchors { left: parent.left; right: parent.right; margins: 10; verticalCenter: parent.verticalCenter }
        spacing: 8
        Item {
            width: parent.width; height: 18
            Row {
                spacing: 8
                anchors.verticalCenter: parent.verticalCenter
                Head { text: st.title }
                Detail { text: st.sub; width: Math.min(implicitWidth, 170) }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 4
                Detail { text: st.value; anchors.verticalCenter: parent.verticalCenter }
                InkGlyph { visible: st.page !== ""; text: "\u{F0142}"; size: 14; color: Theme.c.textDim
                           anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea { anchors.fill: parent; enabled: st.page !== ""; cursorShape: Qt.PointingHandCursor
                        onClicked: st.openPage(st.page) }
        }
        Row {
            width: parent.width
            spacing: 8
            Item {
                width: 20; height: 20
                anchors.verticalCenter: parent.verticalCenter
                InkGlyph { anchors.centerIn: parent; text: st.glyph; size: 15; color: st.glyphColor }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: st.glyphClicked() }
            }
            Slider {
                width: parent.width - 28
                anchors.verticalCenter: parent.verticalCenter
                value: st.level
                fill: st.dim ? Theme.c.textDim : Theme.c.accent
                onMoved: v => st.moved(v)
            }
        }
    }
}
