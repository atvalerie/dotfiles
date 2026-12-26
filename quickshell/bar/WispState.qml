pragma Singleton
// Claude plan limits per account, from wisp's core (`wisp limits --json`), asked every
// minute. The core keeps them fresh itself, so this only reads what it holds.
// Windows shown: 5 hours, 7 days, and the 7 days that count Fable alone.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property var cmd: ["bun", Quickshell.env("HOME") + "/Projects/wisp/src/main.ts", "limits", "--json"]
    readonly property var shown: [
        { name: "five_hour", label: "5 hours" },
        { name: "seven_day", label: "7 days" },
        { name: "seven_day_fable", label: "Fable" }
    ]
    // [{ label, at, windows: [{ label, used, resetsAt } or null, in `shown` order] }]
    property var accounts: []
    property bool refreshing: false
    readonly property bool active: accounts.length > 0

    function parse(text) {
        let data;
        try { data = JSON.parse(text); } catch (e) { root.accounts = []; return; }
        const out = [];
        for (const p of data.profiles ?? []) {
            const ws = root.shown.map(s => {
                const w = (p.windows ?? []).find(x => x.name === s.name);
                return w ? { label: s.label, used: w.used, resetsAt: w.resetsAt } : null;
            });
            if (ws.some(w => w !== null)) out.push({ label: p.label, at: p.at, windows: ws });
        }
        root.accounts = out;
    }
    function refresh() {
        if (proc.running) return;
        root.refreshing = true;
        proc.command = root.cmd.concat(["--refresh"]);
        proc.running = true;
    }

    Process {
        id: proc
        command: root.cmd
        running: true
        stdout: StdioCollector { onStreamFinished: root.parse(text) }
        onExited: code => { root.refreshing = false; if (code !== 0) root.accounts = []; }
    }
    Timer {
        interval: 60000; running: true; repeat: true
        onTriggered: if (!proc.running) { proc.command = root.cmd; proc.running = true; }
    }
}
