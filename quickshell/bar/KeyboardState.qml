pragma Singleton
// The keyboard layout, EN or PL (hypr/modules/input.lua), for the bar and the
// control center. next() switches, like Super+Space.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root
    property string keymap: ""
    readonly property string short: /polish/i.test(keymap) ? "PL" : /english/i.test(keymap) ? "EN" : keymap.slice(0, 2).toUpperCase()
    readonly property string long: short === "PL" ? "Polish" : short === "EN" ? "English" : keymap
    // EN is the Canadian flag (on purpose), PL the Polish one
    readonly property string flag: short === "PL" ? "\u{1F1F5}\u{1F1F1}" : short === "EN" ? "\u{1F1E8}\u{1F1E6}" : ""
    function next() { switcher.running = true; }

    Connections {                                     // activelayout>>KEYBOARD,LAYOUT NAME
        target: Hyprland
        function onRawEvent(e) {
            if (e.name === "activelayout") root.keymap = e.data.split(",").slice(1).join(",");
        }
    }
    Process {                                         // the starting layout
        running: true
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const k = JSON.parse(text).keyboards;
                    root.keymap = (k.find(x => x.main) ?? k[0])?.active_keymap ?? "";
                } catch (e) {}
            }
        }
    }
    Process { id: switcher; command: ["hyprctl", "switchxkblayout", "all", "next"] }
}
