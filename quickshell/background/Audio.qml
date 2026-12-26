pragma Singleton
// Gentle audio level from cava (bass-weighted, smoothed): 0 silent .. ~1 loud.
// cava only runs while `wanted` is true (some monitor shows the background).
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property bool wanted: false
    property real level: 0          // smoothed, what the shader uses
    property real raw: 0

    Process {
        id: cava
        running: root.wanted
        command: ["cava", "-p", Quickshell.env("HOME") + "/dotfiles/quickshell/background/cava.conf"]
        stdout: SplitParser {
            onRead: line => {
                const v = line.split(";").filter(x => x !== "").map(Number);
                if (v.length < 4) return;
                // bass-weighted: low bars count most
                const e = (v[0] * 0.35 + v[1] * 0.3 + v[2] * 0.2 + v[3] * 0.15) / 100;
                root.raw = Math.max(0, Math.min(1, e));
                // fast attack, slow release
                const k = root.raw > root.level ? 0.35 : 0.06;
                root.level += (root.raw - root.level) * k;
            }
        }
    }
    onWantedChanged: if (!wanted) level = 0
}
