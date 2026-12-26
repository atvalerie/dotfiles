// Side panel, like macOS's Notification Center: slides in from the right edge under
// the bar (Super+N, or the bell in the bar), full height.
//   live            the call, food and VNC cards, pinned on top (click: their page in
//                   the control center)
//   notifications   grouped by app, newest first. A group of several shows its newest
//                   with the rest peeking under it; click the group's name to open it.
//                   Click a notification to open it, the cross to clear it.
//   widgets         the desktop's widget types on the same grid (4 cells across),
//                   listed in config/sidepanel.json. Edit at the bottom: move, resize,
//                   restyle, remove and add.
// The notification popups fade while it's open (it lists them itself).
//   qs ipc call sidepanel toggle | snapshot <file>
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.theme
import qs.bar
import qs.notifications
import qs.widgets
import qs.controlcenter

Scope {
    id: root
    readonly property bool want: Popup.open === "side"
    onWantChanged: if (want) NotifStore.unseen = 0; else editing = false
    property bool editing: false

    // the desktop widgets' grid: 88 px cells, 16 apart, 4 across
    readonly property int cell: 88
    readonly property int gap: 16
    readonly property int cols: 4
    readonly property int pad: 16
    readonly property int inner: cols * cell + (cols - 1) * gap
    readonly property int panelWidth: inner + pad * 2
    function px(n) { return n * cell + (n - 1) * gap; }
    readonly property var types: WidgetTypes.types
    readonly property var sizes: ({ s: [2, 2], m: [4, 2], l: [4, 4] })

    // one notification in the list: app, time, summary, body; the cross clears it
    component Note: Rectangle {
        id: note
        property var n: null
        property bool opens: true                     // a click opens it (else: clicked())
        property bool showApp: true                   // off inside a group, which names the app
        signal clicked()
        width: parent?.width ?? 0
        height: col.implicitHeight + 20
        color: nm.containsMouse ? Qt.alpha(Theme.c.text, 0.08) : Qt.alpha(Theme.c.text, 0.05)
        border.width: 1
        border.color: Theme.c.border
        MouseArea {
            id: nm
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (!note.opens) { note.clicked(); return; }
                const def = (note.n?.actions ?? []).find(a => a.identifier === "default");
                if (def) def.invoke();
                note.n?.dismiss();
            }
        }
        Column {
            id: col
            x: 12; y: 10
            width: parent.width - 24
            spacing: 2
            Detail { visible: note.showApp; text: note.n?.appName || "Notification"; size: 11; width: parent.width - 40 }
            Head { width: parent.width - (note.showApp ? 0 : 40); text: note.n?.summary ?? "" }
            Detail {
                width: parent.width
                visible: (note.n?.body ?? "") !== ""
                text: Privacy.active ? "Message hidden" : root.plain(note.n?.body ?? "")
                font.italic: Privacy.active
                wrapMode: Text.Wrap
                maximumLineCount: 3
            }
        }
        Detail {                                      // when it came, until hovered
            anchors { right: parent.right; top: parent.top; rightMargin: 12; topMargin: 10 }
            visible: !nm.containsMouse && !xm.containsMouse
            text: root.ago(note.n?.id)
            size: 11
        }
        Item {                                        // clear, on hover
            visible: nm.containsMouse || xm.containsMouse
            anchors { right: parent.right; top: parent.top; margins: 6 }
            width: 20; height: 20
            InkGlyph { anchors.centerIn: parent; text: "\u{F0156}"; size: 12; color: xm.containsMouse ? Theme.c.text : Theme.c.textDim }
            MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: note.n?.dismiss() }
        }
    }

    component EditKey: Rectangle {
        id: k
        property string glyph
        property color tint: Theme.c.text
        signal clicked()
        width: 30; height: 30
        color: km.containsMouse ? Qt.alpha(Theme.c.text, 0.16) : Qt.alpha(Theme.c.bg, 0.7)
        border.width: 1; border.color: Theme.c.border
        InkGlyph { anchors.centerIn: parent; text: k.glyph; size: 15; color: k.tint }
        MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: k.clicked() }
    }

    // ------------------------------------------------------------------ layout file
    readonly property var defaults: [
        { type: "weather", size: "m", style: "card" },
        { type: "tomorrow", size: "s", style: "card" },
        { type: "sun", size: "s", style: "card" },
        { type: "light", size: "m", style: "card" },
        { type: "system", size: "m", style: "card" }
    ]
    property var list: defaults
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/dotfiles/config/sidepanel.json"
        printErrors: false
        onLoaded: { try { root.list = JSON.parse(text()).widgets ?? root.defaults; } catch (e) {} }
    }
    function save(l) { list = l; file.setText(JSON.stringify({ widgets: l }, null, 2) + "\n"); }
    function change(i, c) { const l = list.slice(); l[i] = Object.assign({}, l[i], c); save(l); }
    function cycle(i, key, options) {
        const o = options.filter(x => key !== "size" || sizes[x]);
        change(i, { [key]: o[(o.indexOf(list[i][key]) + 1) % o.length] });
    }
    function move(i, d) {
        const l = list.slice(), j = i + d;
        if (j < 0 || j >= l.length) return;
        [l[i], l[j]] = [l[j], l[i]];
        save(l);
    }
    function remove(i) { const l = list.slice(); l.splice(i, 1); save(l); }
    function add(t) {
        const s = types[t].sizes.find(x => sizes[x]) ?? "s";
        save(list.concat([{ type: t, size: s, style: types[t].styles[0] }]));
    }
    // first fit, row by row
    readonly property var placed: {
        const taken = [], out = [];
        const free = (x, y, w, h) => {
            if (x + w > cols) return false;
            for (let j = y; j < y + h; j++) for (let i = x; i < x + w; i++) if (taken[j]?.[i]) return false;
            return true;
        };
        list.forEach((w, n) => {
            const d = sizes[w.size] ?? [2, 2];
            let y = 0, x;
            for (;; y++) { x = [...Array(cols).keys()].find(i => free(i, y, d[0], d[1])); if (x !== undefined) break; }
            for (let j = y; j < y + d[1]; j++) { taken[j] = taken[j] ?? []; for (let i = x; i < x + d[0]; i++) taken[j][i] = true; }
            out.push(Object.assign({ x: x, y: y, w: d[0], h: d[1], index: n }, w));
        });
        return out;
    }
    readonly property int rows: placed.reduce((r, m) => Math.max(r, m.y + m.h), 0)

    // ------------------------------------------------------------------ notifications
    // groups: [{ app, items: [notification, ...] }], newest first
    readonly property var groups: {
        const m = new Map();
        for (const n of NotifStore.history) {
            const k = n.appName || "Notification";
            if (!m.has(k)) m.set(k, []);
            m.get(k).push(n);
        }
        return [...m].map(([app, items]) => ({ app: app, items: items }));
    }
    property var open: ({})                           // app -> spread out
    function toggleGroup(app) { const o = Object.assign({}, open); o[app] = !o[app]; open = o; }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    // bodies may carry markup: drop the tags, decode the entities
    function plain(t) {
        const e = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " " };
        return t.replace(/<[^>]*>/g, "")
                .replace(/&(#x?[0-9a-f]+|\w+);/gi, (m, k) => k[0] === "#"
                    ? String.fromCodePoint(k[1].toLowerCase() === "x" ? parseInt(k.slice(2), 16) : parseInt(k.slice(1)))
                    : e[k] ?? m);
    }
    function ago(id) {
        const t = NotifStore.times[id];
        if (!t) return "";
        const m = Math.floor((clock.date.getTime() - t) / 60000);
        return m < 1 ? "now" : m < 60 ? m + "m" : m < 1440 ? Math.floor(m / 60) + "h" : Math.floor(m / 1440) + "d";
    }

    // one window per monitor (moving a window between screens crashed Quickshell)
    Variants {
    model: Quickshell.screens
    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        readonly property bool shown: root.want && Popup.screen === modelData
        visible: win.shown || slide.x < win.width
        anchors { top: true; right: true; bottom: true }
        margins.top: Style.barHeight
        implicitWidth: root.panelWidth
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-sidepanel"
        WlrLayershell.keyboardFocus: win.shown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        Binding {                                     // the notification stack steps aside for this
            target: Popup
            property: "panel"
            value: Qt.rect((win.screen?.width ?? 1920) - root.panelWidth, Style.barHeight, root.panelWidth, win.height)
            when: win.shown
            restoreMode: Binding.RestoreValue
        }
        Timer {                 // grab only once the window is mapped, or it clears at once
            id: armed
            property bool done: false
            interval: 120
            onTriggered: done = true
        }
        Connections {
            target: root
            function onWantChanged() { armed.done = false; if (win.shown) armed.restart(); }
        }
        HyprlandFocusGrab {
            windows: [win]
            active: win.shown && armed.done && !Popup.hold
            onCleared: if (!Popup.hold) Popup.close()
        }

        Rectangle {
            id: slide
            width: parent.width
            height: parent.height
            x: win.shown ? 0 : win.width
            Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            // while it moves, draw it from one cached texture instead of every item each frame
            layer.enabled: x !== 0
            color: Qt.alpha(Theme.c.surface, Theme.glass.popup ?? 0.85)
            Rectangle { width: 1; height: parent.height; color: Theme.c.border }      // left edge
            focus: win.shown
            Keys.onEscapePressed: root.editing ? root.editing = false : Popup.close()

            Timer {             // snapshot: save once it has settled
                running: win.shown && Popup.shot !== ""
                interval: 500
                onTriggered: {
                    const f = Popup.shot;
                    Popup.shot = "";
                    slide.grabToImage(r => { r.saveToFile(f); Popup.close(); });
                }
            }

            Flickable {
                anchors { fill: parent; margins: root.pad }
                contentHeight: body.height
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                Column {
                    id: body
                    width: root.inner
                    spacing: 16

                    // ---------------------------------------------------- live, pinned on top
                    // what's happening right now, like iOS's Live Activities; a click
                    // opens its page in the control center
                    Column {
                        width: parent.width
                        spacing: 10
                        visible: liveCall.visible || liveFood.visible || liveVnc.visible
                        DiscordCard { id: liveCall; width: parent.width; height: 72
                                      visible: DiscordState.online && DiscordState.voice !== null
                                      onClicked: root.openPage("discord") }
                        FoodCard { id: liveFood; width: parent.width; height: 72
                                   visible: FoodState.o !== null
                                   onClicked: root.openPage("food") }
                        VncCard { id: liveVnc; width: parent.width; height: 72
                                  visible: VncState.active
                                  onClicked: root.openPage("vnc") }
                    }

                    // ---------------------------------------------------- notifications
                    Item {
                        width: parent.width; height: 22
                        Head { anchors.verticalCenter: parent.verticalCenter; text: "Notifications"; size: 15 }
                        Detail {
                            visible: NotifStore.history.length > 0
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            text: "Clear all"
                            color: clearAll.containsMouse ? Theme.c.accent : Theme.c.textDim
                            MouseArea { id: clearAll; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor; onClicked: NotifStore.clear() }
                        }
                    }
                    Detail { visible: NotifStore.history.length === 0; text: "Nothing new" }

                    Repeater {
                        model: root.groups
                        Column {
                            id: grp
                            required property var modelData
                            readonly property bool spread: root.open[modelData.app] || modelData.items.length === 1
                            readonly property int extra: modelData.items.length - 1
                            width: parent.width
                            spacing: 6

                            Item {                    // the group's name: click to open or close it
                                visible: grp.extra > 0
                                width: parent.width; height: 18
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6
                                    Detail { text: grp.modelData.app; weight: 600 }
                                    Detail { text: grp.spread ? "Show less" : grp.modelData.items.length + " notifications"
                                             color: gm.containsMouse ? Theme.c.accent : Theme.c.textDim }
                                }
                                MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor; onClicked: root.toggleGroup(grp.modelData.app) }
                                Detail {
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    text: "Clear"
                                    color: groupClear.containsMouse ? Theme.c.accent : Theme.c.textDim
                                    MouseArea { id: groupClear; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: [...grp.modelData.items].forEach(n => n.dismiss()) }
                                }
                            }

                            Item {                    // the cards: spread out, or the newest with the rest peeking
                                width: parent.width
                                height: grp.spread ? spreadCol.height : first.height + 6 * Math.min(grp.extra, 2)
                                Column {
                                    id: spreadCol
                                    visible: grp.spread
                                    width: parent.width
                                    spacing: 6
                                    Repeater {
                                        model: grp.spread ? grp.modelData.items : []
                                        Note { required property var modelData; n: modelData; showApp: grp.extra === 0 }
                                    }
                                }
                                Repeater {            // edges under the newest
                                    model: grp.spread ? 0 : Math.min(grp.extra, 2)
                                    Rectangle {           // a strip under the card, narrower each time
                                        required property int index
                                        x: 8 * (index + 1); width: parent.width - 16 * (index + 1)
                                        y: first.height + 6 * index; height: 6
                                        color: Qt.alpha(Theme.c.text, 0.05 - 0.015 * index)
                                        border.width: 1; border.color: Theme.c.border
                                    }
                                }
                                Note {
                                    id: first
                                    visible: !grp.spread
                                    n: grp.modelData.items[0]
                                    showApp: grp.extra === 0
                                    onClicked: if (grp.extra > 0) root.toggleGroup(grp.modelData.app)
                                    opens: grp.extra === 0
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------- widgets
                    Item {
                        width: parent.width
                        height: root.px(root.rows)
                        visible: root.rows > 0
                        Repeater {
                            model: root.placed
                            Item {
                                id: slot
                                required property var modelData
                                readonly property string frame: root.types[modelData.type]?.frames[modelData.style] ?? "glass"
                                x: modelData.x * (root.cell + root.gap)
                                y: modelData.y * (root.cell + root.gap)
                                width: root.px(modelData.w)
                                height: root.px(modelData.h)

                                Rectangle {
                                    anchors.fill: parent
                                    visible: slot.frame !== "none"
                                    color: Qt.alpha(Theme.c.text, 0.05)
                                    border.width: 1
                                    border.color: Theme.c.border
                                }
                                Loader {
                                    anchors.fill: parent
                                    anchors.margins: slot.frame === "glass" ? WStyle.pad : slot.frame === "edge" ? 1 : 0
                                    // built once and kept (building them as the panel opened
                                    // stalled the slide); `active` pauses them while hidden
                                    sourceComponent: ({ clock: clockC, nowplaying: nowplayingC, sun: sunC, system: systemC,
                                                        weather: weatherC, tomorrow: tomorrowC, school: schoolC,
                                                        light: lightC })[slot.modelData.type] ?? null
                                    onLoaded: {
                                        item.size = Qt.binding(() => slot.modelData.size);
                                        item.style = Qt.binding(() => slot.modelData.style);
                                        item.active = Qt.binding(() => win.shown);
                                        if (item.hovered !== undefined) item.hovered = Qt.binding(() => hov.hovered);
                                    }
                                }
                                HoverHandler { id: hov }

                                // edit: move, size, style, remove
                                Rectangle {
                                    anchors.fill: parent
                                    visible: root.editing
                                    color: Qt.alpha(Theme.c.bg, 0.55)
                                    border.width: 1
                                    border.color: Theme.c.accent
                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 6
                                        EditKey { glyph: "\u{F0141}"; visible: slot.modelData.index > 0
                                                  onClicked: root.move(slot.modelData.index, -1) }
                                        EditKey { glyph: "\u{F0A6C}"
                                                  visible: root.types[slot.modelData.type].sizes.filter(x => root.sizes[x]).length > 1
                                                  onClicked: root.cycle(slot.modelData.index, "size", root.types[slot.modelData.type].sizes) }
                                        EditKey { glyph: "\u{F03D8}"; visible: root.types[slot.modelData.type].styles.length > 1
                                                  onClicked: root.cycle(slot.modelData.index, "style", root.types[slot.modelData.type].styles) }
                                        EditKey { glyph: "\u{F0156}"; tint: Theme.c.error; onClicked: root.remove(slot.modelData.index) }
                                        EditKey { glyph: "\u{F0142}"; visible: slot.modelData.index < root.list.length - 1
                                                  onClicked: root.move(slot.modelData.index, 1) }
                                    }
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------- edit
                    Flow {
                        visible: root.editing
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: Object.keys(root.types).filter(t => root.types[t].sizes.some(x => root.sizes[x]))
                            Rectangle {
                                required property var modelData
                                width: addRow.implicitWidth + 20; height: 28
                                color: am.containsMouse ? Qt.alpha(Theme.c.text, 0.08) : "transparent"
                                border.width: 1; border.color: Theme.c.border
                                Row {
                                    id: addRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    InkGlyph { anchors.verticalCenter: parent.verticalCenter; text: "\u{F0415}"; size: 12 }
                                    Detail { anchors.verticalCenter: parent.verticalCenter; text: root.types[modelData].name; color: Theme.c.text }
                                }
                                MouseArea { id: am; anchors.fill: parent; hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor; onClicked: root.add(modelData) }
                            }
                        }
                    }
                    Detail {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.editing ? "Done" : "Edit Widgets"
                        color: em.containsMouse ? Theme.c.accent : Theme.c.textDim
                        MouseArea { id: em; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor; onClicked: root.editing = !root.editing }
                    }
                }
            }
        }
    }
    }

    Component { id: clockC; ClockWidget {} }
    Component { id: nowplayingC; NowPlayingWidget {} }
    Component { id: sunC; SunWidget {} }
    Component { id: systemC; SystemWidget {} }
    Component { id: weatherC; WeatherWidget {} }
    Component { id: tomorrowC; TomorrowWidget {} }
    Component { id: schoolC; SchoolWidget {} }
    Component { id: lightC; LightWidget {} }

    // ------------------------------------------------------------------ ipc and key
    function openPage(p) {
        const scr = Popup.screen;
        Popup.close(); Popup.closedAt = 0;
        Popup.page = p;
        Popup.toggle("control", scr, -1);
    }
    function focusedScreen() {
        const n = Hyprland.focusedMonitor?.name;
        return Quickshell.screens.find(s => s.name === n) ?? Quickshell.screens[0];
    }
    GlobalShortcut {                                  // Super+N (hypr binds.lua: global)
        name: "sidepanel"
        description: "Open or close the side panel"
        onPressed: Popup.toggle("side", root.focusedScreen(), -1)
    }
    IpcHandler {
        target: "sidepanel"
        function toggle(): void { Popup.toggle("side", root.focusedScreen(), -1); }
        function snapshot(file: string): void {
            Popup.close(); Popup.closedAt = 0;
            Popup.shot = file;
            Popup.toggle("side", Quickshell.screens[0], -1);
        }
    }
}
