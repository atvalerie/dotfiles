// Notification daemon (org.freedesktop.Notifications) with popups on the focused
// monitor, top right under the bar. New cards slide in from the right at the top;
// the rest glide down to make room; expired ones slide back out to the right.
// Stacked like macOS: the newest card on top and up to two older ones peeking out
// under it. Hovering the stack spreads it into a column and holds every timer; each
// card still leaves on its own timeout. When a bar popup (the control center) opens
// over the stack, the stack docks under it at its width and follows it.
// History (tracked notifications, newest first) is in NotifStore.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import qs.theme
import qs.bar

Scope {
    id: root
    readonly property int width: 380
    readonly property int maxPopups: 5
    readonly property int historySize: 50

    property var byId: ({})           // id -> Notification
    ListModel { id: popups }          // { nid, leaving }, newest first
    property int rev: 0               // bumped on every change to popups (ListModel.get isn't reactive)

    readonly property bool gaming: Hyprland.focusedWorkspace?.hasFullscreen ?? false

    function indexOf(nid) {            // a card still on screen (not leaving)
        for (let i = 0; i < popups.count; i++) if (popups.get(i).nid === nid && !popups.get(i).leaving) return i;
        return -1;
    }
    function show(nid) {
        popups.insert(0, { nid: nid, leaving: false });
        rev++;
        const ids = live;
        if (ids.length > maxPopups) hide(ids[ids.length - 1]);
        refreshTarget();
    }
    function hide(nid) {               // popup only; stays in history. Slides out, then purge()
        const i = indexOf(nid);
        if (i >= 0) { popups.setProperty(i, "leaving", true); rev++; }
        if (nid === replyNid) replyNid = 0;
        refreshTarget();
    }
    function purge(nid) {
        for (let i = 0; i < popups.count; i++)
            if (popups.get(i).nid === nid && popups.get(i).leaving) { popups.remove(i); rev++; return; }
    }

    // ---------------------------------------------------------------- the stack
    property bool hovered: false
    readonly property bool expanded: hovered || replyNid !== 0
    readonly property var live: {      // nids on screen, newest first
        rev;
        const a = [];
        for (let i = 0; i < popups.count; i++) if (!popups.get(i).leaving) a.push(popups.get(i).nid);
        return a;
    }
    property var heights: ({})        // nid -> card height
    function setHeight(nid, h) {
        if (heights[nid] === h) return;
        const m = Object.assign({}, heights); m[nid] = h; heights = m;
    }
    readonly property int peek: 8      // how far each older card shows under the one above
    // where each card goes: y, scale and opacity, and whether it only peeks
    readonly property var pos: {
        const out = {}, ids = live;
        const h0 = heights[ids[0]] ?? 0;
        let y = 0;
        ids.forEach((nid, i) => {
            const h = heights[nid] ?? 0;
            if (expanded) {
                out[nid] = { y: y, scale: 1, opacity: 1, z: 100 - i, peek: false };
                y += h + 10;
            } else {
                const k = Math.min(i, 2);
                out[nid] = { y: h0 - h + peek * k, scale: 1 - 0.05 * k, opacity: i > 2 ? 0 : 1, z: 100 - i, peek: i > 0 };
            }
        });
        return out;
    }
    readonly property real stackHeight: {
        const ids = live;
        if (!ids.length) return 0;
        if (expanded) return ids.reduce((s, nid) => s + (heights[nid] ?? 0) + 10, -10);
        return (heights[ids[0]] ?? 0) + peek * Math.min(ids.length - 1, 2);
    }

    // ---------------------------------------------------------------- hotkeys
    // Super+Alt+1-4 run the newest card's actions (Discord: read, reply, mute),
    // R types an inline reply, X dismisses. Bound in hypr/modules/binds.lua, so
    // they work over a fullscreen game. Only the newest card with something to
    // do answers, and only it shows the key chips.
    property int targetNid: 0
    property int replyNid: 0           // card with the reply field open (takes the keyboard)
    function hasHotkeys(n) {
        return !!n && ((n.actions ?? []).some(a => a.identifier !== "default") || !!n.hasInlineReply);
    }
    function refreshTarget() {
        for (const nid of live) if (hasHotkeys(byId[nid])) { targetNid = nid; return; }
        targetNid = 0;
    }
    function targetCard() {
        for (let i = 0; i < cards.count; i++) {
            const c = cards.itemAt(i);
            if (c && c.nid === targetNid && !c.leaving) return c.card;
        }
        return null;
    }
    function forget(nid) {
        hide(nid);
        delete shown[nid];
        NotifStore.history = NotifStore.history.filter(n => n.id !== nid);
        delete byId[nid];
    }

    // ---------------------------------------------------------------- sounds
    // Silent unless config/notifications.json says otherwise (per app, critical),
    // or the app asks for one (sound-file / sound-name hints); suppress-sound wins.
    FileView {
        id: cfgFile
        path: Quickshell.env("HOME") + "/dotfiles/config/notifications.json"
        watchChanges: true; onFileChanged: reload(); printErrors: false
    }
    readonly property var sounds: { try { return JSON.parse(cfgFile.text()).sounds ?? {}; } catch (e) { return {}; } }
    readonly property string soundDir: Quickshell.env("HOME") + "/dotfiles/sounds/"
    function soundFor(n) {
        const h = n.hints ?? {};
        if (h["suppress-sound"]) return "";
        if (h["sound-file"]) return String(h["sound-file"]).replace(/^file:\/\//, "");
        const named = (sounds.apps ?? {})[n.appName];
        if (named) return soundDir + named + ".wav";
        if (n.urgency === NotificationUrgency.Critical && sounds.critical) return soundDir + sounds.critical + ".wav";
        if (h["sound-name"]) return soundDir + "chime.wav";
        return "";
    }
    function playSound(n) {
        const f = soundFor(n);
        if (!f) return;
        const p = player.createObject(root, { command: ["pw-play", "--volume", String(sounds.volume ?? 0.8), f] });
        p.running = true;
    }
    Component { id: player; Process { onExited: destroy() } }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        inlineReplySupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            if (root.shown[n.id]) { root.replaced(n); return; }  // same id again: a new message
            n.tracked = true;
            root.byId[n.id] = n;
            root.shown[n.id] = root.content(n);
            NotifStore.history = [n, ...NotifStore.history.filter(x => x.id !== n.id)];
            NotifStore.times[n.id] = Date.now();
            if (!n.lastGeneration && !root.covered) NotifStore.unseen++;
            while (NotifStore.history.length > root.historySize) NotifStore.history[NotifStore.history.length - 1].dismiss();
            n.closed.connect(() => root.forget(n.id));
            // apps like Discord replace one notification per chat: stack instead
            n.summaryChanged.connect(() => Qt.callLater(root.replaced, n));
            n.bodyChanged.connect(() => Qt.callLater(root.replaced, n));
            if (n.lastGeneration) return;                // carried over a reload: history only
            if (NotifStore.dnd && n.urgency !== NotificationUrgency.Critical) return;
            root.playSound(n);
            root.show(n.id);
        }
    }

    // ---------------------------------------------------------------- stacking replacements
    property var shown: ({})          // id -> content as last shown
    property int ghosts: 0
    function content(n) {
        return { appName: n.appName, appIcon: n.appIcon, summary: n.summary, body: n.body, image: n.image,
                 desktopEntry: n.desktopEntry, urgency: n.urgency, expireTimeout: n.expireTimeout };
    }
    // The previous text becomes a frozen copy where the card was; the new message
    // slides in at the top like any new notification.
    function replaced(n) {
        const prev = shown[n.id];
        if (!prev || (prev.summary === n.summary && prev.body === n.body)) return;
        shown[n.id] = content(n);
        const gid = -(++ghosts);
        const ghost = Object.assign({}, prev, {
            id: gid, actions: [], resident: false, transient: false, hints: {}, lastGeneration: false,
            dismiss: () => root.forget(gid), expire: () => root.forget(gid) });
        byId[gid] = ghost;
        NotifStore.times[gid] = NotifStore.times[n.id] ?? Date.now();
        NotifStore.times[n.id] = Date.now();
        if (!root.covered) NotifStore.unseen++;
        const h = NotifStore.history.filter(x => x.id !== n.id);
        NotifStore.history = [n, ghost, ...h];
        if (NotifStore.dnd && n.urgency !== NotificationUrgency.Critical) return;
        playSound(n);
        const i = indexOf(n.id);
        if (i >= 0) { popups.setProperty(i, "nid", gid); rev++; }
        show(n.id);
    }

    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        anchors { top: true; right: true }
        margins { top: Style.barHeight + 10; right: 10 }
        // room for the slide in, and for stepping aside from a popup
        implicitWidth: root.width + 40 + root.aside
        implicitHeight: (screen?.height ?? 1080) - Style.barHeight - 20
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-notif"
        // the keyboard only while a reply is being typed
        WlrLayershell.keyboardFocus: root.replyNid ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        mask: Region { item: root.covered ? none : stack }
        Item { id: none }

        // a bar popup open over the stack on this screen (the control center): the
        // stack docks under it, at its width, and follows it as it grows and shrinks
        readonly property var dock: {
            const r = Popup.panel;
            if (root.covered || Popup.open === "" || Popup.screen !== win.screen || r.width <= 0) return null;
            const sw = win.screen?.width ?? 1920;
            if (r.x + r.width < sw - 10 - root.width) return null;      // no overlap
            return { x: r.x - (sw - 10 - win.width), y: r.y + r.height + 10 - win.margins.top, w: r.width };
        }
        readonly property bool shift: dock !== null                        // for `status`

        Item {
            id: stack
            x: win.dock ? win.dock.x : win.width - root.width
            y: win.dock ? win.dock.y : 0
            width: root.cardW
            height: root.stackHeight
            Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            // the side panel lists them itself: the stack fades while it's open
            opacity: root.covered ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Behavior on x { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

            HoverHandler {
                onHoveredChanged: {
                    if (hovered) { collapse.stop(); root.hovered = true; }
                    else collapse.restart();
                }
            }
            Timer { id: collapse; interval: 350; onTriggered: root.hovered = false }

            Repeater {
                id: cards
                model: popups
                delegate: Item {
                    id: slot
                    required property int nid
                    required property bool leaving
                    readonly property alias card: c
                    readonly property var p: root.pos[nid] ?? ({ y: 0, scale: 1, opacity: 1, z: 0, peek: false })
                    property bool entered: false
                    Component.onCompleted: entered = true

                    width: root.cardW
                    height: c.height
                    onHeightChanged: root.setHeight(nid, height)
                    z: p.z
                    y: p.y
                    x: entered && !leaving ? 0 : root.width + 40
                    transformOrigin: Item.Bottom
                    scale: p.scale
                    opacity: leaving ? 0 : p.opacity
                    Behavior on x { NumberAnimation { duration: slot.leaving ? 340 : 460; easing.type: slot.leaving ? Easing.InCubic : Easing.OutCubic } }
                    Behavior on y { enabled: slot.entered; NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 300 } }
                    Timer { running: slot.leaving; interval: 360; onTriggered: root.purge(slot.nid) }

                    NotificationCard {
                        id: c
                        width: root.cardW
                        notification: root.byId[slot.nid] ?? null
                        hotkeys: slot.nid === root.targetNid && !slot.p.peek
                        replying: slot.nid === root.replyNid
                        held: root.expanded
                        onExpired: root.hide(slot.nid)
                        onReplyRequested: root.replyNid = slot.nid
                        onReplyFinished: if (root.replyNid === slot.nid) root.replyNid = 0
                    }
                    Rectangle {                         // a peeking card shows only its edge
                        anchors.fill: c
                        color: Qt.alpha(Theme.c.surface, 0.97)
                        border.width: 1
                        border.color: Theme.c.border
                        opacity: slot.p.peek ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                    }
                }
            }
        }
    }
    readonly property int aside: 480
    readonly property real cardW: win.dock ? win.dock.w : root.width
    readonly property bool covered: Popup.open === "side" && Popup.screen === win.screen

    GlobalShortcut {                                  // Super+D (hypr binds.lua: global)
        name: "dnd"
        description: "Do Not Disturb on or off"
        onPressed: NotifStore.setDnd(!NotifStore.dnd)
    }
    IpcHandler {
        target: "notifications"
        function status(): string {
            return "popups " + root.live.length + "   expanded " + root.expanded + "   docked " + win.shift + "   dnd " + NotifStore.dnd + "   history " + NotifStore.history.length + "   gaming " + root.gaming;
        }
        function list(): string {
            return NotifStore.history.map(n => n.id + "   " + n.appName + "   " + n.summary + "   timeout " + n.expireTimeout + "   icon [" + n.appIcon + "]   image [" + n.image + "]   entry [" + n.desktopEntry + "]").join("\n");
        }
        function actions(id: int): string {
            const n = root.byId[id];
            if (!n) return "no such notification";
            return (n.actions ?? []).map(a => a.identifier + "   " + a.text).join("\n") + "\nhints " + JSON.stringify(n.hints ?? {});
        }
        function act(i: int): string {        // Super+Alt+1-4
            const c = root.targetCard();
            return c && c.run(i - 1) ? "ok" : "nothing to do";
        }
        function reply(): string {            // Super+Alt+R
            const c = root.targetCard();
            if (!c) return "nothing to do";
            if (c.n?.hasInlineReply) { root.replyNid = root.targetNid; return "replying"; }
            // no inline reply: the app's own Reply action, if it has one
            const i = c.actions.findIndex(a => /reply/i.test(a.text));
            return i >= 0 && c.run(i) ? "ok" : "nothing to do";
        }
        function dismiss(): string {          // Super+Alt+X: the newest card
            if (!root.live.length) return "nothing to do";
            const nid = root.targetNid || root.live[0];
            const n = root.byId[nid];
            if (n?.resident) root.hide(nid); else n?.dismiss();
            return "ok";
        }
        function dnd(on: bool): void { NotifStore.setDnd(on); }
        function clear(): void {
            NotifStore.clear();
        }
        function snapshot(path: string): void {
            stack.grabToImage(r => r.saveToFile(path));
        }
    }
}
