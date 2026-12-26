import QtQuick
import Quickshell.Services.Mpris
import "../../"

QtObject {
    readonly property var players: Mpris.players ? Mpris.players.values : []
    readonly property var active: MprisController.activePlayer
    readonly property string title: MprisController.trackTitle
    readonly property string artist: MprisController.trackArtist
    readonly property string album: active && active.trackAlbum ? String(active.trackAlbum) : ""
    readonly property string artUrl: MprisController.currentArtUrl
    readonly property bool playing: MprisController.isPlaying
    readonly property real position: active ? MprisController.livePosition : 0
    readonly property real length: active && active.length ? active.length : 0

    function playPause() {
        if (active && active.canTogglePlaying) active.togglePlaying();
    }

    function next() {
        if (active && active.canGoNext) active.next();
    }

    function previous() {
        if (active && active.canGoPrevious) active.previous();
    }

    function seek(sec) {
        if (active && active.canSeek) active.position = Number(sec);
    }
}
