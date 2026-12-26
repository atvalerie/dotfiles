// Edit mode backdrop per monitor: dims the screen, shows the grid, and has the
// picker to add widgets plus a Done button.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.bar

PanelWindow {
    id: win
    required property var modelData
    required property var host
    screen: modelData
    visible: host.editing
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "qs-widget-edit"
    WlrLayershell.keyboardFocus: host.editing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: Qt.alpha(Theme.c.bg, 0.6)

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: win.host.editing = false

        Repeater {                                   // grid cells
            model: win.host.cols(win.modelData) * win.host.rows(win.modelData)
            Rectangle {
                required property int index
                readonly property int c: index % win.host.cols(win.modelData)
                readonly property int r: Math.floor(index / win.host.cols(win.modelData))
                x: win.host.cellX(c); y: win.host.cellY(r)
                width: win.host.cell; height: win.host.cell
                color: "transparent"
                border.width: 1
                border.color: Qt.alpha(Theme.c.border, 0.8)
            }
        }

        // ---------------------------------------------------------- dragging
        // widgets don't take input in edit mode; this surface hit-tests them
        readonly property var mine: win.host.layout.filter(w => w.screen === win.modelData.name)
        function rectOf(w) {
            const d = win.host.sizes[w.size];
            return { x: win.host.cellX(w.col), y: win.host.cellY(w.row),
                     w: win.host.px(d[0]), h: win.host.px(d[1]) };
        }
        function hit(px, py) {                       // -> { w, part: "size" | "remove" | "body" }
            for (let i = mine.length - 1; i >= 0; i--) {
                const w = mine[i], r = rectOf(w);
                if (px < r.x || px >= r.x + r.w || py < r.y || py >= r.y + r.h) continue;
                if (py < r.y + 26) {
                    const parts = win.host.parts(w);
                    const k = Math.floor((r.x + r.w - px) / 26);
                    if (k >= 0 && k < parts.length) return { w: w, part: parts[k] };
                }
                return { w: w, part: "body" };
            }
            return null;
        }

        Rectangle {                                  // snapped drop preview
            id: ghost
            visible: win.host.dragging !== "" && drag.target !== null
            color: Qt.alpha(drag.ok ? Theme.c.accent : Theme.c.error, 0.18)
            border.width: 1
            border.color: drag.ok ? Theme.c.accent : Theme.c.error
        }

        MouseArea {
            id: drag
            anchors.fill: parent
            hoverEnabled: true
            z: -1                                    // below the picker buttons
            property var target: null                // layout entry being dragged
            property real offX: 0
            property real offY: 0
            property int col: 0
            property int row: 0
            property bool ok: true
            cursorShape: target ? Qt.ClosedHandCursor
                       : win.host.hover !== "" ? Qt.PointingHandCursor
                       : parent.hit(mouseX, mouseY) ? Qt.OpenHandCursor : Qt.ArrowCursor

            onPositionChanged: m => {
                if (!target) {
                    const h = parent.hit(m.x, m.y);
                    win.host.hover = h && h.part !== "body" ? h.w.id + ":" + h.part : "";
                    return;
                }
                const H = win.host, d = H.sizes[target.size];
                col = Math.max(0, Math.min(H.cols(win.modelData) - d[0],
                        Math.round((m.x - offX - H.margin) / (H.cell + H.gap))));
                row = Math.max(0, Math.min(H.rows(win.modelData) - d[1],
                        Math.round((m.y - offY - Style.barHeight - H.margin) / (H.cell + H.gap))));
                ok = !H.occupied(win.modelData.name, col, row, d[0], d[1], target.id);
                ghost.x = H.cellX(col); ghost.y = H.cellY(row);
                ghost.width = H.px(d[0]); ghost.height = H.px(d[1]);
            }
            onPressed: m => {
                const h = parent.hit(m.x, m.y);
                if (!h) return;
                if (h.part === "remove") { win.host.remove(h.w.id); win.host.hover = ""; return; }
                if (h.part === "size") { win.host.cycleSize(h.w, win.modelData); return; }
                if (h.part === "style") { win.host.cycleStyle(h.w); return; }
                const r = parent.rectOf(h.w);
                target = h.w; offX = m.x - r.x; offY = m.y - r.y;
                col = h.w.col; row = h.w.row; ok = true;
                ghost.x = r.x; ghost.y = r.y; ghost.width = r.w; ghost.height = r.h;
                win.host.dragging = h.w.id;
            }
            onReleased: {
                if (target && ok && (col !== target.col || row !== target.row))
                    win.host.update(target.id, { col: col, row: row });
                target = null;
                win.host.dragging = "";
            }
        }

        Row {                                        // picker
            anchors { top: parent.top; topMargin: Style.barHeight + 12; horizontalCenter: parent.horizontalCenter }
            spacing: 8
            Repeater {
                model: Object.keys(win.host.types)
                Rectangle {
                    required property string modelData
                    width: lbl.implicitWidth + 28; height: 32
                    color: area.containsMouse ? Theme.c.accentDim : Qt.alpha(Theme.c.surface, 0.95)
                    border.width: 1; border.color: Theme.c.barBorder
                    Label {
                        id: lbl
                        anchors.centerIn: parent
                        text: "+   " + win.host.types[parent.modelData].name
                    }
                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.host.add(parent.modelData, win.modelData)
                    }
                }
            }
            Rectangle {
                width: done.implicitWidth + 28; height: 32
                color: doneArea.containsMouse ? Theme.c.accent2 : Theme.c.accent
                Label { id: done; anchors.centerIn: parent; text: "Done"; color: Theme.c.onAccent }
                MouseArea {
                    id: doneArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.host.editing = false
                }
            }
        }
    }
}
