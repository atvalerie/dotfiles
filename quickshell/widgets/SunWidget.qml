// The next sun event as the hero ("15:21", "Sunset in 2h 10m"), with today's
// sun path as a small chart. Same maths as the sky shader.
//   s: hero + strip   m: hero + details left, chart right
import QtQuick
import Quickshell
import qs.theme
import qs.bar
import qs.background

Item {
    id: root
    property string size: "s"
    property bool active: true
    property string style: "card"
    property string align: "right"
    property bool hovered: false

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property var today: Sky.sunEvents(clock.date)
    readonly property var next: {
        const now = clock.date, e = today;
        if (e.rise && now < e.rise) return { name: "Sunrise", at: e.rise };
        if (e.set && now < e.set) return { name: "Sunset", at: e.set };
        const t = new Date(now); t.setDate(t.getDate() + 1);
        return { name: "Sunrise", at: Sky.sunEvents(t).rise };
    }
    function hm(d) { return d ? Qt.formatDateTime(d, "HH:mm") : "--:--"; }
    function dur(ms) {
        const m = Math.max(0, Math.round(ms / 60000));
        return m < 60 ? m + "m" : Math.floor(m / 60) + "h " + (m % 60) + "m";
    }

    Item {
        id: info
        width: root.size === "m" ? 150 : parent.width
        height: parent.height
        WText { id: hero; role: "hero"; text: root.hm(root.next.at) }
        WText {
            anchors { top: hero.bottom; topMargin: 4 }
            width: parent.width; role: "body"; color: Theme.c.text
            text: root.next.name + " in " + root.dur(root.next.at - clock.date)
        }
        Column {
            visible: root.size === "m"
            anchors.bottom: parent.bottom
            width: parent.width
            WText { width: parent.width; role: "small"; text: "Rise " + root.hm(root.today.rise) + "   Set " + root.hm(root.today.set) }
            WText { width: parent.width; role: "small"
                    text: root.today.rise && root.today.set ? root.dur(root.today.set - root.today.rise) + " of daylight" : "" }
        }
    }

    Canvas {
        id: chart
        x: root.size === "m" ? info.width + 16 : 0
        y: root.size === "m" ? 0 : parent.height - height
        width: parent.width - x
        height: root.size === "m" ? parent.height : 58
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections { target: clock; function onDateChanged() { chart.requestPaint(); } }
        Connections { target: root; function onHoveredChanged() { chart.requestPaint(); } }
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const d0 = new Date(clock.date); d0.setHours(0, 0, 0, 0);
            const pts = [];
            let lo = 90, hi = -90;
            for (let i = 0; i <= 96; i++) {
                const e = Sky.elevationAt(new Date(d0.getTime() + i * 900000));
                pts.push(e); lo = Math.min(lo, e); hi = Math.max(hi, e);
            }
            hi = Math.max(hi, 6);
            const pad = 6;
            const X = i => i / 96 * width;
            const Y = e => pad + (hi - e) / (hi - lo) * (height - 2 * pad);
            const hz = Math.round(Y(0)) + 0.5;
            // night below the horizon is cut off: only the part of the path above it is lit
            ctx.strokeStyle = String(Theme.c.border); ctx.lineWidth = 1;
            ctx.beginPath(); ctx.moveTo(0, hz); ctx.lineTo(width, hz); ctx.stroke();
            ctx.fillStyle = String(Qt.alpha(root.hovered ? Theme.c.accent : WStyle.mute, 0.22));
            ctx.beginPath(); ctx.moveTo(0, hz);
            for (let i = 0; i <= 96; i++) ctx.lineTo(X(i), Math.min(hz, Y(pts[i])));
            ctx.lineTo(width, hz); ctx.closePath(); ctx.fill();
            ctx.strokeStyle = String(WStyle.mute); ctx.lineWidth = 1.5;
            ctx.beginPath();
            for (let i = 0; i <= 96; i++) i ? ctx.lineTo(X(i), Y(pts[i])) : ctx.moveTo(X(i), Y(pts[i]));
            ctx.stroke();
            const n = (clock.date - d0) / 900000, en = Sky.elevationAt(clock.date);
            ctx.fillStyle = String(en > 0 ? (root.hovered ? Theme.c.accent2 : Theme.c.text) : WStyle.dim);
            ctx.beginPath(); ctx.arc(X(n), Y(en), 4.5, 0, Math.PI * 2); ctx.fill();
        }
    }
}
