// One day of the calendar popup's week column, in a few lines: its name, then one
// line per thing (exams, events, homework, school hours).
import QtQuick
import qs.theme

Column {
    id: brief
    property string d
    property var cal                    // the CalendarPopup, for its data
    readonly property var date: new Date(d + "T12:00")
    readonly property var evs: cal.eventsOn(d)
    readonly property var real: cal.lessonsOn(d).filter(l => !cal.gone(l))
    readonly property var lines: [].concat(
        cal.examsOn(d).map(e => ({ k: e.type || "Exam", t: e.subject, c: Theme.c.accent2 })),
        evs.map(e => ({ k: e.allDay ? "all day" : e.start.slice(0, 10) === d ? e.start.slice(11, 16) : "until " + e.end.slice(11, 16),
                        t: e.title, c: cal.calColor(e.color) })),
        cal.homeworkOn(d).map(h => ({ k: "Homework", t: h.subject, c: Theme.c.accent2 })),
        real.length ? [{ k: "school", t: real[0].start + " to " + real[real.length - 1].end, c: Theme.c.textDim }] : [])
    width: parent?.width ?? 300
    spacing: 3
    Item {
        width: parent.width; height: 18
        T { text: Qt.formatDate(brief.date, "dddd"); size: 13; weight: 600
            color: brief.date.getDay() % 6 === 0 ? Theme.c.textDim : Theme.c.text }
        T { anchors.right: parent.right; text: Qt.formatDate(brief.date, "d MMM"); size: 12; color: Theme.c.textDim }
    }
    T { visible: brief.lines.length === 0; text: "Nothing planned"; size: 12; color: Theme.c.textDim }
    Repeater {
        model: brief.lines
        Item {
            required property var modelData
            width: brief.width; height: 17
            Rectangle { y: 3; width: 2; height: 11; color: modelData.c }
            T { x: 8; width: 62; size: 12; color: Theme.c.textDim; text: modelData.k; elide: Text.ElideRight }
            T { x: 72; width: parent.width - 72; size: 12; text: modelData.t; elide: Text.ElideRight }
        }
    }

    component T: Text {
        property int size: 14
        property int weight: 500
        font { family: Style.font; pixelSize: size; weight: weight }
        color: Theme.c.text
        textFormat: Text.PlainText
    }
}
