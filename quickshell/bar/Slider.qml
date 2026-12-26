// A flat slider: 4px track, accent fill, square handle. Drag or click anywhere on it;
// the wheel steps by `step`. `value` is 0..1; moved(v) fires while the user moves it
// (bind `value` to the real state and apply changes in onMoved).
import QtQuick
import qs.theme

Item {
    id: root
    property real value: 0
    property real step: 0.05
    property color fill: Theme.c.accent
    property bool enabled: true
    readonly property bool active: mouse.pressed
    signal moved(real v)

    implicitHeight: 18
    opacity: enabled ? 1 : 0.4

    function set(x) { root.moved(Math.max(0, Math.min(1, x / width))); }

    Rectangle {                         // track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: 4
        color: Theme.c.overlay
        Rectangle {                     // fill
            width: parent.width * Math.max(0, Math.min(1, root.value))
            height: parent.height
            color: root.fill
        }
    }
    Rectangle {                         // handle
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, Math.min(1, root.value)) * (parent.width - width)
        width: 12; height: 12
        color: mouse.pressed || mouse.containsMouse ? Theme.c.text : root.fill
        border.width: 1
        border.color: Theme.c.bg
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: -4
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: e => root.set(e.x - 4)
        onPositionChanged: e => { if (pressed) root.set(e.x - 4); }
        onWheel: w => root.moved(Math.max(0, Math.min(1, root.value + (w.angleDelta.y > 0 ? root.step : -root.step))))
    }
}
