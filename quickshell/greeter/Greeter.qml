// Cinder login screen: the lock screen's look (LockView) on every monitor,
// logging in through greetd. Runs as the `greeter` user inside a small Hyprland
// (greeter/hyprland.lua), from the system copy bin/install-greeter makes.
//   CINDER_GREETER_USER   who logs in (set by the installer)
//   CINDER_SESSION        the session to start (default: start-hyprland, as Ly did)
// Power buttons bottom right on the main monitor.
//   CINDER_GREETER_SNAPSHOT=<png>   test run: takes no keyboard, saves the main
//                                   monitor's view there after a moment, quits
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd
import qs.theme
import qs.bar
import qs.lock

Scope {
    id: root

    readonly property string home: Theme.mainMonitor   // the main monitor (Theme.qml)
    readonly property string user: Quickshell.env("CINDER_GREETER_USER") || ""   // set by bin/install-greeter
    readonly property string session: Quickshell.env("CINDER_SESSION") || "start-hyprland"

    // what LockView reads
    property string password: ""
    property bool checking: false
    property string error: ""
    property int fails: 0
    property bool caps: false
    property date lockedAt: new Date()
    readonly property var newNotifs: []
    readonly property string hint: "Log in as " + user
    readonly property string snapshot: Quickshell.env("CINDER_GREETER_SNAPSHOT") || ""

    function submit() {
        if (checking || password === "") return;
        error = "";
        checking = true;
        Greetd.createSession(user);
    }

    Connections {
        target: Greetd
        function onAuthMessage(message, isError, responseRequired, echoResponse) {
            if (responseRequired) Greetd.respond(root.password);
            else if (isError) root.error = message;
        }
        function onReadyToLaunch() {
            Greetd.launch([root.session]);
        }
        function onAuthFailure(message) {
            root.checking = false;
            root.password = "";
            root.fails++;
            root.error = "Wrong password";
        }
        function onError(e) {
            root.checking = false;
            root.password = "";
            root.error = "Login failed: " + e;
            Greetd.cancelSession();
        }
    }

    // caps lock, from the greeter Hyprland's keyboard state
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
    Timer { interval: 500; repeat: true; running: true; onTriggered: root.keyed() }

    Process { id: power }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            readonly property bool main: modelData.name === root.home || Quickshell.screens.length === 1
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "cinder-greeter"
            WlrLayershell.keyboardFocus: root.snapshot !== "" ? WlrKeyboardFocus.None
                                       : main ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: "black"

            Timer {
                running: root.snapshot !== "" && win.main
                interval: 2500
                onTriggered: content.grabToImage(r => { r.saveToFile(root.snapshot); Qt.quit(); })
            }
            Item {
            id: content
            anchors.fill: parent
            LockView {
                anchors.fill: parent
                lock: root
                screen: win.modelData
                main: false
            }

            // power, bottom right of the main monitor
            Row {
                visible: win.main
                anchors { right: parent.right; bottom: parent.bottom; margins: 28 }
                spacing: 8
                Repeater {
                    model: [
                        { g: "\u{F0709}", tip: "Restart",   cmd: ["systemctl", "reboot"] },
                        { g: "\u{F0425}", tip: "Shut down", cmd: ["systemctl", "poweroff"] }
                    ]
                    Rectangle {
                        required property var modelData
                        width: 40; height: 40
                        color: pm.containsMouse ? Qt.alpha(Theme.c.surface, 0.85) : Qt.alpha(Theme.c.surface, 0.5)
                        border.width: 1
                        border.color: pm.containsMouse ? Theme.c.accent : Theme.c.barBorder
                        Text {
                            anchors.centerIn: parent
                            text: parent.modelData.g
                            font.family: Style.mono
                            font.pixelSize: 18
                            color: pm.containsMouse ? Theme.c.accent : Qt.alpha(Theme.c.text, 0.78)
                        }
                        MouseArea {
                            id: pm
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: { power.command = parent.modelData.cmd; power.running = true; }
                        }
                    }
                }
            }
            }
        }
    }
}
