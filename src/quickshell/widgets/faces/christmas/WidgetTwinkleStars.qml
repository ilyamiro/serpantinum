pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../reusables"

Item {
    id: starsRoot
    anchors.fill: parent
    enabled: false

    property real u: 1
    property bool running: false
    property int count: 4
    property int seed: 409
    property real maxOpacity: 0.65
    property var customPoints: []

    readonly property var spots: {
        if (customPoints && customPoints.length > 0) {
            let out = [];
            let r = Festive.rng(seed + 11);
            for (let i = 0; i < customPoints.length; i++) {
                let pt = customPoints[i];
                out.push({
                    fx: pt.fx !== undefined ? pt.fx : 0.5,
                    fy: pt.fy !== undefined ? pt.fy : 0.5,
                    size: pt.size !== undefined ? pt.size : (4.5 + r() * 3.5),
                    period: pt.period !== undefined ? pt.period : (1100 + Math.floor(r() * 1400)),
                    gold: pt.gold !== undefined ? pt.gold : (i % 2 === 0)
                });
            }
            return out;
        }
        let n = Math.max(0, Math.min(8, count));
        let r = Festive.rng(seed);
        let out = [];
        for (let i = 0; i < n; i++) {
            let fx = 0.08 + ((i + 0.25 + r() * 0.5) / Math.max(1, n)) * 0.84;
            let fy = (i % 2 === 0) ? (0.1 + r() * 0.22) : (0.68 + r() * 0.22);
            out.push({
                fx: fx,
                fy: fy,
                size: 4.2 + r() * 3.8,
                period: 1100 + Math.floor(r() * 1500),
                gold: r() > 0.35
            });
        }
        return out;
    }

    FestiveTimeline {
        id: twinkleTimeline
        running: starsRoot.running && starsRoot.visible && starsRoot.spots.length > 0
    }

    Repeater {
        model: starsRoot.spots
        delegate: Item {
            id: starItem
            required property var modelData
            required property int index
            width: Math.max(4, modelData.size * Math.max(0.45, starsRoot.u))
            height: width
            x: Math.max(0, Math.min(starsRoot.width - width, starsRoot.width * modelData.fx - width / 2))
            y: Math.max(0, Math.min(starsRoot.height - height, starsRoot.height * modelData.fy - height / 2))
            readonly property real delayMs: (starItem.index * 470 + starsRoot.seed * 13) % 1300
            readonly property real periodMs: Math.max(1, starItem.modelData.period)
            readonly property real restMs: Math.round(periodMs * 0.6)
            readonly property real totalMs: delayMs + periodMs * 2 + restMs
            readonly property real tw: {
                if (!twinkleTimeline.running) return 0.25;
                let t = (twinkleTimeline.elapsed * 1000) % starItem.totalMs;
                if (t < starItem.delayMs) return 0.25;
                t -= starItem.delayMs;
                if (t < starItem.periodMs) return 0.25 + 0.75 * (0.5 - 0.5 * Math.cos(Math.PI * (t / starItem.periodMs)));
                t -= starItem.periodMs;
                if (t < starItem.periodMs) return 1.0 - 0.75 * (0.5 - 0.5 * Math.cos(Math.PI * (t / starItem.periodMs)));
                return 0.25;
            }

            opacity: starsRoot.maxOpacity * (starsRoot.running ? tw : 0.65)
            scale: 0.58 + 0.42 * tw
            rotation: 45 * tw

            readonly property color sparkColor: modelData.gold ? Festive.gold : Festive.snow

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: Math.max(1, parent.width * 0.16)
                radius: height / 2
                color: starItem.sparkColor
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(1, parent.width * 0.16)
                height: parent.height
                radius: width / 2
                color: starItem.sparkColor
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.34
                height: width
                radius: width / 2
                color: Festive.snow
            }
        }
    }
}
