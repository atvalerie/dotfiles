pragma Singleton
// Physical layout of the monitors in millimetres (shared shader canvas).
// Monitors are placed left to right in Hyprland's order, `gapMm` apart;
// per-monitor offsets nudge them (bin/calibrate-bg edits calibration.json).
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property bool active: false             // show the calibration pattern
    // Pixel layout: lay monitors out by their pixels instead of their physical
    // size, so a screenshot spanning monitors shows a seamless background.
    // Used only for the moment of a screenshot (bin/screenshot).
    property bool pixelLayout: false
    readonly property real refPpmm: {        // densest screen sets the scale
        let m = 1;
        for (const s of Quickshell.screens) m = Math.max(m, ppmm(s));
        return m;
    }

    FileView {
        id: file
        path: (Quickshell.env("CINDER_ROOT") || Quickshell.env("HOME") + "/dotfiles") + "/quickshell/background/calibration.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }
    readonly property var data: JSON.parse(file.text())

    function ppmm(s) {                      // pixels per millimetre
        // Quickshell reports physical density in px/mm; guard against px/inch
        const v = s.physicalPixelDensity;
        return v > 20 ? v / 25.4 : v;
    }
    function sizeMm(s) {
        const k = pixelLayout ? refPpmm : ppmm(s);
        return Qt.vector2d(s.width / k, s.height / k);
    }

    // origin of each screen (by name) in canvas millimetres
    readonly property var layout: {
        const screens = Quickshell.screens.slice().sort((a, b) => a.x - b.x);
        const out = {};
        let x = 0, maxX = 0, maxY = 0;
        for (const s of screens) {
            const off = (data.offsetsMm ?? {})[s.name] ?? { x: 0, y: 0 };
            const size = sizeMm(s);
            const o = Qt.vector2d(x + off.x, off.y);
            out[s.name] = o;
            x = o.x + size.x + (data.gapMm ?? 0);
            maxX = Math.max(maxX, o.x + size.x);
            maxY = Math.max(maxY, o.y + size.y);
        }
        out.__canvas = Qt.vector2d(maxX, maxY);
        return out;
    }
    function origin(s) {
        if (pixelLayout) return Qt.vector2d(s.x / refPpmm, s.y / refPpmm);
        return layout[s.name] ?? Qt.vector2d(0, 0);
    }
    readonly property vector2d canvas: {
        if (!pixelLayout) return layout.__canvas;
        let w = 0, h = 0;
        for (const s of Quickshell.screens) {
            w = Math.max(w, s.x + s.width);
            h = Math.max(h, s.y + s.height);
        }
        return Qt.vector2d(w / refPpmm, h / refPpmm);
    }
}
