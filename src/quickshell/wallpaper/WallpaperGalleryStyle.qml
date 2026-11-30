pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../reusables"

Item {
    id: root
    required property var host

    readonly property real unitH: Math.max(1, height)
    readonly property real cardHeight: unitH * 0.42
    readonly property real cardWidth: cardHeight * 0.74
    readonly property real pitch: cardWidth * 1.12
    readonly property real stageY: Math.max(host.toolbarBottom + host.s(40) + cardHeight * 0.62, unitH * 0.5)
    readonly property bool snapping: host.isFilterAnimating || host.isModelChanging

    readonly property int settled: host.pickerView.settledIndex

    MouseArea {
        anchors.fill: parent
        onClicked: root.host.dismissRequested()
        onWheel: (wheel) => root.host.handleWheel(wheel, 1)
    }

    Connections {
        target: root.host
        function onSnapRequested(index) {
            list.forceLayout();
            list.positionViewAtIndex(index, ListView.Center);
        }
    }

    Loader {
        anchors.fill: parent
        active: Festive.decorations
        sourceComponent: Component {
            WallpaperLightString {
                host: root.host
                readonly property real hookY: root.stageY - root.cardHeight * 0.5 - root.host.s(52)
                readonly property int swags: Math.max(3, Math.round(root.width / root.host.s(380)))
                readonly property real sag: root.host.s(22)
                function swagPoint(i, t) {
                    let span = root.width / swags;
                    return {
                        x: span * (i + t),
                        y: hookY + sag * 4 * t * (1 - t),
                        a: Math.atan2(sag * 4 * (1 - 2 * t), span) * 180 / Math.PI
                    };
                }
                wirePoints: {
                    let out = [];
                    for (let i = 0; i < swags; i++) {
                        for (let k = 0; k <= 24; k++) out.push(swagPoint(i, k / 24));
                    }
                    return out;
                }
                bulbPoints: {
                    let out = [];
                    for (let i = 0; i < swags; i++) {
                        let ts = [1 / 6, 2 / 6, 3 / 6, 4 / 6, 5 / 6];
                        for (let k = 0; k < ts.length; k++) out.push(swagPoint(i, ts[k]));
                    }
                    return out;
                }
            }
        }
    }

    ListView {
        id: list
        anchors.fill: parent
        orientation: ListView.Horizontal
        model: root.host.wallpaperModel
        currentIndex: root.host.pickerView.currentIndex
        interactive: false
        keyNavigationEnabled: false
        clip: false
        reuseItems: true
        cacheBuffer: Math.round(root.pitch * 2)

        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: width / 2 - root.pitch / 2
        preferredHighlightEnd: width / 2 + root.pitch / 2
        highlightMoveDuration: root.snapping ? 0 : 460

        delegate: Item {
            id: slot
            required property int index
            required property var model
            width: root.pitch
            height: list.height

            readonly property real t: (slot.x + root.pitch / 2 - list.contentX - list.width / 2) / root.pitch
            readonly property real absT: Math.abs(t)
            readonly property real spread: t * (1 + 0.08 * Math.min(absT, 4))
            readonly property bool isSettled: !root.host.isScrollingBlocked && root.settled === index

            z: 100 - Math.round(absT * 10)

            ListView.onPooled: wallCard.poolReset()
            ListView.onReused: wallCard.reuseReset()

            Item {
                id: cardHost
                width: root.cardWidth
                height: root.cardHeight
                x: list.width / 2 + slot.spread * root.pitch - (slot.x - list.contentX) - width / 2
                y: root.stageY - height / 2
                scale: (1 + 0.07 * Math.min(slot.absT, 3)) * (wallCard.hovered && !wallCard.selected ? 1.03 : 1.0)
                transform: Rotation {
                    origin.x: cardHost.width / 2
                    origin.y: cardHost.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: Math.max(-58, Math.min(58, slot.t * 24))
                }

                WallpaperStyleCard {
                    id: wallCard
                    host: root.host
                    anchors.fill: parent
                    itemIndex: slot.index
                    fileName: slot.model.fileName !== undefined ? String(slot.model.fileName) : ""
                    fileUrl: slot.model.fileUrl !== undefined ? String(slot.model.fileUrl) : ""
                    posterUrl: slot.model.posterUrl !== undefined ? String(slot.model.posterUrl) : ""
                    isVideo: !!slot.model.isVideo
                    bucket: slot.model.bucket !== undefined ? String(slot.model.bucket) : ""
                    selected: slot.isSettled
                    decorSelected: slot.isSettled && root.host.pickerView.decorSettledIndex === slot.index
                    showSelectionRing: false
                    cornerRadius: Math.max(ThemeBackend.borderRadius, root.host.s(14))
                }
            }
        }
    }
}
