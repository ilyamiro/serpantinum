pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../bar/faces/christmas"

Item {
    id: driftRoot
    anchors.fill: parent
    clip: true
    enabled: false

    property real u: 1
    property bool running: false
    property int count: 3
    property int seed: 521
    property real maxOpacity: 0.28
    property real minFaceSize: 90

    readonly property bool roomForFlakes: Math.min(width, height) >= minFaceSize
    readonly property int activeCount: roomForFlakes ? Math.max(0, Math.min(5, count)) : 0

    readonly property var flakes: {
        let out = [];
        let n = activeCount;
        if (n <= 0) return out;
        let r = Festive.rng(seed);
        for (let i = 0; i < n; i++) {
            out.push({
                lane: 0.1 + ((i + 0.2 + r() * 0.6) / n) * 0.8,
                size: 7.5 + r() * 3.5,
                dur: 12000 + Math.floor(r() * 6500),
                rot: i % 2 === 0 ? 1 : -1,
                phase: (i / n + r() * 0.3) % 1
            });
        }
        return out;
    }

    Repeater {
        model: driftRoot.flakes
        delegate: Item {
            id: flakeHost
            required property var modelData
            required property int index
            property real fallRaw: modelData.phase
            readonly property real fall: fallRaw % 1
            readonly property real safeU: Math.max(0.45, driftRoot.u)
            width: Math.max(5, modelData.size * safeU)
            height: width
            x: driftRoot.width * modelData.lane + Math.sin(fall * Math.PI * 3 + index * 1.4) * 9 * safeU - width / 2
            y: -height + (driftRoot.height + height * 2) * fall
            opacity: driftRoot.maxOpacity

            NumberAnimation on fallRaw {
                running: driftRoot.running && driftRoot.visible && driftRoot.roomForFlakes
                from: flakeHost.modelData.phase
                to: flakeHost.modelData.phase + 1
                duration: flakeHost.modelData.dur
                loops: Animation.Infinite
            }

            FestiveSnowflake {
                anchors.fill: parent
                size: parent.width
                rotation: flakeHost.fall * 260 * flakeHost.modelData.rot
            }
        }
    }
}
