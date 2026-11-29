import QtQuick
import "../../../reusables"
import "../../../"
import "."

Item {
    id: face
    property var widget: null

    readonly property bool isVertical: widget ? widget.orientation === "vertical" : false
    readonly property bool compact: widget ? Boolean(widget.isCompact) : false
    readonly property bool onRight: (widget && widget.isRightBar !== undefined) ? Boolean(widget.isRightBar) : false

    function s(v) { return widget ? widget.s(v) : v; }

    readonly property int activeIdx: widget ? Number(widget.activeIndex) : -1
    readonly property var shownIndices: widget ? widget.shownIndices : []
    readonly property int shownCount: shownIndices ? shownIndices.length : 0
    readonly property int activeShownSlot: shownIndices ? shownIndices.indexOf(activeIdx) : -1

    readonly property real u: s(compact ? 1.7 : 2)
    readonly property real bulbW: 5 * u
    readonly property real bulbH: 8 * u
    readonly property real pitch: s(compact ? 17 : 21)
    readonly property real cross: s(compact ? 24 : 28)
    readonly property real hook: s(3.2)
    readonly property real sag: s(3.4)
    readonly property real wireW: s(compact ? 1.8 : 2.2)
    readonly property real length: shownCount * pitch
    readonly property real strandAmp: s(compact ? 2.4 : 2.8)
    readonly property real strandTilt: 28

    readonly property var palette: [Festive.red, Festive.gold, Festive.green, Festive.blue]

    implicitWidth: isVertical ? cross : length
    implicitHeight: isVertical ? length : cross

    property real twinkle: 0
    property real flash: 0
    property real sparkA: 0
    property real sparkDir: 1
    property bool ready: false
    property int prevShown: -1
    readonly property bool sparkRunning: sparkAnim.running

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }

    function attachA(slot) { return (slot + 0.5) * pitch; }

    function wireCAt(a) {
        if (isVertical) return cross / 2 + strandAmp * Math.sin(Math.PI * a / pitch);
        if (shownCount <= 0) return hook;
        const clamped = Math.max(0, Math.min(length, a));
        const k = Math.floor(clamped / pitch - 0.5);
        const p0 = k < 0 ? 0 : (k + 0.5) * pitch;
        const p1 = (k + 1) >= shownCount ? length : (k + 1.5) * pitch;
        const span = p1 - p0;
        if (span <= 0) return hook;
        const t = (clamped - p0) / span;
        return hook + sag * Math.min(1, span / pitch) * 4 * t * (1 - t);
    }

    function mapX(a, c) { return isVertical ? c : a; }
    function mapY(a, c) { return isVertical ? a : c; }

    function snapSpark() {
        if (sparkAnim.running) return;
        sparkA = activeShownSlot >= 0 ? attachA(activeShownSlot) : 0;
    }

    onPitchChanged: snapSpark()
    onShownCountChanged: snapSpark()

    onActiveShownSlotChanged: {
        sparkAnim.stop();
        if (activeShownSlot < 0) {
            prevShown = -1;
            snapSpark();
            return;
        }
        const target = attachA(activeShownSlot);
        const animate = ready && prevShown >= 0 && prevShown !== activeShownSlot
            && widget && widget.moduleActive && face.visible;
        prevShown = activeShownSlot;
        if (!animate) {
            sparkA = target;
            return;
        }
        sparkDir = target >= sparkA ? 1 : -1;
        sparkAnim.from = sparkA;
        sparkAnim.to = target;
        sparkAnim.duration = Math.min(620, 200 + Math.abs(target - sparkA) / pitch * 60);
        sparkAnim.start();
    }

    Component.onCompleted: {
        prevShown = activeShownSlot;
        snapSpark();
        ready = true;
    }

    NumberAnimation {
        id: sparkAnim
        target: face
        property: "sparkA"
        easing.type: Easing.InOutCubic
        onFinished: flashAnim.restart()
    }

    NumberAnimation {
        id: flashAnim
        target: face
        property: "flash"
        from: 1
        to: 0
        duration: 950
        easing.type: Easing.OutCubic
    }

    SequentialAnimation {
        running: Boolean(face.visible && face.widget && face.widget.moduleActive
            && face.activeIdx >= 0
            && (!face.widget.barWindow || face.widget.barWindow.isStartupReady !== false))
        loops: Animation.Infinite
        NumberAnimation { target: face; property: "twinkle"; to: 1; duration: 1300; easing.type: Easing.InOutSine }
        NumberAnimation { target: face; property: "twinkle"; to: 0; duration: 1300; easing.type: Easing.InOutSine }
    }

    Canvas {
        id: garland
        z: 0
        anchors.fill: parent
        visible: face.shownCount > 0

        readonly property var signature: [face.shownCount, face.pitch, face.cross, face.hook, face.sag,
            face.wireW, face.strandAmp, face.isVertical, face.onRight, Festive.green, Festive.red, Festive.gold, width, height]
        onSignatureChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            if (face.shownCount <= 0 || width <= 0 || height <= 0) return;
            const L = face.length;
            const step = Math.max(1, face.s(1.4));
            const trunk = Qt.darker(Festive.green, 1.75);
            const needleA = Qt.darker(Festive.green, 1.15);
            const needleB = Qt.lighter(Festive.green, 1.3);

            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            ctx.strokeStyle = trunk;
            ctx.lineWidth = face.wireW;
            ctx.beginPath();
            for (let a = 0; a <= L + 0.01; a += step) {
                const aa = Math.min(a, L);
                const x = face.mapX(aa, face.wireCAt(aa));
                const y = face.mapY(aa, face.wireCAt(aa));
                if (a === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
            }
            ctx.stroke();

            const rnd = Festive.rng(11);
            const nstep = Math.max(1.2, face.s(compactStep()));
            ctx.lineWidth = Math.max(0.8, face.s(0.9));
            let flip = 1;
            for (let a = nstep * 0.5; a < L; a += nstep) {
                const c0 = face.wireCAt(a - 0.5);
                const c1 = face.wireCAt(a + 0.5);
                const th = Math.atan2(c1 - c0, 1);
                const c = face.wireCAt(a);
                const len = face.wireW * (1.0 + rnd() * 0.9);
                for (let side = -1; side <= 1; side += 2) {
                    const ang = th + side * (0.75 + rnd() * 0.5) * flip;
                    ctx.strokeStyle = rnd() > 0.45 ? needleA : needleB;
                    ctx.beginPath();
                    ctx.moveTo(face.mapX(a, c), face.mapY(a, c));
                    ctx.lineTo(face.mapX(a + Math.cos(ang) * len, c + Math.sin(ang) * len),
                               face.mapY(a + Math.cos(ang) * len, c + Math.sin(ang) * len));
                    ctx.stroke();
                }
                flip = -flip;
            }

            const berry = Math.max(1, face.s(1.2));
            for (let k = 0; k <= face.shownCount; k++) {
                const p0 = k === 0 ? 0 : (k - 0.5) * face.pitch;
                const p1 = k === face.shownCount ? L : (k + 0.5) * face.pitch;
                if (p1 - p0 < face.pitch * 0.9) continue;
                const mid = (p0 + p1) / 2;
                const mc = face.wireCAt(mid);
                const spots = [[-0.9, 0.5], [0.9, 0.5], [0, -0.6]];
                for (let j = 0; j < spots.length; j++) {
                    const ba = mid + spots[j][0] * berry;
                    const bc = mc + spots[j][1] * berry + berry * 0.4;
                    ctx.fillStyle = Festive.red;
                    ctx.beginPath();
                    ctx.arc(face.mapX(ba, bc), face.mapY(ba, bc), berry * 0.8, 0, Math.PI * 2);
                    ctx.fill();
                }
            }

            ctx.fillStyle = Festive.gold;
            const pins = [0, L];
            for (let i = 0; i < pins.length; i++) {
                ctx.beginPath();
                ctx.arc(face.mapX(pins[i], face.wireCAt(pins[i])), face.mapY(pins[i], face.wireCAt(pins[i])), face.s(1.5), 0, Math.PI * 2);
                ctx.fill();
            }
        }

        function compactStep() { return face.compact ? 2.4 : 2.8; }
    }

    AxisFlow {
        id: wsLayout
        vertical: face.isVertical
        z: 1
        x: 0
        y: 0

        Repeater {
            model: face.widget ? (face.widget.slotModel || face.widget.workspaceCount) : 0

            delegate: WorkspaceSlot {
                id: slot
                widget: face.widget
                isVertical: face.isVertical
                cascadeBaseDelay: 0
                cascadeStepDelay: 55
                slideDuration: 500
                slideEasing: Easing.OutBack
                opacityDuration: 450

                readonly property real len: shown ? face.pitch : 0
                width: face.isVertical ? face.cross : len
                height: face.isVertical ? len : face.cross

                readonly property color bulbColor: face.palette[Math.max(0, index) % 4]
                readonly property bool lamp: index === face.activeIdx && !face.sparkRunning
                readonly property real litTarget: lamp ? 1.0 : Math.max(isOccupied ? 0.72 : 0.0, isHovered ? 0.55 : 0.0)
                property real lit: litTarget
                Behavior on lit { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

                readonly property real hot: Math.max(0, (lit - 0.72) / 0.28)
                readonly property real glowMul: lamp ? (0.78 + 0.22 * face.twinkle + 0.7 * face.flash) : 1.0
                readonly property color unlitColor: face.mix(ThemeBackend.surface2, bulbColor, 0.2)
                readonly property color glassColor: face.mix(face.mix(unlitColor, bulbColor, lit), Qt.rgba(1, 1, 1, 1), 0.3 * hot)

                Item {
                    id: bulbBox
                    width: face.bulbW
                    height: face.bulbH
                    transformOrigin: Item.Top
                    readonly property real swing: slot.lamp ? face.flash * 14 * Math.sin((1 - face.flash) * 15) : 0
                    readonly property real strandX: face.wireCAt(slot.y + slot.height / 2)
                    rotation: (face.isVertical ? (strandX > face.cross / 2 ? -face.strandTilt : face.strandTilt) : 0) + swing
                    scale: slot.pressed ? 0.92 : (slot.lamp ? 1.14 : (slot.isHovered ? 1.1 : 1.0))
                    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                    x: face.isVertical ? strandX - width / 2 : (slot.width - width) / 2
                    y: face.isVertical ? slot.height / 2 : face.hook

                    Rectangle {
                        anchors.centerIn: glass
                        width: face.bulbW * 2.4
                        height: width
                        radius: width / 2
                        color: Qt.rgba(slot.bulbColor.r, slot.bulbColor.g, slot.bulbColor.b, Math.min(0.5, 0.13 * slot.lit * slot.glowMul))
                        visible: slot.lit > 0.02
                    }

                    Rectangle {
                        anchors.centerIn: glass
                        width: face.bulbW * 1.6
                        height: width
                        radius: width / 2
                        color: Qt.rgba(slot.bulbColor.r, slot.bulbColor.g, slot.bulbColor.b, Math.min(0.7, 0.3 * slot.lit * slot.glowMul))
                        visible: slot.lit > 0.02
                    }

                    Rectangle {
                        id: glass
                        y: 1.6 * face.u
                        width: face.bulbW
                        height: face.bulbH - 1.6 * face.u
                        radius: width / 2
                        topLeftRadius: width * 0.34
                        topRightRadius: width * 0.34
                        color: slot.glassColor
                        border.width: Math.max(1, face.s(0.9))
                        border.color: face.mix(Qt.alpha(ThemeBackend.text, 0.3), Qt.lighter(slot.bulbColor, 1.4), slot.lit)

                        Rectangle {
                            x: parent.width * 0.2
                            y: parent.height * 0.16
                            width: parent.width * 0.3
                            height: parent.height * 0.3
                            radius: width / 2
                            color: "white"
                            opacity: 0.18 + 0.55 * slot.lit
                        }
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: face.bulbW * 0.72
                        height: 2.4 * face.u
                        radius: 0.8 * face.u
                        color: "#8a7346"
                        border.width: Math.max(0.5, 0.4 * face.u)
                        border.color: "#5c4a28"
                    }

                    Item {
                        id: glint
                        x: face.bulbW * 1.05
                        y: 1.4 * face.u
                        visible: slot.lamp
                        opacity: 0.35 + 0.65 * face.twinkle
                        rotation: 14
                        scale: 0.8 + 0.4 * face.twinkle + 0.5 * face.flash

                        Rectangle {
                            anchors.centerIn: parent
                            width: 3.4 * face.u
                            height: Math.max(1, 0.6 * face.u)
                            radius: height / 2
                            color: Festive.snow
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.max(1, 0.6 * face.u)
                            height: 3.4 * face.u
                            radius: width / 2
                            color: Festive.snow
                        }
                    }
                }
            }
        }
    }

    Item {
        id: sparkLayer
        z: 3
        anchors.fill: parent
        visible: face.sparkRunning

        Repeater {
            model: 4

            delegate: Rectangle {
                required property int index
                readonly property real a: face.sparkA - face.sparkDir * index * face.s(2.6)
                readonly property real c: face.wireCAt(a)
                readonly property real d: face.s(index === 0 ? 4.2 : 3.4 - index * 0.6)
                width: d
                height: d
                radius: d / 2
                x: face.mapX(a, c) - d / 2
                y: face.mapY(a, c) - d / 2
                color: index === 0 ? Festive.snow : Festive.gold
                opacity: 1.0 - index * 0.24

                Rectangle {
                    visible: index === 0
                    anchors.centerIn: parent
                    width: parent.width * 2.6
                    height: width
                    radius: width / 2
                    color: Qt.alpha(Festive.gold, 0.35)
                    z: -1
                }
            }
        }
    }
}
