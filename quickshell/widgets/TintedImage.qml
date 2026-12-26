// An image mapped into the palette (duotone) at rest; `amount` 0 shows the
// real colours (widgets animate it to 0 on hover, like macOS desktop widgets).
import QtQuick
import qs.theme

Item {
    id: root
    property alias source: img.source
    property alias status: img.status
    property real amount: 1
    property color light: Theme.c.accent2
    property color shadow: Theme.c.bg

    Image {
        id: img
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.width: 512
        visible: false
        layer.enabled: true
    }
    ShaderEffect {
        anchors.fill: parent
        visible: img.status === Image.Ready
        property var source: img
        property real amount: root.amount
        property color shadow: root.shadow
        property color light: root.light
        fragmentShader: Qt.resolvedUrl("../bar/shaders/tint.frag.qsb")
    }
}
