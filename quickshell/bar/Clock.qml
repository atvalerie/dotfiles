// The clock at the right end of the bar: "Wed 9 Dec   14:05". Click: the calendar popup (works even while hidden).
import QtQuick
import Quickshell
import qs.theme

Item {
    id: root
    property var screen: null
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Row {
        id: row
        Label {
            text: Qt.formatDateTime(clock.date, "ddd d MMM") + "   "
            color: Theme.c.textDim
        }
        Label {
            text: Qt.formatDateTime(clock.date, "HH:mm")
            color: Theme.c.text
            font.weight: 600
        }
    }
    MouseArea {
        anchors.fill: parent
        anchors.margins: -8
        cursorShape: Qt.PointingHandCursor
        onClicked: Popup.toggle("calendar", root.screen)
    }
}
