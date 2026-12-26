// Capture editor: draw on a screenshot, then copy / save over it.
// Opens from a capture thumbnail (click) or `qs ipc call capture edit <png>`.
// The same tools work on the frozen screen while capturing (Capture.qml).
//
//   V select (drag to move, Del removes)   A arrow   R rectangle   E ellipse
//   P pen   T text   N numbered step   H highlight   B blur   X pixelate
//   S smart eraser   C crop   1-3 stroke size   Ctrl+Z / Ctrl+Shift+Z undo / redo
//   Ctrl+C copy (and save)   Enter done: save, copy, close   Esc close without saving
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.theme
import qs.bar

FloatingWindow {
    id: ed
    property string path: ""
    signal finished()
    title: "Capture editor"
    color: Theme.c.bg

    readonly property int imgW: base.implicitWidth
    readonly property int imgH: base.implicitHeight
    readonly property var scr: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    readonly property int barH: 48
    readonly property int pad: 24
    // the size asked for; the image then fits whatever size the window gets
    readonly property real want: imgW < 1 ? 1 : Math.min(1, (scr.width * 0.86 - pad * 2) / imgW, (scr.height * 0.86 - barH - 30 - pad * 2) / imgH)
    readonly property real s: imgW < 1 || view.width < 1 ? 1 : Math.min(1, (view.width - pad * 2) / imgW, (view.height - pad * 2) / imgH)
    implicitWidth: Math.max(980, Math.round(imgW * want) + pad * 2)
    implicitHeight: Math.round(imgH * want) + pad * 2 + barH + 30
    minimumSize: Qt.size(980, 320)

    readonly property QtObject inkObj: paper
    Ink {
        id: paper
        tools: ["select", "arrow", "rect", "ellipse", "pen", "text", "step", "highlight", "blur", "pixel", "erase", "crop"]
        tool: "arrow"
        unit: Math.max(1, Math.max(ed.imgW, ed.imgH) / 1600)
        bounds: ({ x: 0, y: 0, w: ed.imgW, h: ed.imgH })
        sample: p => ed.colourAt(p)
    }

    // colours for the smart eraser: asked for on press, the answer lands a moment
    // later and recolours the eraser being drawn
    property string lastHex: ""
    function colourAt(p) {
        if (pixels.running) pixels.write(Math.floor(p.x) + " " + Math.floor(p.y) + "\n");
        return lastHex;
    }
    Process {
        id: pixels
        running: ed.path !== ""
        stdinEnabled: true
        command: ["python3", "-I", Qt.resolvedUrl("pixels.py").toString().replace("file://", ""), ed.path]
        stdout: SplitParser {
            onRead: line => {
                const p = line.split(" ");
                if (p.length < 3 || p[0] === "ready") return;
                ed.lastHex = p[2];
                if (paper.draft?.type === "erase") paper.draft = Object.assign({}, paper.draft, { c: p[2] });
            }
        }
    }

    // ---------------------------------------------------------------- output
    readonly property string tmpPng: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/cinder-capture/edit.png"
    function save(close) {
        if (paper.editing >= 0) keys.forceActiveFocus();          // commits the text being typed
        paper.selected = -1;
        paper.exporting = true;
        const c = paper.crop, dest = path;
        scene.grabToImage(r => {
            r.saveToFile(tmpPng);
            paper.exporting = false;
            const geo = c && c.w > 1 && c.h > 1 ? c.w + "x" + c.h + "+" + c.x + "+" + c.y : "";
            Quickshell.execDetached(["sh", "-c", `
                if [ -n "$3" ]; then magick "$1" -crop "$3" +repage "$2"; else magick "$1" "$2"; fi
                rm -f "$1"
                wl-copy --type image/png < "$2" >/dev/null 2>&1`, "sh", tmpPng, dest, geo]);
            paper.dirty = false;
            if (close) ed.visible = false;
        });
    }
    onVisibleChanged: if (!visible) finished()
    function shot(file) { keys.grabToImage(r => r.saveToFile(file)); }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Component.onCompleted: forceActiveFocus()
        Keys.onPressed: e => {
            const ctrl = e.modifiers & Qt.ControlModifier;
            if (paper.key(e)) { e.accepted = true; return; }
            if (ctrl && (e.key === Qt.Key_C || e.key === Qt.Key_S)) ed.save(false);
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) ed.save(true);
            else if (e.key === Qt.Key_Escape) { if (paper.selected >= 0) paper.selected = -1; else ed.visible = false; }
            else return;
            e.accepted = true;
        }
        Rectangle { anchors.fill: parent; color: Theme.c.bg }

        // toolbar
        Rectangle {
            id: bar
            width: parent.width; height: ed.barH
            color: Theme.c.surface
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.c.border }
            Toolbar {
                id: tools
                ink: paper
                x: 10; anchors.verticalCenter: parent.verticalCenter
            }
            Row {
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                spacing: 6
                EdButton {
                    glyph: "\u{F018F}"; label: "Copy"
                    onHoveredChanged: tools.tip = hovered ? "Copy to the clipboard and save   Ctrl+C" : ""
                    onClicked: ed.save(false)
                }
                EdButton {
                    glyph: "\u{F012C}"; label: "Done"; primary: true
                    onHoveredChanged: tools.tip = hovered ? "Save, copy and close   Enter" : ""
                    onClicked: ed.save(true)
                }
            }
        }

        // canvas
        Item {
            id: view
            anchors { top: bar.bottom; left: parent.left; right: parent.right; bottom: status.top }
            clip: true
            Item {
                id: scene
                width: ed.imgW; height: ed.imgH
                x: Math.round((view.width - width * ed.s) / 2); y: Math.round((view.height - height * ed.s) / 2)
                scale: ed.s
                transformOrigin: Item.TopLeft
                Image {
                    id: base
                    source: ed.path ? "file://" + ed.path : ""
                    cache: false
                    asynchronous: false
                }
                Board {
                    anchors.fill: parent
                    ink: paper
                    source: base
                    viewScale: ed.s
                    keyTarget: keys
                }
            }
        }

        Rectangle {
            id: status
            anchors.bottom: parent.bottom
            width: parent.width; height: 30
            color: Theme.c.surface
            Rectangle { width: parent.width; height: 1; color: Theme.c.border }
            Text {
                x: 14; anchors.verticalCenter: parent.verticalCenter
                text: tools.tip || (paper.defs[paper.tool]?.tip ?? "")
                color: Theme.c.textMute
                font { family: Style.font; pixelSize: 12; weight: 500 }
            }
            Text {
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                text: (paper.crop ? paper.crop.w + " x " + paper.crop.h + "   cropped from   " : "") + ed.imgW + " x " + ed.imgH + "   " + Math.round(ed.s * 100) + "%"
                color: Theme.c.textMute
                font { family: Style.font; pixelSize: 12; weight: 500 }
            }
        }
    }
}
