// Alt-Tab across all workspaces and monitors, most recently used first. Always on
// the main monitor (`home`), cards wrap into rows and shrink if there are many.
// Hyprland runs the switch itself (hypr/modules/binds.lua): it tells this file what
// to show with `qs ipc call switcher present <seq> <addresses> <picked>` and `dismiss <seq>`.
// This file never takes the keyboard. Clicking a card switches to it.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.theme
import qs.bar

Scope {
    id: root
    property bool open: false
    property var wins: []             // HyprlandToplevel, in Hyprland's order
    property int sel: 0
    property int seq: 0               // newest message seen; older ones are late, ignored
    readonly property string home: Theme.mainMonitor   // the main monitor (Theme.qml)
    readonly property int gap: 14
    // card size: 260 wide unless that many rows wouldn't fit in 75% of the screen height
    readonly property int maxW: 260
    readonly property real aspect: 196 / 260

    function norm(a) { return String(a ?? "").toLowerCase().replace(/^0x/, ""); }
    // a message a little older than the newest is a late one; a much smaller number
    // means Hyprland reloaded and its count started over
    function late(n) { return n <= seq && n > seq - 1000000; }
    function show(n, addrs, picked) {
        if (late(n)) return;
        seq = n;
        const all = Hyprland.toplevels.values;
        const list = addrs.split(",").map(a => all.find(t => norm(t.address ?? t.lastIpcObject?.address) === norm(a))).filter(t => t);
        const want = addrs.split(",")[picked];
        wins = list;
        sel = Math.max(0, list.findIndex(t => norm(t.address ?? t.lastIpcObject?.address) === norm(want)));
        open = list.length > 0;
    }
    function hide(n) {
        if (late(n)) return;
        seq = n;
        open = false;
    }
    // a click: leave Hyprland's switch and focus the card
    function pick(i) {
        const t = wins[i];
        open = false;
        run(["hyprctl", "dispatch", "hl.dsp.submap(\"reset\")"]);
        if (t) run(["hyprctl", "dispatch", "hl.dsp.focus({ window = \"address:0x" + norm(t.address ?? t.lastIpcObject?.address) + "\" })"]);
    }
    function run(cmd) { const p = runner.createObject(root, { command: cmd }); p.running = true; }
    Component { id: runner; Process { onExited: destroy() } }

    PanelWindow {
        id: win
        // on the VNC output when you're working there, else the main monitor
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name && s.name.startsWith("HEADLESS-"))
                ?? Quickshell.screens.find(s => s.name === root.home)
                ?? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        visible: root.open || panel.opacity > 0
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-switcher"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region { item: panel }


        Rectangle {
            id: panel
            readonly property int n: Math.max(1, root.wins.length)
            readonly property int availW: win.width - 160
            readonly property int availH: win.height * 0.75
            // the largest card size (up to maxW) at which all cards fit
            readonly property int cardW: {
                for (let w = root.maxW; w >= 120; w -= 10) {
                    const cols = Math.max(1, Math.floor((availW + root.gap) / (w + root.gap)));
                    const rowsN = Math.ceil(n / cols);
                    if (rowsN * (w * root.aspect + root.gap) - root.gap <= availH) return w;
                }
                return 120;
            }
            readonly property int cardH: Math.round(cardW * root.aspect)
            readonly property int cols: Math.min(n, Math.max(1, Math.floor((availW + root.gap) / (cardW + root.gap))))
            readonly property int rowsN: Math.ceil(n / cols)
            anchors.centerIn: parent
            width: cols * cardW + (cols - 1) * root.gap + 40
            height: rowsN * cardH + (rowsN - 1) * root.gap + 40
            color: Qt.alpha(Theme.c.surface, Theme.glass.popup ?? 0.85)
            border.width: 1
            border.color: Theme.c.border
            opacity: root.open ? 1 : 0
            scale: root.open ? 1 : 0.96
            Behavior on opacity { NumberAnimation { duration: root.open ? 120 : 160 } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            Grid {
                x: 20; y: 20
                columns: panel.cols
                spacing: root.gap
                Repeater {
                    model: root.open ? root.wins : []
                    delegate: Item {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property var t: modelData
                        readonly property var o: t.lastIpcObject
                        readonly property bool picked: index === root.sel
                        width: panel.cardW; height: panel.cardH

                        Rectangle {                              // selection
                            anchors.fill: parent
                            color: card.picked ? Qt.alpha(Theme.c.accent, 0.16) : hover.containsMouse ? Qt.alpha(Theme.c.text, 0.05) : "transparent"
                            border.width: card.picked ? 2 : 0
                            border.color: Theme.c.accent
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }

                        Item {                                   // preview
                            id: shot
                            x: 8; y: 8
                            width: parent.width - 16
                            height: parent.height - 16 - 40
                            Rectangle { anchors.fill: parent; color: Qt.alpha(Theme.c.bg, 0.5) }
                            AppIcon {
                                anchors.centerIn: parent
                                width: 48; height: 48
                                appId: card.o?.class ?? ""
                                visible: !preview.hasContent
                            }
                            ScreencopyView {
                                id: preview
                                anchors.centerIn: parent
                                readonly property real k: Math.min(shot.width / Math.max(1, sourceSize.width), shot.height / Math.max(1, sourceSize.height))
                                width: sourceSize.width * k
                                height: sourceSize.height * k
                                captureSource: root.open ? card.t.wayland : null
                                live: root.open
                            }
                        }

                        Row {                                    // icon, title
                            x: 10; y: parent.height - 38
                            width: parent.width - 20
                            spacing: 8
                            AppIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 18; height: 18
                                appId: card.o?.class ?? ""
                                amount: card.picked ? 0 : 1
                            }
                            Column {
                                width: parent.width - 26
                                Text {
                                    width: parent.width
                                    text: card.o?.title || card.o?.class || ""
                                    color: Theme.c.text
                                    font { family: Style.font; pixelSize: 13; weight: 600 }
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: (card.o?.class ?? "") + "   workspace " + (card.o?.workspace?.name ?? "?")
                                    color: Theme.c.textMute
                                    font { family: Style.font; pixelSize: 11; weight: 500 }
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: hover
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.pick(card.index)
                        }
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "switcher"
        function present(n: int, addrs: string, picked: int): void { root.show(n, addrs, picked); }
        function dismiss(n: int): void { root.hide(n); }
        function status(): string {
            return "open " + root.open + "   sel " + root.sel + "   seq " + root.seq + "   " + root.wins.map(t => t.lastIpcObject?.class).join(", ");
        }
        function snapshot(path: string): void { panel.grabToImage(r => r.saveToFile(path)); }
    }
}
