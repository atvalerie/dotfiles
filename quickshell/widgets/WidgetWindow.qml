// One widget on the desktop: its own small surface (clicks reach it, and pass
// through everywhere else). Edit mode: drag to move, buttons to resize/remove.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.bar

PanelWindow {
    id: win
    required property var modelData            // { id, type, screen, col, row, size }
    required property var host
    readonly property var spec: host.types[modelData.type] ?? { name: "?", sizes: ["s"], styles: ["card"], frames: {} }
    readonly property string style: host.styleOf(modelData)
    readonly property string frame: host.frameOf(modelData)
    // text alignment follows where the widget sits: left / centre / right third
    readonly property string align: {
        if (!target) return "right";
        const mid = (margins.left + implicitWidth / 2) / target.width;
        return mid < 0.38 ? "left" : mid > 0.62 ? "right" : "center";
    }
    readonly property var dims: host.sizes[modelData.size] ?? [2, 2]

    readonly property var target: Quickshell.screens.find(s => s.name === modelData.screen) ?? null
    screen: target
    visible: target !== null && spec.name !== "?"
    WlrLayershell.layer: host.editing ? WlrLayer.Overlay : WlrLayer.Bottom
    WlrLayershell.namespace: "qs-widget"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; left: true }
    color: "transparent"
    // in edit mode the edit overlay underneath does all the mouse work (moving
    // this surface while dragging it feeds back into the pointer position)
    mask: host.editing ? noInput : null
    Region { id: noInput }

    margins {
        left: host.cellX(modelData.col)
        top: host.cellY(modelData.row)
    }
    implicitWidth: host.px(dims[0])
    implicitHeight: host.px(dims[1])

    // fade out once windows cover a good part of it (never while editing)
    readonly property bool shown: host.editing || !target
        || Screens.coverage(target, target.x + margins.left, target.y + margins.top,
                            implicitWidth, implicitHeight) < 0.4

    function debugInfo() {
        const it = loader.item;
        return modelData.id + "   loader " + loader.status + "   item " + (it ? it.width + "x" + it.height : "none")
            + "   shown " + shown + "   opacity " + (it ? it.opacity : -1)
            + (it ? "   kids " + it.children.map(c => (c.visible ? "v" : "h") + Math.round(c.width) + "x" + Math.round(c.height) + "@" + Math.round(c.x) + "," + Math.round(c.y)).join(" ") : "");
    }
    function snapshot(prefix) {
        body.grabToImage(r => r.saveToFile(prefix + "-" + modelData.id + ".png"));
    }

    Item {
        id: body
        anchors.fill: parent
        opacity: !win.shown ? 0 : win.host.dragging === win.modelData.id ? 0.35 : 1
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutQuad } }

        Rectangle {
            anchors.fill: parent
            visible: win.frame !== "none"
            color: Qt.alpha(Theme.c.surface, Theme.glass.popup ?? 0.72)
            border.width: 1
            border.color: Theme.c.border
        }
        Loader {
            id: loader
            anchors.fill: parent
            anchors.margins: win.frame === "glass" ? WStyle.pad : win.frame === "edge" ? 1 : 0
            source: ({ clock: "ClockWidget.qml", nowplaying: "NowPlayingWidget.qml",
                       sun: "SunWidget.qml", system: "SystemWidget.qml",
                       weather: "WeatherWidget.qml", tomorrow: "TomorrowWidget.qml",
                       school: "SchoolWidget.qml", light: "LightWidget.qml" })[win.modelData.type] ?? ""
            onLoaded: {
                item.size = Qt.binding(() => win.modelData.size);
                item.active = Qt.binding(() => win.shown);
                item.style = Qt.binding(() => win.style);
                item.align = Qt.binding(() => win.align);
                if (item.hovered !== undefined) item.hovered = Qt.binding(() => hoverArea.hovered);
            }
        }
    }

    HoverHandler { id: hoverArea }               // passive: lets widgets wake up on hover

    // ---------------------------------------------------------------- edit mode
    Rectangle {
        anchors.fill: parent
        visible: win.host.editing
        color: Qt.alpha(Theme.c.bg, win.frame === "none" ? 0.35 : 0)
        border.width: 1
        border.color: Theme.c.accent
    }
    Row {                                       // visual only: EditOverlay handles clicks
        visible: win.host.editing
        anchors { top: parent.top; right: parent.right }
        layoutDirection: Qt.RightToLeft
        Repeater {
            model: win.host.parts(win.modelData)
            EditButton {
                required property string modelData
                glyph: ({ remove: "󰅖", size: "󰩨", style: "󰏘" })[modelData]
                hot: win.host.hover === win.modelData.id + ":" + modelData
            }
        }
    }
}
