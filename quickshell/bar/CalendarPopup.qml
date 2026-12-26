// Calendar popup under the bar clock (click the clock, or SUPER+C).
//   month grid (dots: events, exams)   agenda for the picked day (calendar events
//   from ~/.cache/calendar.json, school from ~/.cache/school.json)   the seven days
//   after it, a line per thing. Notifications are in the side panel (Super+N).
// Closes on Esc or a click outside.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.theme

Scope {
    id: root
    readonly property bool want: Popup.open === "calendar"

    // ---------------------------------------------------------------- data
    FileView {
        id: schoolFile
        path: Quickshell.env("HOME") + "/.cache/school.json"
        watchChanges: true; onFileChanged: reload(); printErrors: false
    }
    FileView {
        id: calFile
        path: Quickshell.env("HOME") + "/.cache/calendar.json"
        watchChanges: true; onFileChanged: reload(); printErrors: false
    }
    readonly property var school: { try { return JSON.parse(schoolFile.text()); } catch (e) { return null; } }
    readonly property var events: { try { return JSON.parse(calFile.text()).events ?? []; } catch (e) { return []; } }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    function iso(d) { return Qt.formatDate(d, "yyyy-MM-dd"); }
    function after(d, n) { const x = new Date(d + "T12:00"); x.setDate(x.getDate() + n); return iso(x); }
    readonly property string today: iso(clock.date)
    property string picked: today
    property int viewYear: clock.date.getFullYear()
    property int viewMonth: clock.date.getMonth()
    onWantChanged: if (want) { picked = today; viewYear = clock.date.getFullYear(); viewMonth = clock.date.getMonth(); }

    function eventsOn(d) {
        // ends are inclusive (an all-day event on one day has start date == end date);
        // a timed event ending exactly at midnight doesn't spill into the next day
        return events.filter(e => {
            const s0 = e.start.slice(0, 10), e0 = (e.end || e.start).slice(0, 10);
            if (!e.allDay && e0 > s0 && (e.end || "").slice(11) === "00:00" && e0 === d) return false;
            return s0 <= d && e0 >= d;
        })
                     .sort((a, b) => (a.allDay === b.allDay ? a.start.localeCompare(b.start) : a.allDay ? -1 : 1));
    }
    // iCloud gives #RRGGBBAA; Qt reads #AARRGGBB
    function calColor(c) { return /^#[0-9a-fA-F]{8}$/.test(c || "") ? "#" + c.slice(7) + c.slice(1, 7) : Theme.c.textDim; }
    function examsOn(d) { return (school?.exams ?? []).filter(e => e.date === d); }
    function homeworkOn(d) { return (school?.homework ?? []).filter(h => h.date === d); }
    function lessonsOn(d) { return school?.days?.[d] ?? []; }
    function gone(l) { return l.status === "cancelled" || l.status === "moved" || l.status === "excused"; }
    function dayTitle(d) {
        const x = new Date(d + "T12:00"), t = new Date(today + "T12:00");
        const n = Math.round((x - t) / 86400000);
        const full = Qt.formatDate(x, "dddd d MMMM");
        return n === 0 ? "Today   " + full : n === 1 ? "Tomorrow   " + full : n === -1 ? "Yesterday   " + full : full;
    }

    // ---------------------------------------------------------------- window
    PanelWindow {
        id: win
        screen: Popup.screen ?? Quickshell.screens[0]
        visible: root.want || panel.opacity > 0
        anchors.top: true
        margins.top: Style.barHeight + 6
        implicitWidth: 1180
        implicitHeight: 520
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-popup"
        WlrLayershell.keyboardFocus: root.want ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        Timer {                 // grab only once the window is mapped, or it clears at once
            id: armed
            property bool done: false
            interval: 120
            onTriggered: done = true
        }
        Connections {
            target: root
            function onWantChanged() { armed.done = false; if (root.want) armed.restart(); }
        }
        HyprlandFocusGrab {
            id: grab
            windows: [win]
            active: root.want && armed.done && !Popup.hold
            onCleared: if (!Popup.hold) Popup.close()
        }

        Rectangle {
            id: panel
            width: parent.width
            height: parent.height
            y: root.want ? 0 : -14
            opacity: root.want ? 1 : 0
            Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 180 } }
            color: Qt.alpha(Theme.c.surface, Theme.glass.popup ?? 0.85)
            border.width: 1
            border.color: Theme.c.border
            focus: root.want
            Keys.onEscapePressed: Popup.close()

            Row {
                x: 24; y: 22
                height: parent.height - 44
                spacing: 28

                // ------------------------------------------------ month
                Column {
                    width: 288
                    spacing: 10
                    Item {
                        width: parent.width; height: 28
                        T { anchors.verticalCenter: parent.verticalCenter; size: 18; weight: 600
                            text: Qt.formatDate(new Date(root.viewYear, root.viewMonth, 1), "MMMM yyyy") }
                        Row {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 4
                            Repeater {
                                model: [{ g: "‹", d: -1 }, { g: "›", d: 1 }]
                                Rectangle {
                                    required property var modelData
                                    width: 28; height: 26
                                    color: nav.containsMouse ? Theme.c.overlay : "transparent"
                                    T { anchors.centerIn: parent; size: 18; text: modelData.g; color: Theme.c.textDim }
                                    MouseArea {
                                        id: nav; anchors.fill: parent; hoverEnabled: true
                                        onClicked: {
                                            const m = root.viewMonth + modelData.d;
                                            root.viewYear += Math.floor(m / 12);
                                            root.viewMonth = (m + 12) % 12;
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Grid {
                        id: grid
                        columns: 7
                        readonly property int cw: 41
                        Repeater {
                            model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                            T { required property var modelData; width: grid.cw; height: 26; text: modelData
                                horizontalAlignment: Text.AlignHCenter; size: 12; color: Theme.c.textMute }
                        }
                        Repeater {
                            model: 42
                            Rectangle {
                                required property int index
                                readonly property var first: new Date(root.viewYear, root.viewMonth, 1)
                                readonly property var date: new Date(root.viewYear, root.viewMonth, 1 - ((first.getDay() + 6) % 7) + index)
                                readonly property string d: root.iso(date)
                                readonly property bool inMonth: date.getMonth() === root.viewMonth
                                readonly property bool isToday: d === root.today
                                readonly property bool isPicked: d === root.picked
                                readonly property bool hasEvent: root.eventsOn(d).length > 0
                                readonly property bool hasExam: root.examsOn(d).length > 0
                                width: grid.cw; height: 36
                                color: isToday ? Theme.c.accent : isPicked ? Theme.c.overlay : cellMouse.containsMouse ? Qt.alpha(Theme.c.text, 0.06) : "transparent"
                                border.width: isPicked && !isToday ? 1 : 0
                                border.color: Theme.c.accent
                                T {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: -2
                                    text: parent.date.getDate()
                                    size: 14; weight: parent.isToday ? 600 : 500
                                    color: parent.isToday ? Theme.c.onAccent : !parent.inMonth ? Theme.c.textMute
                                         : (parent.date.getDay() % 6 === 0) ? Theme.c.textDim : Theme.c.text
                                    opacity: parent.inMonth ? 1 : 0.5
                                }
                                Row {
                                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 }
                                    spacing: 3
                                    Rectangle { visible: parent.parent.hasEvent; width: 4; height: 4; radius: 2
                                                color: parent.parent.isToday ? Theme.c.onAccent : Theme.c.textDim }
                                    Rectangle { visible: parent.parent.hasExam; width: 4; height: 4; radius: 2
                                                color: parent.parent.isToday ? Theme.c.onAccent : Theme.c.accent2 }
                                }
                                MouseArea { id: cellMouse; anchors.fill: parent; hoverEnabled: true
                                            onClicked: { root.picked = parent.d; if (!parent.inMonth) { root.viewYear = parent.date.getFullYear(); root.viewMonth = parent.date.getMonth(); } } }
                            }
                        }
                    }
                    T {
                        visible: root.picked !== root.today
                        text: "Back to today"
                        size: 13; color: Theme.c.accent
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.picked = root.today; root.viewYear = clock.date.getFullYear(); root.viewMonth = clock.date.getMonth(); } }
                    }
                }

                Rectangle { width: 1; height: parent.height; color: Theme.c.border }

                // ------------------------------------------------ agenda
                Flickable {
                    width: 420
                    height: parent.height
                    contentHeight: agenda.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: agenda
                        width: parent.width
                        spacing: 22
                        Day { d: root.picked }
                    }
                }

                Rectangle { width: 1; height: parent.height; color: Theme.c.border }

                // ------------------------------------------------ the week after
                Flickable {
                    width: 1180 - 24 * 2 - 288 - 420 - 28 * 4 - 2
                    height: parent.height
                    contentHeight: week.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: week
                        width: parent.width
                        spacing: 14
                        T { text: "Coming up"; size: 16; weight: 600 }
                        Repeater {
                            model: [0, 1, 2, 3, 4, 5, 6]
                            CalendarBrief { cal: root; d: root.after(root.picked, modelData + 1) }
                        }
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------- one day
    component Day: Column {
        id: day
        property string d
        readonly property var evs: root.eventsOn(d)
        readonly property var lessons: root.lessonsOn(d)
        readonly property var real: lessons.filter(l => !root.gone(l))
        readonly property var exams: root.examsOn(d)
        readonly property var homework: root.homeworkOn(d)
        readonly property bool empty: evs.length === 0 && real.length === 0 && exams.length === 0 && homework.length === 0
        width: parent?.width ?? 300
        spacing: 7

        T { text: root.dayTitle(day.d); size: 16; weight: 600 }
        T { visible: day.empty; text: "Nothing planned"; size: 13; color: Theme.c.textMute }

        Repeater {                                  // calendar events
            model: day.evs
            Item {
                required property var modelData
                width: day.width; height: Math.max(et.implicitHeight, 20)
                T { id: when; width: 78; size: 13; color: Theme.c.textDim
                    text: modelData.allDay ? "all day"
                        : modelData.start.slice(0, 10) !== day.d ? "until " + modelData.end.slice(11, 16)
                        : modelData.start.slice(11, 16) + (modelData.end && modelData.end.slice(0, 10) === day.d ? "  " + modelData.end.slice(11, 16) : "") }
                Rectangle { x: 80; y: 3; width: 3; height: et.implicitHeight - 4; color: root.calColor(modelData.color) }
                Column {
                    id: et
                    x: 90; width: parent.width - 90
                    T { width: parent.width; size: 13; weight: 600; text: modelData.title; elide: Text.ElideRight }
                    T { visible: !!modelData.location; width: parent.width; size: 12; color: Theme.c.textMute
                        text: modelData.location ?? ""; elide: Text.ElideRight }
                }
            }
        }
        Repeater {                                  // exams, homework
            model: day.exams.map(e => ({ k: e.type || "Exam", t: e.subject }))
                   .concat(day.homework.map(h => ({ k: "Homework", t: h.subject })))
            Item {
                required property var modelData
                width: day.width; height: 20
                T { width: 82; size: 13; color: Theme.c.accent2; text: modelData.k }
                T { x: 86; width: parent.width - 86; size: 13; weight: 600; text: modelData.t; elide: Text.ElideRight }
            }
        }
        Item {                                      // school: summary, then every lesson
            visible: day.lessons.length > 0
            width: day.width; height: 22
            T { width: 82; size: 13; color: Theme.c.textDim; text: "school" }
            T { x: 86; width: parent.width - 86; size: 13; weight: 600
                text: day.real.length ? day.real[0].start + " to " + day.real[day.real.length - 1].end + "   "
                                        + day.real.length + (day.real.length === 1 ? " lesson" : " lessons")
                                      : "no lessons" }
        }
        Repeater {
            model: day.lessons
            Item {
                required property var modelData
                readonly property var l: modelData
                readonly property bool off: root.gone(l)
                width: day.width; height: 19
                T { x: 86; width: 44; size: 12; color: Theme.c.textMute; text: parent.l.start }
                T {
                    x: 132; width: parent.width - 132 - tag.implicitWidth - 10
                    size: 13
                    color: parent.off ? Theme.c.textMute : Theme.c.text
                    font.strikeout: parent.l.status === "cancelled" || parent.l.status === "moved"
                    text: parent.l.subject; elide: Text.ElideRight
                }
                T {
                    id: tag
                    anchors.right: parent.right
                    size: 12
                    readonly property var l: parent.l
                    color: l.status === "normal" || l.status === "excused" ? Theme.c.textMute
                         : l.status === "movedin" ? Theme.c.accent2 : Theme.c.accent
                    text: l.status === "cancelled" ? "cancelled"
                        : l.status === "excused" ? "excused"
                        : l.status === "moved" ? "moved to " + Qt.formatDate(new Date(l.to.date + "T12:00"), "ddd d") + " " + l.to.start
                        : l.status === "movedin" ? "moved in" + (l.room ? "   " + l.room : "")
                        : l.status === "substitute" ? "substitute" + (l.room ? "   " + l.room : "")
                        : l.room
                }
            }
        }
        T {                                         // past the synced range
            visible: day.lessons.length === 0 && root.school && day.d > Object.keys(root.school.days ?? {}).sort().pop()
            text: "No timetable published for this day yet"
            size: 12; color: Theme.c.textMute
        }
    }

    component T: Text {
        property int size: 14
        property int weight: 500
        font { family: Style.font; pixelSize: size; weight: weight }
        color: Theme.c.text
        textFormat: Text.PlainText
    }

    IpcHandler {
        target: "calendar"
        function toggle(): void {
            const name = Hyprland.focusedMonitor?.name;
            Popup.toggle("calendar", Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0]);
        }
        function pick(d: string): void { root.picked = d; }
        function status(): string { return "open [" + Popup.open + "]   window " + win.visible + "   grab " + grab.active; }
        function snapshot(path: string): void { panel.grabToImage(r => r.saveToFile(path)); }
    }
}
