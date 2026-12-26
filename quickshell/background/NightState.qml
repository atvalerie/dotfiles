pragma Singleton
// Whether night light runs (background/NightLight), shared with the control center.
// Starts from config.json "nightLight.enabled"; a switch lasts until the shell reloads.
import QtQuick
import Quickshell

Singleton {
    property bool enabled: Sky.config.nightLight?.enabled ?? true
    property int pinned: 0                       // > 0: hold this temperature
}
