// School day from ~/.cache/school.json (bin/school-sync), said in plain words.
// Shows today while lessons remain, otherwise the next school day.
//   w (wide): headline, the day as a row of lesson cards, exams / new grades line
//   m, l: headline and the lessons as lines, as many as fit (l: the whole day)
import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme
import qs.bar

Item {
    id: root
    property string size: "w"
    property bool active: true
    property string style: "card"
    property string align: "right"
    property bool hovered: false

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.cache/school.json"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
    }
    readonly property var school: { try { return JSON.parse(file.text()); } catch (e) { return null; } }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property string today: Qt.formatDate(clock.date, "yyyy-MM-dd")
    readonly property int nowMin: clock.date.getHours() * 60 + clock.date.getMinutes()
    function mins(t) { const p = (t || "0:0").split(":"); return +p[0] * 60 + +p[1]; }
    // not part of your day: cancelled, moved away, or excused (config/school.json)
    function gone(l) { return l.status === "cancelled" || l.status === "moved" || l.status === "excused"; }
    function struck(l) { return l.status === "cancelled" || l.status === "moved"; }
    function date(d) { return new Date(d + "T12:00"); }
    function daysFrom(d) { return Math.round((date(d) - date(today)) / 86400000); }
    function dayName(d, withDay) {
        const n = daysFrom(d), wd = Qt.formatDate(date(d), "dddd");
        if (n === 0) return "Today";
        if (n === 1) return withDay ? "Tomorrow, " + wd : "tomorrow";
        if (n < 0) return Qt.formatDate(date(d), "d MMM");
        return n < 7 ? wd : Qt.formatDate(date(d), "dddd d MMM");
    }
    function inMin(m) { return m < 60 ? m + " min" : Math.floor(m / 60) + "h " + (m % 60) + "m"; }
    function shortDay(d) { return daysFrom(d) === 0 ? "today" : daysFrom(d) === 1 ? "tomorrow" : Qt.formatDate(date(d), "ddd d MMM"); }

    readonly property string shown: {
        const days = school?.days ?? {};
        if ((days[today] ?? []).some(l => !gone(l) && mins(l.end) > nowMin)) return today;
        return Object.keys(days).sort().find(d => d > today && days[d].some(l => !gone(l))) ?? "";
    }
    readonly property var lessons: school?.days?.[shown] ?? []
    readonly property var real: lessons.filter(l => !gone(l))
    readonly property bool isToday: shown === today
    readonly property var current: isToday ? real.find(l => mins(l.start) <= nowMin && nowMin < mins(l.end)) ?? null : null
    readonly property var next: isToday ? real.find(l => mins(l.start) > nowMin) ?? null : null

    readonly property string headline: {
        if (!school) return "No school data yet";
        if (!shown) return "No lessons for two weeks";
        if (current) return "Now: " + current.subject;
        if (next) return "Next: " + next.subject;
        return dayName(shown, true);
    }
    readonly property string detail: {
        if (!school || !shown) return "";
        const room = l => l.room ? "   room " + l.room : "";
        if (current) return "until " + current.end + ", " + inMin(mins(current.end) - nowMin) + " left" + room(current)
                            + (next ? "   then " + next.subject + " at " + next.start : "   last lesson today");
        if (next) return next.start + ", in " + inMin(mins(next.start) - nowMin) + room(next)
                         + "   " + real.filter(l => mins(l.start) > nowMin).length + " left today, until " + real[real.length - 1].end;
        const first = real[0], last = real[real.length - 1];
        let s = first.start + " to " + last.end + "   " + real.length + (real.length === 1 ? " lesson" : " lessons");
        const skipped = lessons.filter(l => struck(l) && mins(l.start) < mins(first.start)).length;
        if (skipped) s += "   " + (skipped === 1 ? "first lesson cancelled" : "first " + skipped + " lessons cancelled");
        return s;
    }
    // exams, homework, new grades: said as sentences
    readonly property string extras: {
        if (!school) return "";
        const parts = [];
        const ex = (school.exams ?? []).filter(e => daysFrom(e.date) <= 14);
        if (ex.length) parts.push(ex.slice(0, 2).map(e => (e.type || "Exam") + " in " + e.subject + " " + shortDay(e.date)).join("   "));
        else parts.push("No exams in the next two weeks");
        const hw = (school.homework ?? []).filter(h => daysFrom(h.date) <= 7);
        if (hw.length) parts.push("Homework for " + hw[0].subject + " due " + shortDay(hw[0].date));
        const g = (school.grades ?? []).filter(g => daysFrom(g.date.slice(0, 10)) >= -3);
        if (g.length) parts.push("New grade: " + g[0].value + " in " + g[0].subject + ", " + (daysFrom(g[0].date.slice(0, 10)) === 0 ? "today"
                                  : daysFrom(g[0].date.slice(0, 10)) === -1 ? "yesterday" : Qt.formatDate(date(g[0].date.slice(0, 10)), "dddd")));
        const unread = school.messages?.unread ?? 0;
        if (unread) parts.push(unread + (unread === 1 ? " unread message" : " unread messages"));
        return parts.join("      ");
    }

    // ---------------------------------------------------------------- headline
    WText {
        id: head
        width: parent.width
        role: "hero"
        font.pixelSize: 30
        // long subjects and the empty-fortnight line shrink to fit instead of cutting off
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 18
        text: root.headline
    }
    WText {
        id: sub
        anchors { top: head.bottom; topMargin: 6 }
        width: parent.width
        role: "body"
        color: Theme.c.text
        text: root.detail
    }

    // ---------------------------------------------------------------- w: the day as cards
    Row {
        id: cards
        visible: root.size === "w"
        anchors { top: sub.bottom; topMargin: 18 }
        width: parent.width
        spacing: 8
        readonly property int n: Math.max(1, root.lessons.length)
        Repeater {
            model: root.size === "w" ? root.lessons : []
            Rectangle {
                required property var modelData
                readonly property var l: modelData
                readonly property bool off: root.gone(l)
                readonly property bool now: root.current !== null && root.current.id === l.id
                readonly property bool past: root.isToday && root.mins(l.end) <= root.nowMin
                width: (cards.width - (cards.n - 1) * cards.spacing) / cards.n
                height: root.height - cards.y - 34
                color: now ? Qt.alpha(Theme.c.accent, 0.22)
                     : off ? "transparent"
                     : l.status === "movedin" ? Qt.alpha(Theme.c.accent2, 0.10)
                     : Qt.alpha(Theme.c.text, past ? 0.03 : 0.07)
                border.width: 1
                border.color: now ? Theme.c.accent : l.status === "movedin" ? Theme.c.accent2
                            : off ? Qt.alpha(Theme.c.text, 0.12) : "transparent"
                opacity: past ? 0.5 : 1

                Column {
                    x: 10; y: 9
                    width: parent.width - 20
                    spacing: 2
                    WText { role: "small"; color: parent.parent.off ? WStyle.mute : WStyle.dim
                            text: parent.parent.l.start + "   " + parent.parent.l.end }
                    WText {
                        width: parent.width
                        role: "body"
                        font.weight: 600
                        color: parent.parent.off ? WStyle.mute : Theme.c.text
                        font.strikeout: root.struck(parent.parent.l)
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        text: parent.parent.l.subject
                    }
                }
                WText {                                    // room, or what happened
                    x: 10; anchors { bottom: parent.bottom; bottomMargin: 8 }
                    width: parent.width - 20
                    role: "small"
                    readonly property var l: parent.l
                    color: l.status === "normal" || l.status === "excused" ? WStyle.mute
                         : l.status === "movedin" ? Theme.c.accent2 : Theme.c.accent
                    text: l.status === "cancelled" ? "cancelled"
                        : l.status === "excused" ? "excused"
                        : l.status === "moved" ? "moved to " + root.shortDay(l.to.date) + " " + l.to.start
                        : l.status === "movedin" ? "moved from " + root.shortDay(l.from.date) + (l.room ? "   " + l.room : "")
                        : l.status === "substitute" ? "substitute" + (l.room ? "   " + l.room : "")
                        : l.room ? "room " + l.room : ""
                }
            }
        }
    }

    // ---------------------------------------------------------------- m: the lessons as lines
    Column {
        id: lines
        visible: root.size !== "w"
        anchors { top: sub.bottom; topMargin: 12 }
        width: parent.width
        readonly property int rowH: 20
        readonly property int fits: Math.max(1, Math.floor((root.height - y) / rowH))
        readonly property var rows: root.lessons.filter(l => !root.isToday || root.mins(l.end) > root.nowMin)
        readonly property int extra: rows.length > fits ? rows.length - fits + 1 : 0
        Repeater {
            model: root.size !== "w" ? lines.rows.slice(0, lines.extra ? lines.fits - 1 : lines.fits) : []
            Item {
                required property var modelData
                readonly property bool off: root.gone(modelData)
                width: parent.width; height: lines.rowH
                WText { width: 48; anchors.verticalCenter: parent.verticalCenter; role: "small"; text: modelData.start }
                WText {
                    x: 52; width: parent.width - 52 - 64
                    anchors.verticalCenter: parent.verticalCenter
                    role: "body"
                    color: parent.off ? WStyle.mute : Theme.c.text
                    font.strikeout: root.struck(modelData)
                    text: modelData.subject
                }
                WText {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: 60; horizontalAlignment: Text.AlignRight
                    role: "small"
                    color: modelData.status === "normal" || modelData.status === "excused" ? WStyle.mute : modelData.status === "movedin" ? Theme.c.accent2 : Theme.c.accent
                    text: modelData.status === "cancelled" ? "cancelled" : modelData.status === "moved" ? "moved"
                        : modelData.status === "excused" ? "excused"
                        : modelData.room
                }
            }
        }
        WText {
            visible: lines.extra > 0
            height: lines.rowH; verticalAlignment: Text.AlignVCenter
            x: 52; role: "small"
            text: "and " + lines.extra + " more, until " + (lines.rows[lines.rows.length - 1]?.end ?? "")
        }
    }

    // ---------------------------------------------------------------- w: the rest, in words
    WText {
        visible: root.size === "w"
        anchors.bottom: parent.bottom
        width: parent.width
        role: "small"
        color: WStyle.dim
        text: root.extras
    }
}
