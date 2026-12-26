// Desktop alerts for calendar events (iCloud keeps its own alerts on the devices,
// not in the events): timed events `lead` minutes before they start (or as soon as
// we're running, if that's later and the event hasn't started), all-day events at
// `morning` o'clock on the day. Each fires once; fired keys survive restarts.
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    property int lead: 15
    property int morning: 8

    FileView {
        id: calFile
        path: Quickshell.env("HOME") + "/.cache/calendar.json"
        watchChanges: true; onFileChanged: reload(); printErrors: false
    }
    readonly property var events: { try { return JSON.parse(calFile.text()).events ?? []; } catch (e) { return []; } }

    FileView {
        id: firedFile
        path: Quickshell.env("HOME") + "/.local/state/calendar-alerts.json"
        printErrors: false
        atomicWrites: true
        onLoaded: { try { root.fired = JSON.parse(text()); } catch (e) { root.fired = {}; } root.ready = true; }
        onLoadFailed: { root.fired = {}; root.ready = true; }
    }
    property var fired: ({})          // key -> time fired (ms)
    property bool ready: false

    function parse(s) {               // "YYYY-MM-DD" or "YYYY-MM-DDTHH:MM", local time
        const [d, t] = s.split("T");
        const [y, m, dd] = d.split("-").map(Number);
        const [hh, mm] = (t ?? "00:00").split(":").map(Number);
        return new Date(y, m - 1, dd, hh, mm);
    }
    function hm(d) { return Qt.formatTime(d, "HH:mm"); }

    function notify(title, body) {
        const p = notifier.createObject(root, { command: ["notify-send", "-a", "Calendar", "-i", "x-office-calendar", title, body] });
        p.running = true;
    }
    Component { id: notifier; Process { onExited: destroy() } }

    function check() {
        if (!ready) return;
        const now = new Date(), changed = [];
        for (const e of events) {
            const start = parse(e.start);
            const key = e.uid + "@" + e.start;
            if (fired[key]) continue;
            if (e.allDay) {
                const at = new Date(start); at.setHours(morning, 0, 0, 0);
                const end = parse(e.end || e.start); end.setHours(23, 59, 0, 0);
                if (now >= at && now <= end && start.toDateString() === now.toDateString()) {
                    notify("Today: " + e.title, e.location || e.calendar);
                    changed.push(key);
                }
            } else {
                const mins = (start - now) / 60000;
                if (mins <= lead && mins > -1) {
                    const end = e.end ? parse(e.end) : null;
                    const when = mins < 1 ? "now" : "in " + Math.round(mins) + " min";
                    notify(e.title + " " + when,
                           hm(start) + (end ? " to " + hm(end) : "") + (e.location ? "   " + e.location : ""));
                    changed.push(key);
                }
            }
        }
        if (!changed.length) return;
        const f = Object.assign({}, fired), t = Date.now();
        changed.forEach(k => f[k] = t);
        for (const k in f) if (t - f[k] > 3 * 86400000) delete f[k];     // forget old ones
        fired = f;
        firedFile.setText(JSON.stringify(f));
    }

    Timer { interval: 30000; repeat: true; running: true; triggeredOnStart: true; onTriggered: root.check() }
    onReadyChanged: check()
    onEventsChanged: check()

    IpcHandler {
        target: "calendarAlerts"
        function test(): void { root.notify("Dentysta in 15 min", "13:30 to 14:30   test alert"); }
        function status(): string { return "events " + root.events.length + "   fired " + Object.keys(root.fired).length + "   ready " + root.ready; }
    }
}
