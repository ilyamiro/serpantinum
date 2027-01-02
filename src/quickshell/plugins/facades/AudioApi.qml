import QtQuick
import "../../"

QtObject {
    readonly property var sink: Audio.defaultSink
    readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
    readonly property var sinks: Audio.outputs
    readonly property var sources: Audio.inputs
    readonly property var apps: Audio.apps

    function setVolume(v) {
        if (sink && sink.audio) sink.audio.volume = Math.max(0, Math.min(1.5, Number(v)));
    }

    function toggleMute() {
        Audio.toggleMute(sink);
    }
}
