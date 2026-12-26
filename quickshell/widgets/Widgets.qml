// Desktop widgets (macOS style): placed on a grid per monitor, layout saved to
// config/widgets.json (outside the Quickshell folder: writes there would
// reload the whole shell). Edit mode (SUPER+W, or IPC) lets you drag, resize,
// add and remove them.
//   qs ipc call widgets edit        toggle edit mode
import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme
import qs.bar

Scope {
    id: root
    property bool editing: false
    property string dragging: ""                // id of the widget being dragged
    property string hover: ""                   // "<id>:size" / "<id>:remove" under the pointer
    onEditingChanged: { dragging = ""; hover = ""; }

    function cycleSize(w, screen) {
        const sz = types[w.type].sizes;
        const next = sz[(sz.indexOf(w.size) + 1) % sz.length];
        const d = sizes[next];
        const c = Math.min(w.col, cols(screen) - d[0]);
        const r = Math.min(w.row, rows(screen) - d[1]);
        if (!occupied(screen.name, c, r, d[0], d[1], w.id))
            update(w.id, { size: next, col: c, row: r });
    }

    // grid: cells of `cell` px, `gap` apart, `margin` from the screen edges
    readonly property int cell: 88
    readonly property int gap: 16
    readonly property int margin: 40
    readonly property var sizes: ({ s: [2, 2], m: [4, 2], l: [4, 4], w: [10, 3] })   // w: wide, under a row of two m
    readonly property var types: WidgetTypes.types     // per type: sizes, styles, frames
    function styleOf(w) { const t = types[w.type]; return t.styles.includes(w.style) ? w.style : t.styles[0]; }
    function frameOf(w) { return types[w.type]?.frames[styleOf(w)] ?? "glass"; }
    // edit buttons, right to left
    function parts(w) {
        const t = types[w.type], out = ["remove"];
        if (t.sizes.length > 1) out.push("size");
        if (t.styles.length > 1) out.push("style");
        return out;
    }
    function cycleStyle(w) {
        const st = types[w.type].styles;
        update(w.id, { style: st[(st.indexOf(styleOf(w)) + 1) % st.length] });
    }

    function cols(screen) { return Math.floor((screen.width - 2 * margin + gap) / (cell + gap)); }
    function rows(screen) { return Math.floor((screen.height - Style.barHeight - 2 * margin + gap) / (cell + gap)); }
    function px(n) { return n * cell + (n - 1) * gap; }
    function cellX(c) { return margin + c * (cell + gap); }
    function cellY(r) { return Style.barHeight + margin + r * (cell + gap); }

    // ---------------------------------------------------------------- layout
    property var layout: []

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/dotfiles/config/widgets.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
    }
    Component.onCompleted: {
        let l = null;
        try { l = JSON.parse(file.text()); } catch (e) {}
        layout = Array.isArray(l) ? l : defaults();
        if (!Array.isArray(l)) save();
    }
    function defaults() {
        const big = Quickshell.screens.slice().sort((a, b) => b.width - a.width)[0];
        if (!big) return [];
        const c = cols(big), r = rows(big);
        return [
            { id: "clock", type: "clock", screen: big.name, col: c - 4, row: r - 2, size: "m" },
            { id: "music", type: "nowplaying", screen: big.name, col: c - 4, row: r - 4, size: "m" },
            { id: "sun", type: "sun", screen: big.name, col: c - 2, row: r - 6, size: "s" },
            { id: "sys", type: "system", screen: big.name, col: c - 4, row: r - 6, size: "s" },
        ];
    }
    function save() { file.setText(JSON.stringify(layout, null, 2) + "\n"); }

    function update(id, changes) {
        layout = layout.map(w => w.id === id ? Object.assign({}, w, changes) : w);
        save();
    }
    function remove(id) {
        layout = layout.filter(w => w.id !== id);
        save();
    }
    function occupied(screenName, c, r, w, h, exceptId) {
        for (const o of layout) {
            if (o.screen !== screenName || o.id === exceptId) continue;
            const d = sizes[o.size];
            if (c < o.col + d[0] && c + w > o.col && r < o.row + d[1] && r + h > o.row) return true;
        }
        return false;
    }
    // first free spot from the bottom right, else top left
    function add(type, screen) {
        const size = types[type].sizes[0], d = sizes[size];
        for (let r = rows(screen) - d[1]; r >= 0; r--)
            for (let c = cols(screen) - d[0]; c >= 0; c--)
                if (!occupied(screen.name, c, r, d[0], d[1], "")) {
                    layout = layout.concat([{ id: type + "-" + Date.now(), type: type,
                                              screen: screen.name, col: c, row: r, size: size }]);
                    save();
                    return;
                }
    }

    // ---------------------------------------------------------------- views
    Variants {
        id: windows
        model: root.layout
        WidgetWindow { host: root }
    }
    Variants {
        model: Quickshell.screens
        EditOverlay { host: root }
    }

    IpcHandler {
        target: "widgets"
        function edit(): void { root.editing = !root.editing; }
        function setEdit(on: bool): void { root.editing = on; }
        function setStyle(id: string, style: string): void { root.update(id, { style: style }); }
        function setSize(id: string, size: string): void { root.update(id, { size: size }); }
        function add(type: string, screen: string): void {
            const s = Quickshell.screens.find(x => x.name === screen);
            if (s && root.types[type]) root.add(type, s);
        }
        function remove(id: string): void { root.remove(id); }
        function move(id: string, col: int, row: int): void { root.update(id, { col: col, row: row }); }
        function debug(): string {
            const out = [];
            for (let i = 0; i < windows.instances.length; i++) out.push(windows.instances[i].debugInfo());
            return out.join("\n");
        }
        function list(): string {
            return root.layout.map(w => w.id + "   " + w.type + "   " + w.screen + "   " + w.col + "," + w.row
                                        + "   " + w.size + "   " + root.styleOf(w)).join("\n");
        }
        // render each widget to <prefix>-<id>.png (checks without screenshots)
        function snapshot(prefix: string): void {
            for (let i = 0; i < windows.instances.length; i++) windows.instances[i].snapshot(prefix);
        }
    }
}
