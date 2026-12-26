pragma Singleton
// Which media player the bar shows and controls: the one picked in the media popup
// while it exists, otherwise whichever is playing, otherwise the first.
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root
    readonly property var players: Mpris.players.values
    property string chosen: ""              // dbusName picked in the popup
    readonly property var player: players.find(p => p.dbusName === chosen)
                                  ?? players.find(p => p.isPlaying) ?? players[0] ?? null
    readonly property bool hasTrack: player !== null && (player.trackTitle ?? "") !== ""

    function time(s) {
        if (!(s >= 0) || !isFinite(s)) return "0:00";
        s = Math.floor(s);
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), x = String(s % 60).padStart(2, "0");
        return h > 0 ? h + ":" + String(m).padStart(2, "0") + ":" + x : m + ":" + x;
    }
}
