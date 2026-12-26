pragma Singleton
// Every widget type, for the desktop (Widgets) and the side panel.
import QtQuick
import Quickshell

Singleton {
    // per type: sizes, styles, and how each style is framed:
    //   "glass" frame + padding   "edge" frame, content to the edge   "none" no frame
    readonly property var types: ({
        clock:      { name: "Clock",       sizes: ["m", "l"],      styles: ["big", "light", "stacked", "words"],
                      frames: { big: "none", light: "none", stacked: "none", words: "none" } },
        nowplaying: { name: "Now playing", sizes: ["s", "m", "l"], styles: ["card", "bare", "art"],
                      frames: { card: "glass", bare: "none", art: "edge" } },
        sun:        { name: "Sun",         sizes: ["s", "m"],      styles: ["card", "bare"], frames: { card: "glass", bare: "none" } },
        system:     { name: "System",      sizes: ["s", "m"],      styles: ["card", "bare"], frames: { card: "glass", bare: "none" } },
        weather:    { name: "Weather",     sizes: ["s", "m", "l"], styles: ["card", "bare"], frames: { card: "glass", bare: "none" } },
        tomorrow:   { name: "Tomorrow",    sizes: ["s", "m"],      styles: ["card", "bare"], frames: { card: "glass", bare: "none" } },
        light:      { name: "Light",       sizes: ["m", "s"], styles: ["card", "bare"], frames: { card: "glass", bare: "none" } },
        school:     { name: "School",      sizes: ["w", "m", "l"], styles: ["card", "bare"], frames: { card: "glass", bare: "none" } },
    })
}
