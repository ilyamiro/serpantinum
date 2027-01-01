pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../reusables"

Item {
    id: root
    required property var host

    readonly property bool layoutReady: width > 1 && height > 1
    readonly property real unitH: Math.max(host.s(300), height)
    readonly property real cardHeight: unitH * 0.36
    readonly property real cardWidth: cardHeight * 0.74
    readonly property real centerWidth: cardHeight * 16 / 9
    readonly property real firstOffset: centerWidth / 2 + cardWidth * sideScale / 2 + host.s(14)
    readonly property real sideScale: 1.0
    readonly property real pitch: cardWidth * sideScale * 0.96
    readonly property real sideStep: 0.48
    readonly property real slotWidth: pitch * sideStep
    readonly property real stageY: (unitH + host.s(48) + host.toolbarGap) / 2
    readonly property bool snapping: host.isFilterAnimating || host.isModelChanging

    readonly property int settled: host.pickerView.settledIndex

    onLayoutReadyChanged: {
        if (layoutReady && root.host.pickerView.currentIndex >= 0) {
            list.forceLayout();
            list.positionViewAtIndex(root.host.pickerView.currentIndex, ListView.Center);
        }
    }

    Binding {
        target: root.host
        property: "contentTop"
        value: root.stageY - root.cardHeight / 2
    }

    Connections {
        target: root.host
        function onSnapRequested(index) {
            if (!root.layoutReady) return;
            list.forceLayout();
            list.positionViewAtIndex(index, ListView.Center);
        }
    }

    Loader {
        readonly property real wireHookY: root.stageY - root.cardHeight * 0.5 - root.host.toolbarGap + root.host.s(4)
        readonly property real wirePad: root.host.s(8)
        anchors.left: parent.left
        anchors.right: parent.right
        y: wireHookY - wirePad
        height: root.host.s(22) + wirePad * 2
        active: Festive.decorations && root.layoutReady
        sourceComponent: Component {
            WallpaperLightString {
                host: root.host
                readonly property real hookY: root.host.s(8)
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

    readonly property real cardCornerRadius: Math.max(ThemeBackend.borderRadius, root.host.s(14))

    Item {
        id: sharedSideMask
        width: Math.max(0, root.cardWidth)
        height: Math.max(0, root.cardHeight)
        Rectangle { anchors.fill: parent; anchors.margins: 1; radius: root.cardCornerRadius }
        visible: false
        layer.enabled: root.visible && root.layoutReady && width > 0 && height > 0
        layer.smooth: true
    }

    ListView {
        id: list
        anchors.fill: parent
        orientation: ListView.Horizontal
        model: root.layoutReady ? root.host.wallpaperModel : null
        currentIndex: root.host.pickerView.currentIndex
        interactive: !root.host.isScrollingBlocked && !root.host.isApplying
        keyNavigationEnabled: false
        clip: false
        reuseItems: true
        cacheBuffer: 0

        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: width / 2 - root.slotWidth / 2
        preferredHighlightEnd: width / 2 + root.slotWidth / 2
        highlightMoveDuration: root.snapping ? 0 : 650

        onCurrentIndexChanged: {
            if ((list.dragging || list.flicking) && list.currentIndex !== root.host.pickerView.currentIndex)
                root.host.stepToNextValidIndex(list.currentIndex - root.host.pickerView.currentIndex);
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            onWheel: (wheel) => root.host.handleWheel(wheel, 1)
        }

        TapHandler {
            onTapped: root.host.dismissRequested()
        }

        delegate: Item {
            id: slot
            required property int index
            required property var model
            width: root.slotWidth
            height: list.height

            readonly property real t: (slot.x + root.slotWidth / 2 - list.contentX - list.width / 2) / root.slotWidth
            readonly property real absT: Math.abs(t)
            readonly property real offset: Math.sign(t) * (Math.min(absT, 1) * root.firstOffset + Math.max(absT - 1, 0) * root.sideStep * root.pitch)
            readonly property bool isSettled: !root.host.isScrollingBlocked && root.settled === index

            z: 100 + Math.round(absT * 10)

            ListView.onPooled: wallCard.poolReset()
            ListView.onReused: wallCard.reuseReset()

            Item {
                id: cardHost
                width: root.cardWidth + (root.centerWidth - root.cardWidth) * Math.max(0, 1 - slot.absT)
                height: root.cardHeight
                x: list.width / 2 + slot.offset - (slot.x - list.contentX) - width / 2
                y: root.stageY - height / 2
                scale: (1 - (1 - root.sideScale) * Math.min(slot.absT, 1)) * (1 + 0.04 * Math.min(Math.max(slot.absT - 1, 0), 5)) * (wallCard.hovered && !wallCard.selected ? 1.03 : 1.0)
                transform: Rotation {
                    origin.x: cardHost.width / 2
                    origin.y: cardHost.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: -Math.sign(slot.t) * Math.min(slot.absT, 1) * 15
                }

                WallpaperStyleCard {
                    id: wallCard
                    host: root.host
                    anchors.fill: parent
                    decodeWidth: root.centerWidth
                    decodeHeight: root.cardHeight
                    sharedMask: slot.absT >= 0.999 ? sharedSideMask : null
                    itemIndex: slot.index
                    fileName: slot.model.fileName !== undefined ? String(slot.model.fileName) : ""
                    fileUrl: slot.model.fileUrl !== undefined ? String(slot.model.fileUrl) : ""
                    posterUrl: slot.model.posterUrl !== undefined ? String(slot.model.posterUrl) : ""
                    isVideo: !!slot.model.isVideo
                    bucket: slot.model.bucket !== undefined ? String(slot.model.bucket) : ""
                    selected: slot.isSettled
                    decorSelected: slot.isSettled && root.host.pickerView.decorSettledIndex === slot.index
                    showSelectionRing: false
                    cornerRadius: root.cardCornerRadius
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: wallCard.cornerRadius
                    opacity: Math.min(slot.absT, 1) * 0.45
                    visible: opacity > 0.001 && !wallCard.isFailed
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: slot.t > 0 ? "#000000" : "transparent" }
                        GradientStop { position: 1.0; color: slot.t > 0 ? "transparent" : "#000000" }
                    }
                }
            }
        }
    }
}
