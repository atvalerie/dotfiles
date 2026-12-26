// Cinder lock screen: a Wayland session lock (ext-session-lock) drawn over the
// desktop's sky, password checked through PAM (/etc/pam.d/hyprlock, which hyprlock
// installs: auth from `login`). The main monitor also shows what came in while
// you were away: unread Discord DMs, new notifications with their text,
// what's playing.
//   qs ipc call lock lock | unlock | status
//   qs ipc call lock preview true|false   (the main screen's look in a normal
//                                          overlay, nothing locked; for screenshots)
// A marker file in $XDG_RUNTIME_DIR survives a Quickshell crash or restart, so the
// next instance locks again straight away (Hyprland keeps the session locked in
// between: misc.allow_session_lock_restore).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.notifications
import qs.theme

Scope {
    id: root

    readonly property string home: Theme.mainMonitor   // the main monitor (Theme.qml)
    readonly property string marker: Quickshell.env("XDG_RUNTIME_DIR") + "/cinder-locked"

    property bool locked: false
    property bool preview: false
    property string password: ""
    property bool checking: false
    property string error: ""
    property int fails: 0
    property bool caps: false
    property date lockedAt: new Date()
    property var seenNotifs: []                     // notification ids already there at lock time

    // what arrived since locking (newest first)
    readonly property var newNotifs: {
        const seen = new Set(seenNotifs);
        const out = [], keys = new Set();
        for (const n of NotifStore.history) {
            if (!n || seen.has(n.id)) continue;
            const k = n.appName + "\n" + n.summary;
            if (keys.has(k)) continue;
            keys.add(k);
            out.push({ app: n.appName || "", summary: n.summary || "",
                       body: (n.body || "").replace(/<[^>]*>/g, "").trim() });
        }
        return out;
    }

    function lock() {
        if (locked) return;
        password = ""; error = ""; fails = 0; checking = false;
        lockedAt = new Date();
        seenNotifs = NotifStore.history.map(n => n.id);
        locked = true;
        markOn.running = true;
        capsCheck.running = true;
    }
    function unlock() {
        if (pam.active) pam.abort();
        locked = false;
        password = ""; checking = false;
        markOff.running = true;
    }
    function submit() {
        if (checking || password === "") return;
        error = "";
        checking = true;
        if (!pam.start()) { checking = false; error = "Couldn't start the password check"; }
    }

    PamContext {
        id: pam
        config: "hyprlock"
        onPamMessage: {
            if (responseRequired) respond(root.password);
            else if (messageIsError) root.error = message;
        }
        onCompleted: result => {
            root.checking = false;
            if (result === PamResult.Success) { root.unlock(); return; }
            root.password = "";
            root.fails++;
            root.error = result === PamResult.MaxTries ? "Too many tries, wait a moment" : "Wrong password";
        }
        onError: e => {
            root.checking = false;
            root.password = "";
            root.error = "Password check failed: " + PamError.toString(e);
        }
    }

    // caps lock, from Hyprland's keyboard state: checked twice a second while
    // locked (so the warning follows the key itself) and right after each key
    Process {
        id: capsCheck
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const kb = JSON.parse(text).keyboards ?? [];
                    root.caps = kb.some(k => k.main && k.capsLock) || (kb.length > 0 && kb.every(k => k.capsLock));
                } catch (e) {}
            }
        }
    }
    function keyed() { if (!capsCheck.running) capsCheck.running = true; }
    Timer {
        interval: 500; repeat: true
        running: root.locked || root.preview
        onTriggered: root.keyed()
    }

    Process { id: markOn;  command: ["touch", root.marker] }
    Process { id: markOff; command: ["rm", "-f", root.marker] }
    Process {                                       // relock after a crash or restart
        running: true
        command: ["test", "-e", root.marker]
        onExited: code => { if (code === 0) root.lock(); }
    }

    WlSessionLock {
        locked: root.locked
        WlSessionLockSurface {
            id: surf
            color: "black"
            LockView {
                anchors.fill: parent
                lock: root
                screen: surf.screen
                main: surf.screen?.name === root.home
            }
        }
    }

    // preview: the same view on an overlay layer that takes no keyboard
    Variants {
        id: previews
        model: root.preview ? Quickshell.screens.filter(s => s.name === root.home) : []
        PanelWindow {
            id: pv
            required property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-lock-preview"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: "black"
            LockView {
                id: pview
                anchors.fill: parent
                lock: root
                screen: pv.modelData
                main: true
            }
            function snapshot(path) { pview.grabToImage(r => r.saveToFile(path)); }
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { root.lock(); }
        function unlock(): void { root.unlock(); }
        function preview(on: bool): void { root.preview = on; }
        function snapshot(path: string): void {
            for (let i = 0; i < previews.instances.length; i++) previews.instances[i].snapshot(path);
        }
        function status(): string {
            return (root.locked ? "locked since " + root.lockedAt.toLocaleTimeString() : "unlocked")
                 + "   checking " + root.checking + "   fails " + root.fails
                 + "   new notifications " + root.newNotifs.length + "   caps " + root.caps;
        }
    }
}
