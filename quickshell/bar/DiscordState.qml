pragma Singleton
// Discord, live, from the Cinder bridge's socket ($XDG_RUNTIME_DIR/cinder-discord.sock):
// you (mute, deafen, camera), the voice channel you're in (members, speaking, ping),
// your stream (viewers) and unread DMs. send("mute") and friends control it.
// Discord Phoenix's bridge (in the Sunbird fork) sends no DMs: bin/discord-dms reads
// those from its cache instead, every few seconds while it's connected.
//   qs ipc call discord status | mute | deafen | disconnect
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var state: null
    readonly property bool online: sock.connected && state !== null
    readonly property var me: state?.me ?? null
    readonly property var voice: state?.voice ?? null
    readonly property var stream: state?.stream ?? null
    readonly property bool phoenix: state?.client === "phoenix"
    property var cache: null
    readonly property var dms: (phoenix ? cache?.dms : state?.dms) ?? []
    readonly property int friendRequests: (phoenix ? cache?.friendRequests : state?.friendRequests) ?? 0
    readonly property int unread: dms.reduce((n, d) => n + d.count, 0)
    // mute and deafen show at once: Discord takes a couple of seconds to report back,
    // so the expected value stands in until it does (or 4 s pass)
    property var expect: ({})
    readonly property bool muted: expect.mute ?? me?.mute ?? false
    readonly property bool deafened: expect.deaf ?? me?.deaf ?? false
    Timer { id: settle; interval: 4000; onTriggered: root.expect = ({}) }
    onMeChanged: {
        const e = Object.assign({}, expect);
        if (e.mute !== undefined && me?.mute === e.mute) delete e.mute;
        if (e.deaf !== undefined && me?.deaf === e.deaf) delete e.deaf;
        expect = e;
    }

    function send(cmd, args) {
        if (!sock.connected) return;
        if (cmd === "mute") { expect = Object.assign({}, expect, { mute: !muted }); settle.restart(); }
        if (cmd === "deafen") { expect = Object.assign({}, expect, { deaf: !deafened }); settle.restart(); }
        sock.write(JSON.stringify(Object.assign({ cmd: cmd }, args ?? {})) + "\n");
        sock.flush();
    }
    // bring Discord forward, optionally on a DM or channel
    function open(channel, guild) {
        if (channel) send("open", { channel: channel, guild: guild ?? null });
        focus.running = true;
    }
    Process { id: focus; command: ["hyprctl", "dispatch", "hl.dsp.focus({ window = \"class:discord\" })"] }

    Socket {
        id: sock
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/cinder-discord.sock"
        parser: SplitParser {
            onRead: line => { try { root.state = JSON.parse(line); } catch (e) {} }
        }
        onConnectedChanged: if (!connected) { root.state = null; root.cache = null; }
    }
    Timer {
        interval: 3000; repeat: true; triggeredOnStart: true
        running: root.phoenix
        onTriggered: if (!dmsProc.running) dmsProc.running = true
    }
    Process {
        id: dmsProc
        command: [Quickshell.env("HOME") + "/dotfiles/bin/discord-dms"]
        stdout: StdioCollector {
            onStreamFinished: { try { if (text.trim()) root.cache = JSON.parse(text); } catch (e) {} }
        }
    }
    // Discord not running yet, or restarted: keep trying quietly
    // (only connect once the socket file exists, so a closed Discord doesn't fill the log)
    Timer {
        id: retry
        interval: 3000; repeat: true; running: !sock.connected
        onTriggered: probe.running = true
    }
    Process {
        id: probe
        command: ["test", "-S", sock.path]
        onExited: code => { if (code === 0 && !sock.connected) sock.connected = true; }
    }

    IpcHandler {
        target: "discord"
        function status(): string {
            if (!root.online) return "offline";
            const v = root.voice;
            return (v ? "voice   " + v.channel + "   " + v.members.length + " in   " + v.ping + "ms" : "not in voice")
                + (root.stream ? "   live, " + root.stream.viewers + " watching" : "")
                + "   mute " + root.muted + "   deaf " + root.deafened
                + "   unread " + root.unread + " in " + root.dms.length + " DMs";
        }
        function mute(): void { root.send("mute"); }
        function deafen(): void { root.send("deafen"); }
        function disconnect(): void { root.send("disconnect"); }
    }
}
