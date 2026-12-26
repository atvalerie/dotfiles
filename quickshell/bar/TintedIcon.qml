// Any icon (theme name, file or tray pixmap), duotone-tinted into the palette:
// highlights become `tint`, shadows a dimmed tint.
import QtQuick
import Quickshell.Widgets
import qs.theme

Item {
    id: root
    property url source
    property color tint: Theme.c.textDim
    property color shade: Qt.rgba(tint.r * 0.45, tint.g * 0.45, tint.b * 0.45, 1)
    property real amount: 1
    implicitWidth: Style.icon
    implicitHeight: Style.icon

    IconImage {
        id: img
        anchors.fill: parent
        source: root.source
        visible: false
        layer.enabled: true
        layer.smooth: true
    }
    ShaderEffect {
        anchors.fill: parent
        property var source: img
        property real amount: root.amount
        property color shadow: root.shade
        property color light: root.tint
        fragmentShader: Qt.resolvedUrl("shaders/tint.frag.qsb")
    }
}
