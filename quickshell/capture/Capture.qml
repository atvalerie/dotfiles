// Screen capture (Print, the launcher's "!" tools, `qs ipc call capture start <mode>`).
// The screen freezes on every monitor; everything after works on that frozen image.
//
//   hover      the window under the cursor (or the whole monitor) lights up; click takes it
//   drag       a free area: Shift keeps it square, Ctrl moves it while dragging
//   magnifier  follows the cursor with the pixel's position and colour.
//              Scroll: bigger or smaller (smallest hides it, scroll up brings it back)
//              Ctrl+scroll: zoom
//   draw       the toolbar at the top (or A R E P T N H B X S): arrow, rectangle,
//              ellipse, pen, text, steps, highlight, blur, pixelate, smart eraser;
//              then V (or right click) and select: the capture has the drawings.
//              Right click on a drawing removes it; Ctrl+Z undoes
//   keys       Esc or right click: cancel   Enter: take the hovered window
//              Space or mouse back: everything   ` or mouse forward: this monitor
//              arrows: nudge the cursor a pixel (Shift: 10)
//
// After a shot, click its thumbnail to draw on it (Editor.qml).
// Modes: shot (saved to ~/Pictures/Screenshots, copied, thumbnail in the corner),
//        screen / all (the same without selecting), pick (click copies a colour),
//        ocr / qr (the area goes to bin/tools).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.theme
import qs.bar
import qs.background

Scope {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property string tmp: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/cinder-capture"
    readonly property string saveDir: home + "/Pictures/Screenshots"

    property string mode: ""                 // the running capture, "" when idle
    property bool busy: false                // freezing or saving
    property bool frozen: false              // the overlay is up
    property string file: ""                 // the frozen desktop, as one image
    property int seq: 0
    property bool froze: false               // both halves of the freeze are in
    property bool infoIn: false

    property var mons: []                    // { name, x, y, w, h, scale } in layout pixels
    property var wins: []                    // hover targets, topmost first
    property var desk: ({ x: 0, y: 0, w: 1, h: 1 })
    property real k: 1                       // image pixels per layout pixel

    // pointer and selection, layout coordinates
    property point cur: Qt.point(-1, -1)
    property point last: Qt.point(-1, -1)
    property point press: Qt.point(0, 0)
    property string phase: "idle"            // idle | pending | creating
    property var sel: null
    property var hover: null
    readonly property var focusRect: sel ?? hover

    // magnifier
    property int count: 15                   // pixels across (odd)
    property int ps: 10                      // screen pixels per pixel
    property bool magnifier: true
    property string hex: ""
    property bool pixelsReady: false
    property bool pickPending: false

    // drawing on the frozen screen before taking it (shot mode): the toolbar at the top
    Ink {
        id: paper
        tools: ["area", "arrow", "rect", "ellipse", "pen", "text", "step", "highlight", "blur", "pixel", "erase"]
        tool: "area"
        bounds: root.desk
        sample: p => root.hex                    // the pixel under the cursor, i.e. where the eraser starts
    }
    readonly property bool inking: mode === "shot" && paper.drawing
    property string toolbarMon: ""
    property var scenes: ({})                    // monitor name: its frozen image + drawings, for export

    function run(cmd) { const p = runner.createObject(root, { command: cmd }); p.running = true; }
    Component { id: runner; Process { onExited: destroy() } }

    // ---------------------------------------------------------------- start
    function start(m) {
        if (busy || frozen) return;
        if (!["shot", "screen", "all", "pick", "ocr", "qr"].includes(m)) return;
        busy = true; mode = m; seq++;
        froze = false; infoIn = false; pixelsReady = false; pickPending = false;
        phase = "idle"; sel = null; hover = null; hex = "";
        paper.reset(); paper.tool = "area";
        toolbarMon = Hyprland.focusedMonitor?.name ?? "";
        // uncompressed: grim writes a PNG in ~500 ms, a PPM in ~40 ms
        file = tmp + "/frozen-" + seq + ".ppm";
        Popup.hold = true;                       // open popups stay open
        // the sky is laid out for the real desk; for the capture, pixel layout,
        // given a few frames to redraw
        Calibration.pixelLayout = true;
        settle.restart();
        info.running = true;
    }
    Timer {
        id: settle
        interval: 50
        onTriggered: {
            freeze.command = ["sh", "-c", 'mkdir -p "$(dirname "$1")"; rm -f "$(dirname "$1")"/frozen-*; exec grim -t ppm "$1"', "sh", root.file];
            freeze.running = true;
        }
    }
    Process {
        id: freeze
        onExited: code => {
            Calibration.pixelLayout = false;
            if (code !== 0) { root.close(); root.run(["notify-send", "-a", "Capture", "Screenshot failed", "grim could not capture the screen"]); return; }
            root.froze = true; root.ready();
        }
    }
    Process {
        id: info
        command: ["sh", "-c", "hyprctl monitors -j; echo '@@'; hyprctl clients -j; echo '@@'; hyprctl cursorpos"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [a, b, c] = text.split("\n@@\n");
                try { root.layout(JSON.parse(a), JSON.parse(b)); } catch (e) { console.warn("capture:", e); }
                const xy = (c ?? "").split(",").map(Number);           // start with what's under the cursor
                if (xy.length === 2 && !isNaN(xy[0])) { root.cur = Qt.point(xy[0], xy[1]); root.hover = root.hit(root.cur); }
                root.infoIn = true; root.ready();
            }
        }
    }
    function layout(monitors, clients) {
        mons = monitors.filter(m => !m.disabled).map(m => {
            const odd = m.transform % 2 === 1;
            const w = Math.round((odd ? m.height : m.width) / m.scale), h = Math.round((odd ? m.width : m.height) / m.scale);
            return { name: m.name, x: m.x, y: m.y, w, h, scale: m.scale, focused: m.focused,
                     ws: [m.activeWorkspace?.id, m.specialWorkspace?.id].filter(x => x) };
        });
        const x0 = Math.min(...mons.map(m => m.x)), y0 = Math.min(...mons.map(m => m.y));
        desk = { x: x0, y: y0, w: Math.max(...mons.map(m => m.x + m.w)) - x0, h: Math.max(...mons.map(m => m.y + m.h)) - y0 };
        k = Math.max(...mons.map(m => m.scale));                  // grim renders at the largest scale
        const shown = mons.flatMap(m => m.ws);
        const rank = c => (c.fullscreen ? 0 : c.floating ? 1 : 2) * 1e6 + (c.focusHistoryID ?? 0);
        wins = clients.filter(c => c.mapped && !c.hidden && shown.includes(c.workspace?.id) && c.size[0] > 0)
                      .sort((p, q) => rank(p) - rank(q))
                      .map(c => ({ x: c.at[0], y: c.at[1], w: c.size[0], h: c.size[1], label: c.class || c.title || "Window" }))
                      .concat(mons.map(m => ({ x: m.x, y: m.y, w: m.w, h: m.h, label: m.name })));
    }
    function ready() {
        if (!froze || !infoIn) return;
        if (mode === "screen") return finish(monitorAt(Hyprland.focusedMonitor?.name));
        if (mode === "all") return finish(Object.assign({ label: "" }, desk));
        busy = false;
        pixels.command = ["python3", "-I", Qt.resolvedUrl("pixels.py").toString().replace("file://", ""), file];
        pixels.running = true;
        frozen = true;
    }
    function monitorAt(name) {
        const m = mons.find(m => m.name === name) ?? mons[0];
        return { x: m.x, y: m.y, w: m.w, h: m.h, label: m.name };
    }
    function monitorUnder(p) {
        return mons.find(m => p.x >= m.x && p.x < m.x + m.w && p.y >= m.y && p.y < m.y + m.h) ?? mons[0];
    }

    // ---------------------------------------------------------------- colour
    Process {
        id: pixels
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                const p = line.split(" ");
                if (p[0] === "ready") { root.pixelsReady = true; root.askPixel(); return; }
                if (p.length < 3) return;
                root.hex = p[2];
                if (root.pickPending) root.pickDone();
            }
        }
    }
    function imgPoint(gx, gy) {
        return Qt.point(Math.floor((gx - desk.x) * k), Math.floor((gy - desk.y) * k));
    }
    function askPixel() {
        if (!pixelsReady || !pixels.running || cur.x < 0) return;
        const p = imgPoint(cur.x, cur.y);
        pixels.write(p.x + " " + p.y + "\n");
    }

    // ---------------------------------------------------------------- selection
    function hit(p) {
        return wins.find(r => p.x >= r.x && p.x < r.x + r.w && p.y >= r.y && p.y < r.y + r.h) ?? null;
    }
    function clampRect(r) {
        const x1 = Math.max(desk.x, r.x), y1 = Math.max(desk.y, r.y);
        const x2 = Math.min(desk.x + desk.w, r.x + r.w), y2 = Math.min(desk.y + desk.h, r.y + r.h);
        return { x: x1, y: y1, w: Math.max(0, x2 - x1), h: Math.max(0, y2 - y1), label: r.label ?? "" };
    }
    function rectFrom(a, b, square) {
        let dx = Math.floor(b.x) - Math.floor(a.x), dy = Math.floor(b.y) - Math.floor(a.y);
        if (square) {
            const s = Math.max(Math.abs(dx), Math.abs(dy));
            dx = (dx < 0 ? -1 : 1) * s; dy = (dy < 0 ? -1 : 1) * s;
        }
        const ax = Math.floor(a.x), ay = Math.floor(a.y);
        return clampRect({ x: Math.min(ax, ax + dx), y: Math.min(ay, ay + dy), w: Math.abs(dx) + 1, h: Math.abs(dy) + 1 });
    }
    function moveTo(gx, gy, mods) {
        last = cur;
        cur = Qt.point(gx, gy);
        askPixel();
        if (mode === "pick") return;
        if (inking) { hover = null; return; }
        if (phase === "idle") { hover = hit(cur); return; }
        if (phase === "pending") {
            if (Math.hypot(gx - press.x, gy - press.y) < 4) return;
            phase = "creating"; hover = null;
        }
        if (mods & Qt.ControlModifier && sel) {                       // move the area being drawn
            const dx = Math.round(gx - last.x), dy = Math.round(gy - last.y);
            press = Qt.point(press.x + dx, press.y + dy);
            sel = clampRect({ x: sel.x + dx, y: sel.y + dy, w: sel.w, h: sel.h });
            return;
        }
        sel = rectFrom(press, cur, mods & Qt.ShiftModifier);
    }
    function pressAt(gx, gy) {
        cur = Qt.point(gx, gy);
        if (mode === "pick") { pickPending = true; askPixel(); return; }
        press = cur;
        sel = null;
        phase = hover ? "pending" : "creating";
    }
    function release() {
        if (mode === "pick") return;
        const p = phase;
        phase = "idle";
        if (p === "creating" && sel && sel.w >= 5 && sel.h >= 5) return finish(sel);
        sel = null;
        if (hover) finish(hover);
    }
    function rightClick() {
        if (inking) {                                         // remove a drawing, or back to selecting
            const i = paper.hitAt(cur);
            if (i >= 0) { paper.selected = i; paper.removeSelected(); }
            else { paper.tool = "area"; hover = hit(cur); }
            return;
        }
        if (phase !== "idle") { phase = "idle"; sel = null; hover = hit(cur); }
        else cancel();
    }
    function wheel(up, ctrl) {
        if (!magnifier) { if (up) magnifier = true; return; }
        const size = count * ps;
        if (ctrl) {                                                   // zoom: same size, more or fewer pixels
            const n = Math.max(5, Math.min(35, count + (up ? -2 : 2)));
            ps = Math.max(3, Math.round(size / n)); count = n;
        } else if (up) {
            if (count * ps < 420) count = Math.min(41, count + 2);
        } else if (count <= 5) magnifier = false;
        else count -= 2;
    }
    function key(e) {
        const shift = e.modifiers & Qt.ShiftModifier;
        if (mode === "shot" && paper.key(e)) {
            if (!paper.drawing) hover = hit(cur);
            e.accepted = true; return;
        }
        switch (e.key) {
        case Qt.Key_Escape: cancel(); break;
        case Qt.Key_Return: case Qt.Key_Enter:
            if (mode === "pick") { pickPending = true; askPixel(); }
            else if (sel) finish(sel); else if (hover) finish(hover);
            break;
        case Qt.Key_Space: if (mode !== "pick") finish(Object.assign({ label: "" }, desk)); break;
        case Qt.Key_QuoteLeft: case Qt.Key_AsciiTilde:
            if (mode !== "pick") { const m = monitorUnder(cur); finish(monitorAt(m.name)); } break;
        case Qt.Key_Left: case Qt.Key_Right: case Qt.Key_Up: case Qt.Key_Down: {
            const d = shift ? 10 : 1;
            const x = Math.round(cur.x + (e.key === Qt.Key_Left ? -d : e.key === Qt.Key_Right ? d : 0));
            const y = Math.round(cur.y + (e.key === Qt.Key_Up ? -d : e.key === Qt.Key_Down ? d : 0));
            run(["hyprctl", "dispatch", "hl.dsp.cursor.move({ x = " + x + ", y = " + y + " })"]);
            break;
        }
        case Qt.Key_Shift: case Qt.Key_Control:
            if (phase === "creating") moveTo(cur.x, cur.y, e.modifiers); break;
        default: return;
        }
        e.accepted = true;
    }

    // ---------------------------------------------------------------- results
    function close() {
        frozen = false; busy = false; mode = ""; phase = "idle"; sel = null; hover = null;
        pickPending = false;
        if (pixels.running) pixels.running = false;
        Popup.hold = false;
    }
    function cancel() { close(); run(["rm", "-f", file]); }
    function pickDone() {
        pickPending = false;
        const h = hex;
        close();
        run(["rm", "-f", file]);
        if (h) run([home + "/dotfiles/bin/tools", "color", h]);
    }
    // with drawings, each monitor's frozen image + drawings is rendered and stitched;
    // without, the frozen frame is cropped as is
    function finish(r) {
        if (!r || r.w < 1 || r.h < 1) return;
        if (paper.items.length === 0 || paper.exporting) return save_(r, []);
        if (paper.editing >= 0) paper.commitText("");
        paper.exporting = true; phase = "idle"; sel = r; hover = null;
        const over = mons.filter(m => m.x < r.x + r.w && r.x < m.x + m.w && m.y < r.y + r.h && r.y < m.y + m.h);
        const parts = [];
        let left = over.length;
        over.forEach(m => scenes[m.name].grabToImage(res => {
            const f = tmp + "/drawn-" + m.name + ".png";
            res.saveToFile(f);
            parts.push(f, "+" + (m.x - desk.x) + "+" + (m.y - desk.y));
            if (--left === 0) { paper.exporting = false; save_(r, parts); }
        }));
    }
    function save_(r, parts) {
        const m = mode, src = file;
        const mon = monitorUnder(Qt.point(r.x + r.w / 2, r.y + r.h / 2));
        // rendered monitors are in layout pixels; the frozen frame in image pixels
        const kk = parts.length ? 1 : k;
        const p = Qt.point(Math.floor((r.x - desk.x) * kk), Math.floor((r.y - desk.y) * kk));
        const w = Math.round(r.w * kk), h = Math.round(r.h * kk);
        close();
        busy = true;
        save.target = mon.name;
        save.kind = m;
        save.command = ["bash", "-c", `
            src=$1 geo=$2 kind=$3 dir=$4 tools=$5 size=$6; shift 6
            if [ $# -gt 0 ]; then                    # drawn monitors: file +x+y pairs
                set -- -size "$size" xc:black "$@"
                args=(); while [ $# -gt 0 ]; do case $1 in -size|xc:*) args+=("$1") ;; +*) args+=(-geometry "$1" -composite) ;; *) args+=("$1") ;; esac; shift; done
                magick "\${args[@]}" "$(dirname "$src")/drawn.png" || exit 1
                rm -f "$src" "$(dirname "$src")"/drawn-*.png; src="$(dirname "$src")/drawn.png"
            fi
            if [ "$kind" = shot ] || [ "$kind" = screen ] || [ "$kind" = all ]; then
                mkdir -p "$dir"; out="$dir/Screenshot_$(date +%Y-%m-%d_%H-%M-%S).png"
            else
                out="$(dirname "$src")/area.png"
            fi
            magick "$src" -crop "$geo" +repage "$out" || exit 1
            rm -f "$src"
            case $kind in
                ocr) "$tools" ocr-file "$out"; rm -f "$out" ;;
                qr)  "$tools" qr-file "$out"; rm -f "$out" ;;
                *)   wl-copy --type image/png < "$out" >/dev/null 2>&1; echo "$out" ;;
            esac`, "sh", src, w + "x" + h + "+" + p.x + "+" + p.y, m, saveDir, home + "/dotfiles/bin/tools", desk.w + "x" + desk.h].concat(parts);
        save.running = true;
    }
    Process {
        id: save
        property string target: ""
        property string kind: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim();
                if (out) root.addThumb(out, save.target);
            }
        }
        onExited: code => {
            root.busy = false;
            if (code !== 0) root.run(["notify-send", "-a", "Capture", "Screenshot failed", "Could not crop the capture"]);
        }
    }

    // ---------------------------------------------------------------- thumbnails
    ListModel { id: thumbs }
    function addThumb(path, screen) {
        thumbs.append({ path, screen, stamp: Date.now() });
        while (thumbs.count > 3) thumbs.remove(0);
    }
    property var snapTarget: null
    function snap(path) { if (snapTarget) snapTarget.grabToImage(r => r.saveToFile(path)); }
    function dropThumb(path) {
        for (let i = 0; i < thumbs.count; i++) if (thumbs.get(i).path === path) { thumbs.remove(i); return; }
    }

    // ---------------------------------------------------------------- editor
    property var editor: null
    Component { id: editorC; Editor {} }
    Process {
        id: addProc
        stdout: StdioCollector {
            onStreamFinished: { try { if (root.editor) root.editor.inkObj.items = root.editor.inkObj.items.concat(JSON.parse(text)); } catch (e) { console.warn("capture:", e); } }
        }
    }
    function edit(path) {
        if (editor) editor.visible = false;
        const e = editorC.createObject(root, { path });
        e.finished.connect(() => { if (editor === e) editor = null; e.destroy(); });
        editor = e;
        e.visible = true;
    }

    // ---------------------------------------------------------------- overlay
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            readonly property var mon: root.mons.find(m => m.name === modelData.name) ?? { x: modelData.x, y: modelData.y, w: modelData.width, h: modelData.height }
            readonly property bool here: root.cur.x >= mon.x && root.cur.x < mon.x + mon.w && root.cur.y >= mon.y && root.cur.y < mon.y + mon.h
            readonly property url src: root.frozen ? "file://" + root.file : ""
            readonly property rect clip: Qt.rect((mon.x - root.desk.x) * root.k, (mon.y - root.desk.y) * root.k, mon.w * root.k, mon.h * root.k)

            visible: root.frozen
            anchors { left: true; right: true; top: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-capture"
            // the keyboard follows the cursor, so text can be typed on either monitor
            readonly property bool keyHere: root.cur.x < 0 ? modelData.name === (Hyprland.focusedMonitor?.name ?? "") : here
            WlrLayershell.keyboardFocus: root.frozen && keyHere ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            onVisibleChanged: if (visible) keys.forceActiveFocus()

            Item {
                id: keys
                anchors.fill: parent
                focus: true
                Keys.onPressed: e => root.key(e)
                Keys.onReleased: e => { if ((e.key === Qt.Key_Shift || e.key === Qt.Key_Control) && root.phase === "creating") root.moveTo(root.cur.x, root.cur.y, e.modifiers); }
            }

            Item {
                id: scene
                anchors.fill: parent
                Component.onCompleted: { const m = Object.assign({}, root.scenes); m[win.modelData.name] = scene; root.scenes = m; }
                Image {
                    id: frozenImg
                    anchors.fill: parent
                    source: win.src
                    sourceClipRect: win.clip
                    smooth: true
                    asynchronous: false
                }
                Board {
                    anchors.fill: parent
                    ink: paper
                    origin: Qt.point(win.mon.x, win.mon.y)
                    source: frozenImg
                    active: root.inking
                    keyTarget: keys
                }
            }

            // dim everything but the hovered window or the selection
            Item {
                id: dim
                anchors.fill: parent
                readonly property var r: root.mode === "pick" || root.inking ? null : root.focusRect
                readonly property real lx: r ? Math.max(0, Math.min(width, r.x - win.mon.x)) : 0
                readonly property real ly: r ? Math.max(0, Math.min(height, r.y - win.mon.y)) : 0
                readonly property real rx: r ? Math.max(0, Math.min(width, r.x + r.w - win.mon.x)) : 0
                readonly property real ry: r ? Math.max(0, Math.min(height, r.y + r.h - win.mon.y)) : 0
                readonly property bool cut: r !== null && rx > lx && ry > ly
                readonly property color shade: Qt.rgba(0, 0, 0, root.mode === "pick" || paper.exporting ? 0 : root.inking ? 0.08 : 0.32)
                Rectangle { color: dim.shade; width: parent.width; height: dim.cut ? dim.ly : parent.height }
                Rectangle { visible: dim.cut; color: dim.shade; y: dim.ry; width: parent.width; height: parent.height - dim.ry }
                Rectangle { visible: dim.cut; color: dim.shade; y: dim.ly; width: dim.lx; height: dim.ry - dim.ly }
                Rectangle { visible: dim.cut; color: dim.shade; x: dim.rx; y: dim.ly; width: parent.width - dim.rx; height: dim.ry - dim.ly }
                Rectangle {                                       // outline, just outside the area
                    visible: dim.cut && !paper.exporting
                    x: dim.lx - 1; y: dim.ly - 1; width: dim.rx - dim.lx + 2; height: dim.ry - dim.ly + 2
                    color: root.sel ? "transparent" : Qt.alpha(Theme.c.accent, 0.06)
                    border.width: 1
                    border.color: root.sel ? Theme.c.accent : Qt.alpha(Theme.c.accent, 0.75)
                }
            }

            // size label under the area (above it near the bottom edge)
            Rectangle {
                id: sizeTag
                readonly property var r: dim.r
                visible: r !== null && win.here && root.mode !== "pick"
                color: Qt.alpha(Theme.c.surface, 0.92)
                border.width: 1; border.color: Theme.c.border
                width: sizeText.implicitWidth + 16; height: 24
                x: r ? Math.max(4, Math.min(win.width - width - 4, r.x - win.mon.x)) : 0
                y: {
                    if (!r) return 0;
                    const below = r.y + r.h - win.mon.y + 6;
                    return below + height < win.height - 4 ? below : Math.max(4, r.y - win.mon.y - height - 6);
                }
                Text {
                    id: sizeText
                    anchors.centerIn: parent
                    text: sizeTag.r ? (root.sel ? "" : sizeTag.r.label + "   ") + Math.round(sizeTag.r.w * root.k) + " x " + Math.round(sizeTag.r.h * root.k) : ""
                    color: Theme.c.text
                    font { family: Style.font; pixelSize: 12; weight: 600 }
                }
            }

            // magnifier and readout, beside the cursor
            Rectangle {
                id: loupe
                readonly property int size: root.count * root.ps
                readonly property real px: root.cur.x - win.mon.x
                readonly property real py: root.cur.y - win.mon.y
                visible: win.here && (root.magnifier || root.mode === "pick") && !paper.exporting
                width: Math.max(size, readout.implicitWidth + 16) + 2
                height: (root.magnifier ? size + 1 : 0) + 30
                x: px + 20 + width < win.width ? px + 20 : px - 20 - width
                y: py + 20 + height < win.height ? py + 20 : py - 20 - height
                color: Theme.c.surface
                border.width: 1; border.color: Theme.c.border

                Item {
                    id: lens
                    visible: root.magnifier
                    x: 1 + (parent.width - 2 - width) / 2; y: 1
                    width: loupe.size; height: loupe.size
                    clip: true
                    readonly property int cx: Math.floor(loupe.px * root.k)
                    readonly property int cy: Math.floor(loupe.py * root.k)
                    readonly property int r: (root.count - 1) / 2
                    Rectangle { anchors.fill: parent; color: Theme.c.bg }
                    Image {
                        source: win.src
                        sourceClipRect: win.clip
                        smooth: false
                        mipmap: false
                        width: win.clip.width * root.ps
                        height: win.clip.height * root.ps
                        x: -(lens.cx - lens.r) * root.ps
                        y: -(lens.cy - lens.r) * root.ps
                    }
                    Repeater {                                    // pixel grid
                        model: root.count - 1
                        Rectangle { required property int index; x: (index + 1) * root.ps; width: 1; height: lens.height; color: Qt.rgba(0, 0, 0, 0.18) }
                    }
                    Repeater {
                        model: root.count - 1
                        Rectangle { required property int index; y: (index + 1) * root.ps; height: 1; width: lens.width; color: Qt.rgba(0, 0, 0, 0.18) }
                    }
                    Rectangle {                                   // the pixel under the cursor
                        x: lens.r * root.ps - 1; y: lens.r * root.ps - 1
                        width: root.ps + 2; height: root.ps + 2
                        color: "transparent"; border.width: 1; border.color: Theme.c.accent
                    }
                }
                Row {
                    id: readout
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 7 }
                    spacing: 8
                    Rectangle {
                        width: 14; height: 14; anchors.verticalCenter: parent.verticalCenter
                        color: root.hex || "transparent"; border.width: 1; border.color: Theme.c.border
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.hex || "..."
                        color: Theme.c.text
                        font { family: Style.mono; pixelSize: 12; weight: 600 }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.floor((root.cur.x - root.desk.x) * root.k) + ", " + Math.floor((root.cur.y - root.desk.y) * root.k)
                        color: Theme.c.textMute
                        font { family: Style.mono; pixelSize: 12 }
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                // while drawing, left clicks go through to the drawings below
                acceptedButtons: root.inking ? (Qt.RightButton | Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton) : Qt.AllButtons
                cursorShape: Qt.CrossCursor
                onPositionChanged: m => root.moveTo(win.mon.x + m.x, win.mon.y + m.y, m.modifiers)
                onPressed: m => {
                    root.moveTo(win.mon.x + m.x, win.mon.y + m.y, m.modifiers);
                    if (m.button === Qt.LeftButton) root.pressAt(win.mon.x + m.x, win.mon.y + m.y);
                    else if (m.button === Qt.RightButton) root.rightClick();
                    else if (m.button === Qt.BackButton && root.mode !== "pick") root.finish(Object.assign({ label: "" }, root.desk));
                    else if (m.button === Qt.ForwardButton && root.mode !== "pick") root.finish(root.monitorAt(win.mon.name));
                }
                onReleased: m => { if (m.button === Qt.LeftButton) root.release(); }
                onWheel: w => root.wheel(w.angleDelta.y > 0, w.modifiers & Qt.ControlModifier)
            }

            // drawing tools, top centre of the monitor the capture started on
            Rectangle {
                id: toolbox
                visible: root.mode === "shot" && win.modelData.name === root.toolbarMon && !paper.exporting
                anchors.horizontalCenter: parent.horizontalCenter
                y: Style.barHeight + 14
                width: tb.width + 16; height: tb.height + 12
                color: Qt.alpha(Theme.c.surface, 0.94)
                border.width: 1; border.color: Theme.c.border
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true }   // clicks stop here
                Toolbar {
                    id: tb
                    ink: paper
                    anchors.centerIn: parent
                }
            }
            Rectangle {
                visible: toolbox.visible && text.text !== ""
                anchors { horizontalCenter: toolbox.horizontalCenter; top: toolbox.bottom; topMargin: 6 }
                width: text.implicitWidth + 16; height: 24
                color: Qt.alpha(Theme.c.surface, 0.94)
                border.width: 1; border.color: Theme.c.border
                Text {
                    id: text
                    anchors.centerIn: parent
                    text: tb.tip || (paper.drawing ? paper.defs[paper.tool].tip + "   V to select an area" : "")
                    color: Theme.c.textDim
                    font { family: Style.font; pixelSize: 12; weight: 500 }
                }
            }
        }
    }

    // thumbnails in the bottom right, macOS style: drag one into any app, click to edit
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: tray
            required property var modelData
            screen: modelData
            visible: stack.count > 0 && !root.busy && !root.frozen
            anchors { right: true; bottom: true }
            margins { right: 16; bottom: 16 }
            implicitWidth: 260
            implicitHeight: Math.max(1, col.implicitHeight)
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-shot"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Column {
                id: col
                Component.onCompleted: if (tray.modelData.name === (Hyprland.focusedMonitor?.name ?? "")) root.snapTarget = col
                width: parent.width
                spacing: 10
                Repeater {
                    id: stack
                    model: thumbs
                    Thumb {
                        required property string path
                        required property string screen
                        shot: path
                        visible: screen === tray.modelData.name
                        width: col.width
                        onDismissed: root.dropThumb(path)
                        onEdit: root.edit(path)
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "capture"
        function start(mode: string): void { root.start(mode); }
        function cancel(): void { root.cancel(); }
        // a thumbnail for any image (on the focused monitor)
        function thumb(path: string): void { root.addThumb(path, Hyprland.focusedMonitor?.name ?? ""); }
        function snapshot(path: string): void { root.snap(path); }
        // draw on an image (saves over it)
        function edit(path: string): void { root.edit(path); }
        // for scripts and testing: add annotations (a file with a JSON list) to the open editor, render it
        function editorAdd(file: string): void { addProc.command = ["cat", file]; addProc.running = true; }
        function editorShot(path: string): void { if (root.editor) root.editor.shot(path); }
        function editorClose(): void { if (root.editor) root.editor.visible = false; }
        function status(): string {
            return "mode " + (root.mode || "-") + "   frozen " + root.frozen + "   busy " + root.busy + "   thumbs " + thumbs.count
                 + "   monitors " + root.mons.map(m => m.name + " " + m.x + "," + m.y + " " + m.w + "x" + m.h).join(", ");
        }
    }
}
