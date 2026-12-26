pragma Singleton
// Food orders from bin/pyszne for the bar (Food.qml), polled once for all screens:
// every minute while something is coming, every three minutes otherwise. A status
// change sends a notification. While an order is active, `pyszne watch` keeps the
// live feed open: status changes come in at once, and a courier who shares their
// location shows up as a distance to your door. When the order is done it stays in
// the bar as "delivered" for ten minutes, with a notification that waits for you.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme

Singleton {
    id: root
    property var orders: []
    property var done: null              // the order that just finished, shown for a while
    readonly property var active: orders.length ? orders[0] : null
    readonly property var o: active ?? done
    property string lastLabel: ""
    property var courier: null           // { meters, at } from the live feed
    property bool live: false            // the feed is connected

    function far(m) {
        if (m === null || m === undefined) return "";
        return m < 1000 ? Math.round(m / 10) * 10 + " m" : (m / 1000).toFixed(1).replace(".", ",") + " km";
    }

    function eta(x) {
        if (!x) return "";
        if (x.etaTo === 0) return "any minute";                 // past the window
        if (x.etaFrom !== null && x.etaTo !== null) return (x.etaFrom === 0 ? "up to " : x.etaFrom + "-") + x.etaTo + " min";
        if (x.etaMinutes !== null) return x.etaMinutes + " min";
        return "";
    }
    Process {
        id: poll
        command: [Theme.cinderRoot + "/bin/pyszne", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let d;
                try { d = JSON.parse(text); } catch (e) { return; }
                if (!d.orders) return;                       // an error: keep what we had
                const before = root.active;
                root.orders = d.orders;
                if (before && !d.orders.some(x => x.id === before.id)) {
                    // gone from the active list: delivered (or cancelled, the order
                    // list would say; delivered is what nearly always happened)
                    root.done = Object.assign({}, before, { label: "delivered", status: "Completed",
                        etaFrom: null, etaTo: null, etaMinutes: null, delayed: false,
                        step: before.steps, window: Qt.formatTime(new Date(), "hh:mm") });
                    root.courier = null;
                    doneTimer.restart();
                    notify.command = ["notify-send", "-a", "Pyszne", "-i", "food", "-u", "critical",
                                      "Your food is here", before.restaurant];
                    notify.running = true;
                    root.lastLabel = "";
                    return;
                }
                if (root.active) { root.done = null; doneTimer.stop(); }
                const now = root.o ? root.o.restaurant + ": " + root.o.label : "";
                if (now && root.lastLabel && now !== root.lastLabel) {
                    notify.command = ["notify-send", "-a", "Pyszne", "-i", "food",
                                      root.o.restaurant, root.o.label + (root.eta(root.o) ? ", " + root.eta(root.o) : "")];
                    notify.running = true;
                }
                root.lastLabel = now;
            }
        }
    }
    Process { id: notify }

    Process {
        id: watch
        command: [Theme.cinderRoot + "/bin/pyszne", "watch"]
        running: root.active !== null
        stdout: SplitParser {
            onRead: line => {
                let e;
                try { e = JSON.parse(line); } catch (x) { return; }
                if (e.event === "connected") root.live = true;
                else if (e.event === "disconnected" || e.event === "none") root.live = false;
                else if (e.event === "courier") root.courier = { meters: e.meters, at: e.at };
                else if (!poll.running) poll.running = true;     // status/details/route changed
            }
        }
        onExited: { root.live = false; if (root.active) rewatch.restart(); }
    }
    Timer { id: rewatch; interval: 30000; onTriggered: if (root.active && !watch.running) watch.running = true }
    Timer { id: doneTimer; interval: 600000; onTriggered: root.done = null }
    Timer {
        interval: root.active ? 60000 : 180000
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: if (!poll.running) poll.running = true
    }
}
