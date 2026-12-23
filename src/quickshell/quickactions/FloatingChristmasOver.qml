pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../reusables"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var host
    anchors.fill: parent
    enabled: false

    readonly property bool running: host.christmasRunning && visible
    readonly property real u: host.s(1)
    readonly property string edge: host.activeEdge
    readonly property real rTL: host.christmasCornerTL
    readonly property real rTR: host.christmasCornerTR

    readonly property bool wideMode: width >= 105 * u
    readonly property real wideOpacity: Math.max(0, Math.min(1, (width - 85 * u) / (36 * u)))
    readonly property real compactOpacity: 1.0 - wideOpacity

    readonly property real garlandLeftInset: Math.max(rTL * 0.85, 18 * u)
    readonly property real garlandRightInset: Math.max(rTR * 0.85, 18 * u)
    readonly property real paintWidth: garlandCanvas.width
    readonly property real garlandSpan: Math.max(0, paintWidth - garlandLeftInset - garlandRightInset)
    readonly property real garlandHookY: 1.9 * u
    readonly property real garlandSag: Math.min(3.2 * u, height * 0.08)
    readonly property int garlandSwags: Math.max(2, Math.round(garlandSpan / (140 * u)))

    readonly property bool hatOnRight: {
        if (edge === "left") return true;
        if (edge === "right") return false;
        return !I18n.rtl;
    }
    readonly property bool showHat: edge !== "top" && width >= 26 * u && height >= 26 * u

    function garlandPoint(i, t) {
        let span = garlandSpan / garlandSwags;
        return {
            x: garlandLeftInset + span * (i + t),
            y: garlandHookY + garlandSag * 4 * t * (1 - t),
            a: Math.atan2(garlandSag * 4 * (1 - 2 * t), span)
        };
    }

    readonly property int garlandBulbCount: (wideMode && garlandSpan > 12 * u) ? Math.min(48, garlandSwags * 3) : 0

    Item {
        id: wideGarlandLayer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: decor.garlandHookY + decor.garlandSag + 10 * decor.u
        opacity: decor.wideOpacity
        visible: opacity > 0.01

        SettledCanvas {
            id: garlandCanvas
            targetWidth: parent.width
            targetHeight: parent.height
            property color pine: Festive.green
            property color bow: Festive.red
            property int swags: decor.garlandSwags
            property real span: decor.garlandSpan
            onSwagsChanged: requestPaint()
            onSpanChanged: requestPaint()
            onPineChanged: requestPaint()
            onBowChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                if (width <= 0 || decor.garlandSpan <= 12 * decor.u) return;
                let u = decor.u;
                let r = Festive.rng(5281);
                let dark = Qt.darker(pine, 1.75);
                let mid = pine;
                let light = Qt.lighter(pine, 1.35);
                let needle = 2.2 * u;
                ctx.lineCap = "round";

                for (let i = 0; i < swags; i++) {
                    ctx.beginPath();
                    for (let t = 0; t <= 1.0001; t += 0.02) {
                        let p = decor.garlandPoint(i, t);
                        if (t === 0) ctx.moveTo(p.x, p.y);
                        else ctx.lineTo(p.x, p.y);
                    }
                    ctx.strokeStyle = dark;
                    ctx.lineWidth = 1.65 * u;
                    ctx.stroke();

                    let swagSpan = decor.garlandSpan / swags;
                    let n = Math.ceil(swagSpan / (1.9 * u));
                    for (let k = 0; k <= n; k++) {
                        let p = decor.garlandPoint(i, k / n);
                        let side = (k % 2 === 0) ? 1 : -1;
                        let ang = p.a + side * (0.9 + r() * 0.5) + (r() < 0.5 ? Math.PI : 0);
                        let len = needle * (0.7 + r() * 0.45);
                        ctx.strokeStyle = (k % 3 === 0) ? light : (k % 3 === 1 ? mid : dark);
                        ctx.lineWidth = Math.max(0.65, 0.65 * u);
                        ctx.beginPath();
                        ctx.moveTo(p.x, p.y);
                        ctx.lineTo(p.x + Math.cos(ang) * len, p.y + Math.sin(ang) * len);
                        ctx.stroke();
                    }
                }

                function drawBow(cx, cy) {
                    ctx.save();
                    ctx.translate(cx, cy);
                    ctx.scale(u * 0.7, u * 0.7);
                    ctx.fillStyle = Qt.darker(bow, 1.25);
                    ctx.beginPath();
                    ctx.moveTo(-0.5, 0.5); ctx.lineTo(-2.8, 5.6); ctx.lineTo(-1.4, 5.0); ctx.lineTo(-0.5, 6.2); ctx.lineTo(0, 1);
                    ctx.moveTo(0.5, 0.5); ctx.lineTo(2.8, 5.6); ctx.lineTo(1.4, 5.0); ctx.lineTo(0.5, 6.2); ctx.lineTo(0, 1);
                    ctx.fill();
                    ctx.fillStyle = bow;
                    ctx.beginPath();
                    ctx.moveTo(0, 0); ctx.bezierCurveTo(-1.8, -3.2, -5.2, -2.3, -4.4, 0.4); ctx.bezierCurveTo(-3.9, 2.2, -1.4, 1.3, 0, 0);
                    ctx.moveTo(0, 0); ctx.bezierCurveTo(1.8, -3.2, 5.2, -2.3, 4.4, 0.4); ctx.bezierCurveTo(3.9, 2.2, 1.4, 1.3, 0, 0);
                    ctx.fill();
                    ctx.strokeStyle = Qt.darker(bow, 1.6);
                    ctx.lineWidth = 0.5;
                    ctx.stroke();
                    ctx.beginPath();
                    ctx.arc(0, 0, 1.15, 0, Math.PI * 2);
                    ctx.fillStyle = Qt.lighter(bow, 1.15);
                    ctx.fill();
                    ctx.restore();
                }

                for (let i = 1; i < swags; i++) {
                    let p = decor.garlandPoint(i, 0);
                    drawBow(p.x, p.y);
                }
            }
        }

        FestiveTimeline {
            id: bulbTimeline
            running: decor.running && wideGarlandLayer.visible && decor.garlandBulbCount > 0
        }

        ShaderEffect {
            readonly property real pad: 8 * decor.u
            x: -pad
            y: -pad
            width: parent.width + pad * 2
            height: parent.height + pad * 2
            visible: decor.garlandBulbCount > 0

            property vector2d itemSize: Qt.vector2d(width, height)
            property vector2d origin: Qt.vector2d(pad, pad)
            property real time: bulbTimeline.elapsed
            property real u: decor.u
            property real ub: decor.u * 0.58
            property real leftInset: decor.garlandLeftInset
            property real span: decor.garlandSpan
            property real swags: decor.garlandSwags
            property real hookY: decor.garlandHookY
            property real sag: decor.garlandSag
            property real xScale: decor.paintWidth > 0 ? decor.width / decor.paintWidth : 1
            property real count: decor.garlandBulbCount
            property real useFixed: 0
            property real fixedTilt: 0
            property real fixedPeriod: 1
            property color c0: Festive.red
            property color c1: Festive.gold
            property color c2: Festive.green
            property color c3: Festive.blue
            property color d0: Qt.lighter(Festive.red, 0.7)
            property color d1: Qt.lighter(Festive.gold, 0.7)
            property color d2: Qt.lighter(Festive.green, 0.7)
            property color d3: Qt.lighter(Festive.blue, 0.7)
            property color l0: Qt.lighter(Festive.red, 1.2)
            property color l1: Qt.lighter(Festive.gold, 1.2)
            property color l2: Qt.lighter(Festive.green, 1.2)
            property color l3: Qt.lighter(Festive.blue, 1.2)

            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/festive_bulbs.frag.qsb"
        }
    }

    Item {
        id: compactCapLayer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 16 * decor.u
        opacity: decor.compactOpacity
        visible: opacity > 0.01 && decor.width >= 20 * decor.u

        FestiveTimeline {
            id: capTimeline
            running: decor.running && compactCapLayer.visible
        }

        ShaderEffect {
            readonly property real pad: 8 * decor.u
            readonly property real bulbW: 5 * decor.u * 0.55
            x: -pad
            y: -pad
            width: parent.width + pad * 2
            height: parent.height + pad * 2

            property vector2d itemSize: Qt.vector2d(width, height)
            property vector2d origin: Qt.vector2d(pad, pad)
            property real time: capTimeline.elapsed
            property real u: decor.u
            property real ub: decor.u * 0.55
            property real leftInset: (decor.edge === "right") ? 4 * decor.u + bulbW / 2 : decor.width - bulbW / 2 - 4 * decor.u
            property real span: 0
            property real swags: 1
            property real hookY: 1.4 * decor.u - 0.25 * decor.u
            property real sag: 0
            property real xScale: 1
            property real count: 1
            property real useFixed: 1
            property real fixedTilt: decor.edge === "right" ? 10 : -10
            property real fixedPeriod: 1.25
            property color c0: Festive.gold
            property color c1: Festive.gold
            property color c2: Festive.gold
            property color c3: Festive.gold
            property color d0: Qt.lighter(Festive.gold, 0.7)
            property color d1: d0
            property color d2: d0
            property color d3: d0
            property color l0: Qt.lighter(Festive.gold, 1.2)
            property color l1: l0
            property color l2: l0
            property color l3: l0

            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/festive_bulbs.frag.qsb"
        }
    }

    FestiveHolly {
        u: (decor.wideMode ? 0.72 : 0.48) * decor.u
        visible: (!decor.showHat || decor.hatOnRight) && (decor.wideOpacity > 0.05 || decor.edge === "right")
        opacity: decor.edge === "right" ? 1.0 : decor.wideOpacity
        x: Math.max(3 * decor.u, decor.rTL * 0.22)
        y: 1.4 * decor.u
        leafColor: Festive.green
        berryColor: Festive.red
    }

    FestiveHolly {
        u: (decor.wideMode ? 0.72 : 0.48) * decor.u
        mirrored: true
        visible: (!decor.showHat || !decor.hatOnRight) && (decor.wideOpacity > 0.05 || decor.edge === "left")
        opacity: decor.edge === "left" ? 1.0 : decor.wideOpacity
        x: decor.width - width - Math.max(3 * decor.u, decor.rTR * 0.22)
        y: 1.4 * decor.u
        leafColor: Festive.green
        berryColor: Festive.red
    }

    SantaHat {
        id: cornerHat
        visible: decor.showHat
        u: decor.u * (decor.wideMode ? 0.58 : 0.46)
        swaying: decor.running && visible
        baseRotation: decor.hatOnRight ? 18 : -18
        x: decor.hatOnRight
            ? decor.width - width * 0.66 - decor.rTR * 0.1
            : -width * 0.34 + decor.rTL * 0.1
        y: -height * 0.44
    }
}
