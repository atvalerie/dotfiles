// The LED strip (bar/LightState, bin/light). The swatch is the strip's colour right
// now; click it to switch the strip on or off, scroll anywhere for brightness.
//   s: swatch, brightness, mode
//   m: plus a brightness bar and colour chips (sky follows the desktop's sky, +
//      opens a strip of every hue for a custom colour)
import QtQuick
import Quickshell
import qs.theme
import qs.bar

Item {
    id: root
    property string size: "s"
    property bool active: true
    property string style: "card"
    property string align: "right"
    property bool hovered: false
    readonly property var light: LightState
    readonly property bool sky: root.light.st?.mode === "sky"

    // colour chips: the sky, warm white, then a few colours that sit with Cinder
    readonly property var chips: [
        { id: "sky" }, { id: "warm", k: 2700 },
        { c: "#ff7a1a" }, { c: "#ff3b1f" }, { c: "#ff3d7a" }, { c: "#9a4dff" }, { c: "#2f7bff" }
    ]

    WheelHandler {
        onWheel: e => root.light.setBright(root.light.bright + (e.angleDelta.y > 0 ? 5 : -5))
    }

    property bool picking: false                      // the custom colour strip is open
    property color preview: "transparent"             // while dragging along it

    Column {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        spacing: 12

        Row {                                         // swatch, brightness, mode
            width: parent.width
            spacing: 12
            Rectangle {
                id: swatch
                width: 36; height: 36
                readonly property color c: root.preview.a > 0 ? root.preview : root.light.shown
                color: root.light.power ? c : "transparent"
                border.width: 1
                border.color: root.light.power ? Qt.lighter(c, 1.2) : WStyle.mute
                Behavior on color { ColorAnimation { duration: 300 } }
                Glyph {
                    anchors.centerIn: parent
                    text: root.light.power ? "\u{F06E8}" : "\u{F06E9}"
                    font.pointSize: 14
                    color: root.light.power ? Qt.rgba(0, 0, 0, 0.55) : WStyle.mute
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.light.toggle() }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                WText {
                    role: "title"
                    text: root.light.st ? (root.light.power ? root.light.bright + "%" : "Off") : "..."
                }
                WText {
                    role: "small"
                    text: !root.light.st ? "Looking for the strip" : root.sky ? "Following the sky" : "LED strip"
                }
            }
        }

        Item {                                        // brightness, or the custom colour strip
            visible: root.size === "m"
            width: parent.width; height: 16
            Rectangle {
                visible: !root.picking
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 4; color: Qt.alpha(Theme.c.text, 0.15)
                Rectangle {
                    width: parent.width * (root.light.power ? root.light.bright / 100 : 0); height: parent.height
                    color: Theme.c.accent
                    Behavior on width { NumberAnimation { duration: 200 } }
                }
            }
            Rectangle {                               // every hue at full colour
                visible: root.picking
                anchors.fill: parent
                border.width: 1; border.color: Qt.alpha(Theme.c.text, 0.25)
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0;   color: "#ff0000" }
                    GradientStop { position: 0.167; color: "#ffff00" }
                    GradientStop { position: 0.333; color: "#00ff00" }
                    GradientStop { position: 0.5;   color: "#00ffff" }
                    GradientStop { position: 0.667; color: "#0000ff" }
                    GradientStop { position: 0.833; color: "#ff00ff" }
                    GradientStop { position: 1.0;   color: "#ff0000" }
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                function at(m) { return Math.max(0, Math.min(1, m.x / width)); }
                onPressed: m => root.picking ? root.preview = Qt.hsva(Math.min(0.999, at(m)), 1, 1, 1) : root.light.setBright(100 * at(m))
                onPositionChanged: m => { if (pressed && root.picking) root.preview = Qt.hsva(Math.min(0.999, at(m)), 1, 1, 1); }
                onReleased: m => {
                    if (!root.picking) { root.light.setBright(100 * at(m)); return; }
                    root.light.setColor(Qt.hsva(Math.min(0.999, at(m)), 1, 1, 1).toString());
                    root.preview = "transparent";
                    root.picking = false;
                }
            }
        }

        Row {                                         // colour chips, the last one opens the strip
            id: chipRow
            visible: root.size === "m"
            spacing: 6
            readonly property real chip: Math.floor((parent.width - spacing * root.chips.length) / (root.chips.length + 1))
            Repeater {
                model: root.chips
                Rectangle {
                    required property var modelData
                    readonly property bool current: modelData.id === "sky" ? root.sky
                        : !root.sky && root.light.st && (modelData.id === "warm" ? root.light.st.colorMode === 2
                                                     : root.light.st.colorMode !== 2 && root.light.st.rgb === modelData.c)
                    width: chipRow.chip; height: chipRow.chip
                    color: modelData.id === "sky" ? LightState.target : modelData.id === "warm" ? LightState.kelvin(modelData.k) : modelData.c
                    border.width: current ? 2 : 1
                    border.color: current ? Theme.c.text : Qt.alpha(Theme.c.text, 0.25)
                    Glyph {
                        visible: modelData.id === "sky"
                        anchors.centerIn: parent
                        text: "\u{F0599}"
                        font.pointSize: 10
                        color: Qt.rgba(0, 0, 0, 0.55)
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { root.picking = false;
                                     modelData.id === "sky" ? root.light.followSky()
                                   : modelData.id === "warm" ? root.light.setWarm(modelData.k)
                                   : root.light.setColor(modelData.c); }
                    }
                }
            }
            Rectangle {                               // custom: any hue
                readonly property bool current: !root.sky && root.light.st?.colorMode !== 2
                    && !root.chips.some(c => c.c === root.light.st?.rgb)
                width: chipRow.chip; height: chipRow.chip
                color: root.picking ? Qt.alpha(Theme.c.text, 0.12) : "transparent"
                border.width: current || root.picking ? 2 : 1
                border.color: current || root.picking ? Theme.c.text : Qt.alpha(Theme.c.text, 0.25)
                Glyph { anchors.centerIn: parent; text: "\u{F0415}"; font.pointSize: 10; color: Theme.c.text }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.picking = !root.picking }
            }
        }
    }
}
