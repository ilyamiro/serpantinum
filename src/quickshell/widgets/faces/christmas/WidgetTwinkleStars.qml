pragma ComponentBehavior: Bound
import QtQuick
import "../../../"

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
            property real tw: 0.25

            SequentialAnimation on tw {
                running: starsRoot.running && starsRoot.visible
                loops: Animation.Infinite
                PauseAnimation { duration: (starItem.index * 470 + starsRoot.seed * 13) % 1300 }
                NumberAnimation { to: 1.0; duration: starItem.modelData.period; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.25; duration: starItem.modelData.period; easing.type: Easing.InOutSine }
                PauseAnimation { duration: Math.round(starItem.modelData.period * 0.6) }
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
