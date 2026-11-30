pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../reusables"

Item {
    id: root
    required property var host

    readonly property real unitH: Math.max(1, height)
    readonly property real radius: unitH * 1.2
    readonly property real baseAngle: -Math.PI / 4
    readonly property real centerX: unitH * 0.42 - radius * Math.cos(baseAngle)
    readonly property real centerY: unitH * 0.55 - radius * Math.sin(baseAngle)
    readonly property real cardHeight: unitH * 0.25
    readonly property real cardWidth: cardHeight * 16 / 9
    readonly property real popOut: unitH * 0.035
    readonly property real innerRadius: radius - unitH * 0.3
    readonly property real toolbarRadius: radius + unitH * 0.36
    readonly property real pitch: unitH * 0.2
    readonly property bool snapping: host.isFilterAnimating || host.isModelChanging

    readonly property int settled: host.pickerView.settledIndex

    function angleAt(t) {
        let g = 70 * (1 - Math.exp(-Math.abs(t) / 4.15)) * Math.PI / 180;
        return root.baseAngle + (t < 0 ? -g * 1.3 : g);
    }

    function pointAt(angle, r) {
        return { x: root.centerX + r * Math.cos(angle), y: root.centerY + r * Math.sin(angle) };
    }

    Binding {
        target: root.host
        property: "toolbarArc"
        value: ({ cx: root.centerX, cy: root.centerY, r: root.toolbarRadius, mid: -Math.PI * 0.23 })
    }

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

    Canvas {
        id: guideArc
        anchors.fill: parent
        property real cx: root.centerX
        property real cy: root.centerY
        property real r: root.innerRadius
        visible: !Festive.decorations
        property color tone: Festive.decorations ? Festive.gold : ThemeBackend.text
        onCxChanged: requestPaint()
        onCyChanged: requestPaint()
        onRChanged: requestPaint()
        onToneChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            ctx.lineCap = "round";
            ctx.lineWidth = root.host.s(1.5);
            ctx.strokeStyle = Qt.rgba(tone.r, tone.g, tone.b, 0.16);
            ctx.beginPath();
            ctx.arc(cx, cy, r, -Math.PI * 0.55, 0, false);
            ctx.stroke();
        }
    }

    Loader {
        anchors.fill: parent
        active: Festive.decorations
        sourceComponent: Component {
            WallpaperLightString {
                host: root.host
                readonly property real lightRadius: root.innerRadius
                wirePoints: {
                    let out = [];
                    for (let k = 0; k <= 64; k++) {
                        let a = -Math.PI * 0.55 + (Math.PI * 0.55) * k / 64;
                        out.push(root.pointAt(a, lightRadius));
                    }
                    return out;
                }
                bulbPoints: {
                    let out = [];
                    let step = (root.unitH * 0.085) / lightRadius;
                    for (let a = -Math.PI * 0.55 + step * 0.5; a < 0; a += step) {
                        let p = root.pointAt(a, lightRadius);
                        p.a = a * 180 / Math.PI + 90;
                        out.push(p);
                    }
                    return out;
                }
            }
        }
    }

    ListView {
        id: list
        anchors.fill: parent
        orientation: ListView.Vertical
        model: root.host.wallpaperModel
        currentIndex: root.host.pickerView.currentIndex
        interactive: false
        keyNavigationEnabled: false
        clip: false
        reuseItems: true
        cacheBuffer: Math.round(root.pitch * 2)

        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: height / 2 - root.pitch / 2
        preferredHighlightEnd: height / 2 + root.pitch / 2
        highlightMoveDuration: root.snapping ? 0 : 420

        delegate: Item {
            id: slot
            required property int index
            required property var model
            width: list.width
            height: root.pitch

            readonly property real t: (slot.y + root.pitch / 2 - list.contentY - list.height / 2) / root.pitch
            readonly property real absT: Math.abs(t)
            readonly property real angle: root.angleAt(t)
            readonly property real cardScale: 1 / (1 + 0.32 * absT)
            readonly property real lift: Math.max(0, 1 - absT)
            readonly property var anchorPoint: root.pointAt(angle, root.radius)
            readonly property bool isSettled: !root.host.isScrollingBlocked && root.settled === index

            z: 100 - Math.round(absT * 10)
            visible: absT < 3.6

            ListView.onPooled: wallCard.poolReset()
            ListView.onReused: wallCard.reuseReset()

            Item {
                id: cardHost
                width: root.cardWidth
                height: root.cardHeight
                x: slot.anchorPoint.x + root.popOut * slot.lift - width / 2
                y: slot.anchorPoint.y - (slot.y - list.contentY) - height / 2
                scale: slot.cardScale * (wallCard.hovered && !wallCard.selected ? 1.04 : 1.0)
                rotation: (slot.angle - root.baseAngle) * 180 / Math.PI * 0.3
                opacity: Math.max(0, Math.min(1, 3.4 - slot.absT))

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
                }
            }
        }
    }
}
