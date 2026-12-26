// App launcher (SUPER+R): a search bar centred near the top of the focused screen.
// Fuzzy matches names, then generic names, keywords and descriptions; apps you
// launch often rank higher (counts in ~/.local/state/launcher.json). Results are
// reordered in place, so rows glide to their new spots as you type.
//   %  window moves (snap halves and quarters, maximize, centre, other monitor, ...)
//   !  tools (colour picker, OCR, QR, screenshots, clipboard history)
//   =  calculator     >  run a command in a terminal
//   Up/Down or Tab: move   Enter: launch   Esc or click outside: close
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.theme
import qs.bar

Scope {
    id: root
    property bool open: false
    property string query: ""
    readonly property int maxRows: 8
    readonly property int rowH: 54
    readonly property int panelW: 660

    // ---------------------------------------------------------------- usage
    FileView {
        id: usageFile
        path: Quickshell.env("HOME") + "/.local/state/launcher.json"
        printErrors: false
        atomicWrites: true
        onLoaded: { try { root.usage = JSON.parse(text()); } catch (e) { root.usage = {}; } }
    }
    property var usage: ({})
    function used(id) {
        const u = Object.assign({}, usage);
        u[id] = (u[id] ?? 0) + 1;
        usage = u;
        usageFile.setText(JSON.stringify(u));
    }

    // ---------------------------------------------------------------- matching
    readonly property var apps: DesktopEntries.applications.values.filter(a => !a.noDisplay)

    // 0 = no match. Name hits beat everything else; usage breaks ties.
    function fuzzy(q, s) {               // subsequence with bonuses for word starts and runs
        let si = 0, score = 0, run = 0;
        for (const ch of q) {
            const j = s.indexOf(ch, si);
            if (j < 0) return 0;
            const wordStart = j === 0 || " -_.".includes(s[j - 1]);
            run = j === si ? run + 1 : 0;
            score += 1 + (wordStart ? 3 : 0) + run * 2 - Math.min(3, (j - si) * 0.2);
            si = j + 1;
        }
        return score;
    }
    function score(q, a) {
        const name = a.name.toLowerCase();
        let s = 0;
        if (name === q) s = 1000;
        else if (name.startsWith(q)) s = 800 - name.length;
        else if (name.split(/[\s\-_.]+/).some(w => w.startsWith(q))) s = 600 - name.length;
        else if (name.includes(q)) s = 400 - name.indexOf(q);
        else {
            const f = fuzzy(q, name);
            if (f > q.length * 2) s = 200 + f * 4;
        }
        if (!s) {
            const extra = [a.genericName, ...(a.keywords ?? []), a.comment, a.id].join(" ").toLowerCase();
            if (extra.includes(q)) s = 120;
            else if (q.length > 2 && fuzzy(q, extra) > q.length * 3) s = 40;
        }
        return s ? s + Math.log2(1 + (usage[a.id] ?? 0)) * 25 : 0;
    }
    // ---------------------------------------------------------------- calculator
    // A small recursive-descent parser: + - * / % ^, brackets, unary minus,
    // functions and constants. Returns null for anything that isn't complete maths.
    function calc(src) {
        const t = src.replace(/,/g, ".").replace(/\s+/g, "").replace(/×/g, "*").replace(/÷/g, "/");
        let i = 0;
        const fns = { sqrt: Math.sqrt, sin: Math.sin, cos: Math.cos, tan: Math.tan, abs: Math.abs,
                      log: Math.log10, ln: Math.log, round: Math.round, floor: Math.floor, ceil: Math.ceil };
        const consts = { pi: Math.PI, e: Math.E };
        function peek() { return t[i]; }
        function expr() {                     // + -
            let v = term();
            while (peek() === "+" || peek() === "-") { const op = t[i++]; const r = term(); v = op === "+" ? v + r : v - r; }
            return v;
        }
        function term() {                     // * / %
            let v = power();
            while (peek() === "*" || peek() === "/" || peek() === "%") {
                const op = t[i++]; const r = power();
                v = op === "*" ? v * r : op === "/" ? v / r : v % r;
            }
            return v;
        }
        function power() {                    // ^ (right-associative)
            const b = unary();
            if (peek() === "^") { i++; return Math.pow(b, power()); }
            return b;
        }
        function unary() {
            if (peek() === "-") { i++; return -unary(); }
            if (peek() === "+") { i++; return unary(); }
            return atom();
        }
        function atom() {
            if (peek() === "(") { i++; const v = expr(); if (t[i++] !== ")") throw 0; return v; }
            const num = /^(\d+\.?\d*|\.\d+)/.exec(t.slice(i));
            if (num) { i += num[0].length; return parseFloat(num[0]); }
            const id = /^[a-z]+/i.exec(t.slice(i));
            if (id) {
                const n = id[0].toLowerCase(); i += id[0].length;
                if (n in consts) return consts[n];
                if (n in fns && peek() === "(") { i++; const v = expr(); if (t[i++] !== ")") throw 0; return fns[n](v); }
            }
            throw 0;
        }
        try {
            const v = expr();
            return i === t.length && isFinite(v) ? v : null;
        } catch (e) { return null; }
    }
    function looksLikeMath(q) {
        if (q.startsWith("=")) return true;
        return /^[\d\s.,()+\-*\/%^×÷]+$/.test(q) && /[\d)]\s*[+\-*\/%^×÷]\s*[\d(.-]/.test(q)
            || /^(sqrt|sin|cos|tan|log|ln|abs|round|floor|ceil)\(/.test(q);
    }
    function fmt(v) {
        const r = Math.round(v * 1e10) / 1e10;
        return Math.abs(r) >= 1e15 || (r !== 0 && Math.abs(r) < 1e-6) ? r.toExponential(6) : String(r);
    }

    // ---------------------------------------------------------------- open windows
    readonly property var windows: Hyprland.toplevels.values
        .map(t => t.lastIpcObject).filter(o => o && o.address && o.mapped !== false)
    function windowMatches(q, o, matchedApps) {
        const cls = (o.class || "").toLowerCase(), title = (o.title || "").toLowerCase();
        if (cls.includes(q) || title.includes(q)) return true;
        return matchedApps.some(a => [a.id, a.startupClass, a.name].some(x => x && x.toLowerCase() === cls));
    }

    // ---------------------------------------------------------------- actions
    // window moves act on the focused window; geometry is the focused monitor minus
    // what the bar reserves
    readonly property var winActions: [
        { id: "left", title: "Snap left", sub: "Left half of the screen", glyph: "\u{F10AA}" },
        { id: "right", title: "Snap right", sub: "Right half of the screen", glyph: "\u{F10AB}" },
        { id: "top", title: "Snap top", sub: "Top half of the screen", glyph: "\u{F1513}" },
        { id: "bottom", title: "Snap bottom", sub: "Bottom half of the screen", glyph: "\u{F10A9}" },
        { id: "tl", title: "Snap top left", sub: "Top left quarter", glyph: "\u{F005B}" },
        { id: "tr", title: "Snap top right", sub: "Top right quarter", glyph: "\u{F005C}" },
        { id: "bl", title: "Snap bottom left", sub: "Bottom left quarter", glyph: "\u{F0042}" },
        { id: "br", title: "Snap bottom right", sub: "Bottom right quarter", glyph: "\u{F0043}" },
        { id: "max", title: "Maximize", sub: "Fill the screen under the bar", glyph: "\u{F004C}" },
        { id: "comfy", title: "Comfortable size", sub: "Two thirds of the screen, centred", glyph: "\u{F05B2}" },
        { id: "center", title: "Centre", sub: "Keep the size, move to the middle", glyph: "\u{F02F1}" },
        { id: "other", title: "Other monitor", sub: "Move to the other screen", glyph: "\u{F0379}" },
        { id: "float", title: "Float or tile", sub: "Toggle between floating and the tiling layout", glyph: "\u{F0BCC}" },
        { id: "pin", title: "Pin", sub: "Keep on top, on every workspace", glyph: "\u{F0403}" },
        { id: "full", title: "Fullscreen", sub: "Toggle fullscreen", glyph: "\u{F0293}" },
    ]
    readonly property var tools: [
        { id: "pick", title: "Colour picker", sub: "Pick a colour on screen, copy its hex", glyph: "\u{F020A}", keys: "color eyedropper hex" },
        { id: "ocr", title: "Copy text from screen", sub: "Select an area, copy the text in it (OCR)", glyph: "\u{F113A}", keys: "ocr read" },
        { id: "qr", title: "Scan QR code", sub: "Select a QR code or barcode, copy what it says", glyph: "\u{F0433}", keys: "barcode" },
        { id: "clip", title: "Clipboard history", sub: "Search and copy past clipboard entries", glyph: "\u{F0A38}", keys: "paste" },
        { id: "shot", title: "Screenshot area", sub: "Select an area or a window", glyph: "\u{F0E51}", keys: "capture" },
        { id: "shotscreen", title: "Screenshot this monitor", sub: "The monitor under the cursor", glyph: "\u{F0E51}", keys: "capture" },
        { id: "shotall", title: "Screenshot everything", sub: "Both monitors", glyph: "\u{F0E51}", keys: "capture" },
        { id: "night", title: "Night light on or off", sub: "Toggle the warm screen at night", glyph: "\u{F0594}", keys: "hyprsunset warm" },
        { id: "mute", title: "Discord mute", sub: "Toggle your microphone in Discord", glyph: "\u{F036D}", keys: "mic" },
        { id: "deafen", title: "Discord deafen", sub: "Toggle deafen in Discord", glyph: "\u{F07CE}", keys: "headphones" },
    ]
    function listFor(list, kind, rest) {
        const q = rest.trim().toLowerCase();
        return list.map(a => ({ a, s: q ? Math.max(fuzzy(q, a.title.toLowerCase()) * 2, fuzzy(q, (a.sub + " " + (a.keys ?? "")).toLowerCase())) : 1 }))
                   .filter(x => x.s > 0)
                   .sort((x, y) => y.s - x.s)
                   .slice(0, maxRows)
                   .map(x => ({ key: kind + ":" + x.a.id, kind, id: x.a.id, title: x.a.title, sub: x.a.sub,
                                glyph: x.a.glyph, hint: "Enter" }));
    }

    // clipboard history (cliphist), loaded when its list opens
    property var clips: []
    Process {
        id: clipList
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.clips = text.split("\n").filter(l => l).slice(0, 300).map(l => {
                const t = l.indexOf("\t");
                const body = l.slice(t + 1);
                const img = body.match(/^\[\[ binary data .*?(png|jpeg|jpg|webp|gif|bmp) (\d+x\d+) \]\]$/);
                return { id: l.slice(0, t), text: img ? "Image   " + img[2] : body.replace(/\s+/g, " ").trim(), image: !!img };
            })
        }
    }
    function clipResults(rest) {
        const q = rest.trim().toLowerCase();
        return clips.filter(c => !q || c.text.toLowerCase().includes(q)).slice(0, maxRows).map(c => ({
            key: "clip:" + c.id, kind: "clip", id: c.id, title: c.text, sub: c.image ? "Image" : "",
            glyph: c.image ? "\u{F02E9}" : "\u{F0A38}", hint: "Copy" }));
    }

    function area() {
        const m = Hyprland.focusedMonitor?.lastIpcObject ?? {};
        const r = m.reserved ?? [0, 0, 0, 0], sc = m.scale || 1;
        return { x: (m.x ?? 0) + r[0], y: (m.y ?? 0) + r[1],
                 w: Math.round((m.width ?? 1920) / sc) - r[0] - r[2], h: Math.round((m.height ?? 1080) / sc) - r[1] - r[3] };
    }
    function hypr(cmds) {      // several Lua dispatches, in order
        run(["sh", "-c", cmds.map(c => "hyprctl dispatch '" + c + "' >/dev/null").join(" && ")]);
    }
    function place(x, y, w, h) {
        const c = [];
        if (!(Hyprland.activeToplevel?.lastIpcObject?.floating ?? true)) c.push('hl.dsp.window.float({ action = "toggle" })');
        c.push("hl.dsp.window.resize({ x = " + Math.round(w) + ", y = " + Math.round(h) + " })");
        c.push("hl.dsp.window.move({ x = " + Math.round(x) + ", y = " + Math.round(y) + " })");
        hypr(c);
    }
    function winAction(id) {
        const a = area(), hw = a.w / 2, hh = a.h / 2;
        switch (id) {
        case "left": return place(a.x, a.y, hw, a.h);
        case "right": return place(a.x + hw, a.y, hw, a.h);
        case "top": return place(a.x, a.y, a.w, hh);
        case "bottom": return place(a.x, a.y + hh, a.w, hh);
        case "tl": return place(a.x, a.y, hw, hh);
        case "tr": return place(a.x + hw, a.y, hw, hh);
        case "bl": return place(a.x, a.y + hh, hw, hh);
        case "br": return place(a.x + hw, a.y + hh, hw, hh);
        case "max": return place(a.x, a.y, a.w, a.h);
        case "comfy": return place(a.x + a.w / 6, a.y + a.h / 8, a.w * 2 / 3, a.h * 3 / 4);
        case "center": {
            const t = Hyprland.activeToplevel?.lastIpcObject, sz = t?.size ?? [a.w * 2 / 3, a.h * 3 / 4];
            return place(a.x + (a.w - sz[0]) / 2, a.y + (a.h - sz[1]) / 2, sz[0], sz[1]);
        }
        case "other": {
            const o = Hyprland.monitors.values.find(m => m !== Hyprland.focusedMonitor);
            if (o?.activeWorkspace) hypr(["hl.dsp.window.move({ workspace = " + o.activeWorkspace.id + " })"]);
            return;
        }
        case "float": return hypr(['hl.dsp.window.float({ action = "toggle" })']);
        case "pin": return hypr(["hl.dsp.window.pin()"]);
        case "full": return hypr(["hl.dsp.window.fullscreen()"]);
        }
    }
    function tool(id) {
        const bin = Quickshell.env("HOME") + "/dotfiles/bin/";
        switch (id) {
        case "clip": input.text = "!clip "; return false;           // stay open on the list
        case "pick": case "ocr": case "qr": run([bin + "tools", id]); break;
        case "shot": run(["qs", "ipc", "call", "capture", "start", "shot"]); break;
        case "shotscreen": run(["qs", "ipc", "call", "capture", "start", "screen"]); break;
        case "shotall": run(["qs", "ipc", "call", "capture", "start", "all"]); break;
        case "night": run(["sh", "-c", "qs ipc call nightlight status | grep -q '^on' && qs ipc call nightlight enable false || qs ipc call nightlight enable true"]); break;
        case "mute": run(["qs", "ipc", "call", "discord", "mute"]); break;
        case "deafen": run(["qs", "ipc", "call", "discord", "deafen"]); break;
        }
        return true;
    }

    // ---------------------------------------------------------------- results
    // items: { key, kind: app | window | calc | cmd, title, sub, icon, hint, ... }
    function appItem(a) {
        return { key: "app:" + a.id, kind: "app", app: a, title: a.name, sub: a.genericName || a.comment || "",
                 icon: a.icon, hint: "Enter" };
    }
    readonly property var results: {
        const raw = query.trim(), q = raw.toLowerCase();
        const out = [];
        if (raw.startsWith("%")) return listFor(winActions, "win-act", raw.slice(1));
        if (raw.startsWith("!clip")) return clipResults(raw.slice(5));
        if (raw.startsWith("!")) return listFor(tools, "tool", raw.slice(1));
        if (raw.startsWith(">")) {                                    // run a command in kitty
            const cmd = raw.slice(1).trim();
            return cmd ? [{ key: "cmd", kind: "cmd", cmd, title: cmd, sub: "Run in a terminal", icon: "utilities-terminal", hint: "Run" }] : [];
        }
        if (looksLikeMath(raw)) {
            const v = calc(raw.replace(/^=/, ""));
            if (v !== null) out.push({ key: "calc", kind: "calc", value: fmt(v), title: "= " + fmt(v),
                                       sub: raw.replace(/^=\s*/, ""), icon: "accessories-calculator", hint: "Copy" });
            if (raw.startsWith("=")) return out;
        }
        if (!q) {
            return apps.slice().sort((a, b) => (usage[b.id] ?? 0) - (usage[a.id] ?? 0) || a.name.localeCompare(b.name))
                       .slice(0, maxRows).map(appItem);
        }
        const matched = apps.map(a => ({ a, s: score(q, a) })).filter(x => x.s > 0)
                            .sort((x, y) => y.s - x.s || x.a.name.localeCompare(y.a.name)).map(x => x.a);
        const wins = windows.filter(o => windowMatches(q, o, matched.slice(0, 3))).slice(0, 4);
        const room = maxRows - out.length - wins.length;
        matched.slice(0, Math.max(2, room)).forEach(a => out.push(appItem(a)));
        wins.slice(0, maxRows - out.length).forEach(o => out.push({
            key: "win:" + o.address, kind: "window", address: o.address, cls: o.class,
            title: o.title || o.class, sub: "Open window   workspace " + (o.workspace?.name ?? o.workspace?.id ?? "?"),
            icon: "", hint: "Switch" }));
        return out;
    }
    property var byId: ({})
    // the selection is a row position, not an item: reordering can't drag it around
    property int sel: 0
    onResultsChanged: sync()

    // Turn the model into `results` with moves, inserts and removes, so the
    // ListView animates rows instead of rebuilding.
    ListModel { id: rows }
    function sync() {
        const ids = results.map(x => x.key);
        const map = {};
        results.forEach(x => map[x.key] = x);
        byId = map;
        for (let i = rows.count - 1; i >= 0; i--)
            if (!ids.includes(rows.get(i).aid)) rows.remove(i);
        for (let i = 0; i < ids.length; i++) {
            if (i < rows.count && rows.get(i).aid === ids[i]) continue;
            let j = -1;
            for (let k = i + 1; k < rows.count; k++) if (rows.get(k).aid === ids[i]) { j = k; break; }
            if (j >= 0) rows.move(j, i, 1);
            else rows.insert(i, { aid: ids[i] });
        }
        sel = 0;
    }

    function run(cmd) {
        const p = runner.createObject(root, { command: cmd });
        p.running = true;
    }
    Component { id: runner; Process { onExited: destroy() } }
    function launch(i) {
        const x = byId[rows.get(i)?.aid];
        if (!x) return;
        if (x.kind === "app") { used(x.app.id); x.app.execute(); }
        else if (x.kind === "window") run(["hyprctl", "dispatch", "hl.dsp.focus({ window = \"address:" + x.address + "\" })"]);
        else if (x.kind === "calc") run(["wl-copy", x.value]);
        else if (x.kind === "win-act") { hide(); Qt.callLater(() => winAction(x.id)); return; }
        else if (x.kind === "tool") { if (!tool(x.id)) return; }
        else if (x.kind === "clip") {
            if (/^\d+$/.test(x.id)) run(["sh", "-c", "cliphist list | grep -m1 '^" + x.id + "\t' | cliphist decode | wl-copy"]);
        }
        else if (x.kind === "cmd") {
            // the command, then an interactive shell, so the output stays readable
            const sh = Quickshell.env("SHELL") || "bash";
            run(["kitty", sh, "-c", x.cmd + "; exec " + sh]);
        }
        hide();
    }
    onQueryChanged: if (query.startsWith("!clip") && !clipList.running && clips.length === 0) clipList.running = true
    function show() {
        clips = [];
        Hyprland.refreshMonitors();
        Hyprland.refreshToplevels();
        query = "";
        input.text = "";
        sync();
        open = true;
        input.forceActiveFocus();
    }
    function hide() { open = false; }

    // ---------------------------------------------------------------- window
    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        visible: root.open || panel.opacity > 0
        anchors.top: true
        margins.top: Math.round((screen?.height ?? 1080) * 0.2)
        implicitWidth: root.panelW + 40
        implicitHeight: 72 + root.maxRows * root.rowH + 40
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-launcher"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        mask: Region { item: panel }

        Timer { id: armed; property bool done: false; interval: 120; onTriggered: done = true }
        Connections {
            target: root
            function onOpenChanged() { armed.done = false; if (root.open) armed.restart(); }
        }
        HyprlandFocusGrab {
            windows: [win]
            active: root.open && armed.done
            onCleared: root.hide()
        }

        Rectangle {
            id: panel
            x: 20
            width: root.panelW
            height: 72 + (rows.count ? rows.count * root.rowH + 12 : 0)
            Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            clip: true
            color: Qt.alpha(Theme.c.surface, Theme.glass.popup ?? 0.85)
            border.width: 1
            border.color: Theme.c.border
            opacity: root.open ? 1 : 0
            scale: root.open ? 1 : 0.97
            y: root.open ? 0 : -8
            Behavior on opacity { NumberAnimation { duration: 160 } }
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            // search
            Item {
                id: bar
                width: parent.width; height: 72
                Glyph {
                    x: 22; anchors.verticalCenter: parent.verticalCenter
                    text: "󰍉"; font.pointSize: 17; color: Theme.c.textMute
                }
                TextInput {
                    id: input
                    x: 58; width: parent.width - 58 - 22
                    anchors.verticalCenter: parent.verticalCenter
                    font { family: Style.font; pixelSize: 22; weight: 500 }
                    color: Theme.c.text
                    selectionColor: Theme.c.accentDim
                    selectedTextColor: Theme.c.text
                    cursorDelegate: Rectangle { width: 2; color: Theme.c.accent; visible: input.activeFocus }
                    focus: root.open
                    onTextChanged: root.query = text
                    Text {
                        visible: !input.text
                        text: "Search   % windows   ! tools   = maths   > run"
                        color: Theme.c.textMute
                        font: input.font
                    }
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Escape) { root.hide(); e.accepted = true; }
                        else if (e.key === Qt.Key_Down || (e.key === Qt.Key_Tab && !(e.modifiers & Qt.ShiftModifier))) {
                            root.sel = Math.min(rows.count - 1, root.sel + 1); e.accepted = true; }
                        else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) {
                            root.sel = Math.max(0, root.sel - 1); e.accepted = true; }
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.launch(root.sel); e.accepted = true; }
                    }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1
                            color: Theme.c.border; visible: rows.count > 0 }
            }

            // selection (moves only when you move it)
            Rectangle {
                visible: rows.count > 0
                x: 6; width: parent.width - 12; height: root.rowH
                y: bar.height + 6 + root.sel * root.rowH
                Behavior on y { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                color: Qt.alpha(Theme.c.accent, 0.16)
                Rectangle { width: 2; height: parent.height; color: Theme.c.accent }
            }

            // results
            ListView {
                id: list
                y: bar.height + 6
                x: 6; width: parent.width - 12
                height: rows.count * root.rowH
                interactive: false
                model: rows

                add: Transition {
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180 }
                    NumberAnimation { property: "x"; from: 14; to: 0; duration: 220; easing.type: Easing.OutCubic }
                }
                remove: Transition {
                    NumberAnimation { property: "opacity"; to: 0; duration: 120 }
                }
                move: Transition {
                    NumberAnimation { property: "y"; duration: 220; easing.type: Easing.OutCubic }
                }
                displaced: Transition {
                    NumberAnimation { property: "y"; duration: 220; easing.type: Easing.OutCubic }
                    NumberAnimation { property: "opacity"; to: 1; duration: 120 }
                    NumberAnimation { property: "x"; to: 0; duration: 120 }
                }

                delegate: Item {
                    id: row
                    required property string aid
                    required property int index
                    readonly property var a: root.byId[aid]          // the item
                    readonly property bool current: index === root.sel
                    width: list.width; height: root.rowH

                    Text {                              // actions and tools draw a glyph
                        visible: !!row.a?.glyph
                        x: 16; width: 30; anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: row.a?.glyph ?? ""
                        color: row.current ? Theme.c.accent : Theme.c.textDim
                        font { family: Style.mono; pixelSize: 24 }
                    }
                    TintedIcon {
                        visible: !row.a?.glyph
                        x: 16; anchors.verticalCenter: parent.verticalCenter
                        width: 30; height: 30
                        source: {
                            const x = row.a;
                            if (!x) return "";
                            if (x.kind === "window") {
                                const e = DesktopEntries.heuristicLookup(x.cls);
                                return Quickshell.iconPath(e?.icon || (x.cls || "").toLowerCase(), "application-x-executable");
                            }
                            return Quickshell.iconPath(x.icon || "", "application-x-executable");
                        }
                        // the picked app in its real colours, the rest in the palette
                        amount: row.current ? 0 : 1
                        Behavior on amount { NumberAnimation { duration: 180 } }
                    }
                    Column {
                        x: 62; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 62 - 80
                        spacing: 1
                        Text {
                            width: parent.width
                            text: row.a?.title ?? ""
                            color: row.a?.kind === "calc" ? Theme.c.accent2 : Theme.c.text
                            font { family: Style.font; pixelSize: row.a?.kind === "calc" ? 20 : 16; weight: 600 }
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            visible: text !== ""
                            text: row.a?.sub ?? ""
                            color: Theme.c.textMute
                            font { family: Style.font; pixelSize: 12; weight: 500 }
                            elide: Text.ElideRight
                        }
                    }
                    Text {
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        text: row.a?.hint ?? ""
                        color: Theme.c.textMute
                        font { family: Style.font; pixelSize: 12; weight: 600 }
                        opacity: row.current ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 140 } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.sel = row.index
                        onClicked: root.launch(row.index)
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.open ? root.hide() : root.show(); }
        function type(text: string): void { input.text = text; }
        function status(): string { return "open " + root.open + "   apps " + root.apps.length + "   results " + rows.count + "   " + root.results.map(x => x.kind + ":" + x.title).join(", "); }
        function snapshot(path: string): void { panel.grabToImage(r => r.saveToFile(path)); }
    }
}
