// Drawing state shared by the capture overlay (every monitor) and the editor:
// the annotations, the tool, colour and size, undo and redo. Coordinates are
// the owner's: layout pixels on the overlay, image pixels in the editor.
import QtQuick

QtObject {
    id: ink

    readonly property var defs: ({
        area: { key: "V", glyph: "\u{F0A6D}", tip: "Select an area or a window" },
        select: { key: "V", glyph: "\u{F01BF}", tip: "Select and move" },
        arrow: { key: "A", glyph: "\u{F005C}", tip: "Arrow" },
        rect: { key: "R", glyph: "\u{F0E5F}", tip: "Rectangle" },
        ellipse: { key: "E", glyph: "\u{F0EA1}", tip: "Ellipse" },
        pen: { key: "P", glyph: "\u{F0F49}", tip: "Pen" },
        text: { key: "T", glyph: "\u{F0284}", tip: "Text" },
        step: { key: "N", glyph: "\u{F0CA1}", tip: "Numbered step" },
        highlight: { key: "H", glyph: "\u{F0652}", tip: "Highlight" },
        blur: { key: "B", glyph: "\u{F00B5}", tip: "Blur" },
        pixel: { key: "X", glyph: "\u{F013A}", tip: "Pixelate" },
        erase: { key: "S", glyph: "\u{F01FE}", tip: "Smart eraser: fills with the colour where you start" },
        crop: { key: "C", glyph: "\u{F019E}", tip: "Crop" },
    })
    property var tools: []                       // the ids offered, in order
    property string tool: tools[0] ?? "arrow"
    readonly property var colours: ["#e5484d", "#f5c542", "#46a758", "#3e8ed0", "#ff7a1a", "#ffffff", "#161210"]
    property color colour: colours[0]
    property int size: 1
    property real unit: 1                        // bigger images, thicker strokes
    readonly property real stroke: [3, 5, 9][size] * unit
    readonly property real fontPx: [18, 26, 38][size] * unit
    property var bounds: null                    // { x, y, w, h }: points are kept inside
    property var sample: null                    // p => "#rrggbb", for the eraser

    property var items: []
    property var crop: null
    property var undos: []
    property var redos: []
    property int selected: -1
    property int editing: -1                     // index of the text being typed
    property var draft: null
    property bool exporting: false
    property bool dirty: false
    readonly property bool drawing: tool !== "area"
    readonly property int nextStep: items.filter(i => i.type === "step").length + 1

    signal typing()                              // a text was placed: focus the typer

    function reset() { items = []; crop = null; undos = []; redos = []; selected = -1; editing = -1; draft = null; dirty = false; }
    function snapshot() { return JSON.stringify({ items, crop }); }
    function restore(t) { const o = JSON.parse(t); items = o.items; crop = o.crop; selected = -1; }
    function remember() { undos = undos.concat([snapshot()]).slice(-100); redos = []; dirty = true; }
    function undo() { if (!undos.length) return; editing = -1; redos = redos.concat([snapshot()]); restore(undos[undos.length - 1]); undos = undos.slice(0, -1); }
    function redo() { if (!redos.length) return; undos = undos.concat([snapshot()]); restore(redos[redos.length - 1]); redos = redos.slice(0, -1); }

    function bbox(d) {
        switch (d.type) {
        case "pen": {
            const xs = d.points.map(p => p[0]), ys = d.points.map(p => p[1]);
            return { x: Math.min(...xs) - d.w, y: Math.min(...ys) - d.w, w: Math.max(...xs) - Math.min(...xs) + d.w * 2, h: Math.max(...ys) - Math.min(...ys) + d.w * 2 };
        }
        case "text": {
            const lines = (d.text || " ").split("\n");
            return { x: d.x, y: d.y, w: Math.max(...lines.map(l => l.length)) * d.fs * 0.58 + 4, h: lines.length * d.fs * 1.25 };
        }
        case "step": { const r = d.fs * 0.75; return { x: d.x - r, y: d.y - r, w: r * 2, h: r * 2 }; }
        default: return { x: Math.min(d.x1, d.x2), y: Math.min(d.y1, d.y2), w: Math.abs(d.x2 - d.x1), h: Math.abs(d.y2 - d.y1) };
        }
    }
    function hitAt(p) {
        for (let i = items.length - 1; i >= 0; i--) {
            const b = bbox(items[i]), m = 8 * unit;
            if (p.x >= b.x - m && p.x <= b.x + b.w + m && p.y >= b.y - m && p.y <= b.y + b.h + m) return i;
        }
        return -1;
    }
    function moved(d, dx, dy) {
        const o = Object.assign({}, d);
        if (o.points) o.points = o.points.map(p => [p[0] + dx, p[1] + dy]);
        if (o.x !== undefined) { o.x += dx; o.y += dy; }
        if (o.x1 !== undefined) { o.x1 += dx; o.x2 += dx; o.y1 += dy; o.y2 += dy; }
        return o;
    }
    function clampP(p) {
        if (!bounds) return p;
        return Qt.point(Math.max(bounds.x, Math.min(bounds.x + bounds.w, p.x)), Math.max(bounds.y, Math.min(bounds.y + bounds.h, p.y)));
    }
    function commitText(t) {
        if (editing < 0) return;
        const i = editing;
        editing = -1;
        const list = items.slice();
        if ((t ?? "").trim() === "") list.splice(i, 1); else list[i] = Object.assign({}, list[i], { text: t });
        items = list;
    }
    function removeSelected() {
        if (selected < 0) return;
        remember(); const l = items.slice(); l.splice(selected, 1); items = l; selected = -1;
    }

    // ---------------------------------------------------------------- pointer
    property point from
    property point lastP
    function press(raw, mods) {
        const p = clampP(raw);
        from = p; lastP = p;
        const t = tool, c = colour.toString(), w = stroke;
        if (t === "select") {
            selected = hitAt(p);
            if (selected >= 0) remember();
        } else if (t === "text") {
            remember();
            items = items.concat([{ type: "text", x: p.x, y: p.y - fontPx * 0.6, text: "", c, fs: fontPx }]);
            editing = items.length - 1;
            typing();
        } else if (t === "step") {
            remember();
            items = items.concat([{ type: "step", x: p.x, y: p.y, n: nextStep, c, fs: fontPx }]);
        } else if (t === "pen") {
            draft = { type: "pen", points: [[p.x, p.y]], c, w };
        } else if (t === "erase") {
            draft = { type: "erase", x1: p.x, y1: p.y, x2: p.x, y2: p.y, c: sample ? (sample(p) || c) : c, w };
        } else {
            draft = { type: t, x1: p.x, y1: p.y, x2: p.x, y2: p.y, c, w };
        }
    }
    function move(raw, mods) {
        const p = clampP(raw);
        if (tool === "select" && selected >= 0) {
            const l = items.slice();
            l[selected] = moved(l[selected], p.x - lastP.x, p.y - lastP.y);
            items = l;
        } else if (draft) {
            const d = Object.assign({}, draft);
            if (d.type === "pen") d.points = d.points.concat([[p.x, p.y]]);
            else if (mods & Qt.ShiftModifier && d.type !== "arrow") {          // square / circle
                const s = Math.max(Math.abs(p.x - from.x), Math.abs(p.y - from.y));
                d.x2 = from.x + (p.x < from.x ? -s : s); d.y2 = from.y + (p.y < from.y ? -s : s);
            } else { d.x2 = p.x; d.y2 = p.y; }
            draft = d;
        }
        lastP = p;
    }
    function release() {
        const d = draft;
        draft = null;
        if (!d) return;
        const b = bbox(d);
        if (d.type === "crop") {
            remember();
            crop = b.w > 4 && b.h > 4 ? { x: Math.round(b.x), y: Math.round(b.y), w: Math.round(b.w), h: Math.round(b.h) } : null;
            return;
        }
        if (d.type === "pen" ? d.points.length < 2 : Math.hypot(b.w, b.h) < 4) return;
        remember();
        items = items.concat([d]);
    }

    // tool letters, 1-3 for the size, undo / redo, Delete. True when used.
    function key(e) {
        const ctrl = e.modifiers & Qt.ControlModifier, shift = e.modifiers & Qt.ShiftModifier;
        if (ctrl && e.key === Qt.Key_Z) { shift ? redo() : undo(); return true; }
        if (ctrl && e.key === Qt.Key_Y) { redo(); return true; }
        if (ctrl) return false;
        if ((e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) && selected >= 0) { removeSelected(); return true; }
        if (e.key >= Qt.Key_1 && e.key <= Qt.Key_3) { size = e.key - Qt.Key_1; return true; }
        const id = tools.find(t => defs[t].key.charCodeAt(0) === e.key);
        if (!id) return false;
        tool = id; selected = -1;
        return true;
    }
}
