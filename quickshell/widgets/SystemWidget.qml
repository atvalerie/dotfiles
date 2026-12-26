// CPU, GPU, memory and temperatures as flat bars. Polls every 2 s while shown.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme
import qs.bar

Item {
    id: root
    property string size: "s"
    property bool active: true
    property string style: "card"
    property string align: "right"

    property real cpu: 0
    property real gpu: 0
    property real mem: 0
    property real cpuTemp: 0
    property real gpuTemp: 0
    property var lastCpu: null

    Process {
        id: poll
        command: ["sh", "-c",
            "head -1 /proc/stat; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo; " +
            "echo gpu $(cat /sys/class/drm/card*/device/gpu_busy_percent 2>/dev/null | head -1); " +
            "for h in /sys/class/hwmon/hwmon*; do case $(cat $h/name) in " +
            "k10temp|coretemp) echo cputemp $(cat $h/temp1_input);; amdgpu) echo gputemp $(cat $h/temp1_input);; esac; done"]
        stdout: StdioCollector { onStreamFinished: root.parse(text) }
    }
    Timer {
        interval: 2000; repeat: true; triggeredOnStart: true
        running: root.active
        onTriggered: poll.running = true
    }
    function parse(t) {
        let total = 0, avail = 0;
        for (const line of t.split("\n")) {
            const f = line.trim().split(/\s+/);
            if (f[0] === "cpu") {
                const v = f.slice(1).map(Number);
                const idle = v[3] + v[4], all = v.reduce((a, b) => a + b, 0);
                if (lastCpu) cpu = 1 - (idle - lastCpu.idle) / Math.max(1, all - lastCpu.all);
                lastCpu = { idle: idle, all: all };
            } else if (f[0] === "MemTotal:") total = Number(f[1]);
            else if (f[0] === "MemAvailable:") avail = Number(f[1]);
            else if (f[0] === "gpu" && f[1]) gpu = Number(f[1]) / 100;
            else if (f[0] === "cputemp") cpuTemp = Number(f[1]) / 1000;
            else if (f[0] === "gputemp") gpuTemp = Number(f[1]) / 1000;
        }
        if (total) mem = 1 - avail / total;
    }

    component Meter: Item {
        property string label
        property real value
        property string text
        width: parent.width; height: 30
        Label { text: parent.label; color: WStyle.mute; font.pointSize: Style.fontSize - 1 }
        Label { anchors.right: parent.right; text: parent.text }
        Rectangle { y: 22; width: parent.width; height: 3; color: Theme.c.overlay }
        Rectangle {
            y: 22; height: 3
            width: parent.width * Math.max(0, Math.min(1, parent.value))
            color: parent.value > 0.9 ? Theme.c.error : parent.value > 0.7 ? Theme.c.warn : Theme.c.accent
            Behavior on width { NumberAnimation { duration: 400 } }
        }
    }

    Grid {
        anchors.fill: parent
        columns: root.size === "m" ? 2 : 1
        columnSpacing: 20
        rowSpacing: root.size === "m" ? 14 : 4
        readonly property real colW: (width - (columns - 1) * columnSpacing) / columns
        Meter { width: parent.colW; label: "CPU"; value: root.cpu; text: Math.round(root.cpu * 100) + "%" }
        Meter { width: parent.colW; label: "GPU"; value: root.gpu; text: Math.round(root.gpu * 100) + "%" }
        Meter { width: parent.colW; label: "Memory"; value: root.mem; text: Math.round(root.mem * 100) + "%" }
        Meter {
            width: parent.colW; label: "Temp"
            value: Math.max(root.cpuTemp, root.gpuTemp) / 95
            text: Math.round(root.cpuTemp) + "°   " + Math.round(root.gpuTemp) + "°"
        }
    }
}
