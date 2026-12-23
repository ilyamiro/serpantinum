pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../reusables"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var window
    required property bool isPrimary
    required property bool showConnected
    required property bool showScanning
    required property bool isDangerState
    required property bool isMyDisconnecting
    required property real disconnectFill
    required property int coreIndex

    anchors.fill: parent
    enabled: false

    readonly property bool running: window.visible && visible
    readonly property real u: window.s(1)
    readonly property real sizeScale: width > 0 ? width / (170 * u) : 1.0
    readonly property real wreathTarget: (showConnected && !isMyDisconnecting)
        ? Math.max(0.0, 1.0 - disconnectFill * 1.4 - (isDangerState ? 0.55 : 0.0))
        : 0.0

    property real wreathFade: wreathTarget
    Behavior on wreathFade { enabled: decor.window.visible; NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

    SettledCanvas {
        id: wreathCanvas
        targetWidth: parent.width + 24 * decor.u
        targetHeight: targetWidth
        x: ((parent ? parent.width : 0) - targetWidth) / 2
        y: ((parent ? parent.height : 0) - targetHeight) / 2
        opacity: decor.wreathFade
        visible: opacity > 0.01

        property color pine: Festive.green
        property color berry: Festive.red
        property color gold: Festive.gold
        property bool showBaubleCap: !decor.isPrimary
        onPineChanged: requestPaint()
        onBerryChanged: requestPaint()
        onGoldChanged: requestPaint()
        onShowBaubleCapChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let u = decor.u;
            let cx = w / 2, cy = h / 2;
            let rad = (width - 24 * u) / 2 + 2.5 * u;
            let r = Festive.rng(1400 + decor.coreIndex * 31);
            let dark = Qt.darker(pine, 1.7);
            let light = Qt.lighter(pine, 1.35);

            ctx.beginPath();
            ctx.arc(cx, cy, rad, 0, Math.PI * 2);
            ctx.strokeStyle = dark;
            ctx.lineWidth = 3.2 * u;
            ctx.stroke();

            let steps = Math.max(48, Math.round((Math.PI * 2 * rad) / (2.8 * u)));
            ctx.lineCap = "round";
            for (let i = 0; i < steps; i++) {
                let a = (i / steps) * Math.PI * 2;
                let px = cx + Math.cos(a) * rad;
                let py = cy + Math.sin(a) * rad;
                let side = i % 2 === 0 ? 1 : -1;
                let tang = a + Math.PI / 2;
                let na = tang + side * (0.65 + r() * 0.55) + (r() < 0.5 ? Math.PI : 0);
                let len = (3.4 + r() * 2.4) * u;
                ctx.strokeStyle = i % 3 === 0 ? light : (i % 3 === 1 ? pine : dark);
                ctx.lineWidth = Math.max(0.8, 1.0 * u);
                ctx.beginPath();
                ctx.moveTo(px, py);
                ctx.lineTo(px + Math.cos(na) * len, py + Math.sin(na) * len);
                ctx.stroke();
            }

            let clusters = 6;
            for (let c = 0; c < clusters; c++) {
                let a = (c / clusters) * Math.PI * 2 + 0.35;
                let bx = cx + Math.cos(a) * (rad + 0.8 * u);
                let by = cy + Math.sin(a) * (rad + 0.8 * u);
                let offs = [[-1.6, 0.8], [1.6, 0.6], [0, -1.3]];
                for (let b = 0; b < offs.length; b++) {
                    let x = bx + offs[b][0] * u;
                    let y = by + offs[b][1] * u;
                    let rg = ctx.createRadialGradient(x - 0.5 * u, y - 0.5 * u, 0.2 * u, x, y, 1.8 * u);
                    rg.addColorStop(0, Qt.lighter(berry, 1.45));
                    rg.addColorStop(1, Qt.darker(berry, 1.45));
                    ctx.beginPath();
                    ctx.arc(x, y, 1.7 * u, 0, Math.PI * 2);
                    ctx.fillStyle = rg;
                    ctx.fill();
                    ctx.beginPath();
                    ctx.arc(x - 0.5 * u, y - 0.55 * u, 0.45 * u, 0, Math.PI * 2);
                    ctx.fillStyle = Qt.rgba(1, 1, 1, 0.85);
                    ctx.fill();
                }
            }

            if (showBaubleCap) {
                let capW = 20 * u;
                let capH = 7 * u;
                let topY = cy - rad - capH * 0.55;
                ctx.beginPath();
                ctx.arc(cx, topY - 3.5 * u, 3.2 * u, 0, Math.PI * 2);
                ctx.lineWidth = Math.max(1, 1.1 * u);
                ctx.strokeStyle = Qt.darker(gold, 1.25);
                ctx.stroke();
                let cg = ctx.createLinearGradient(0, topY, 0, topY + capH);
                cg.addColorStop(0, Qt.lighter(gold, 1.25));
                cg.addColorStop(1, Qt.darker(gold, 1.35));
                ctx.beginPath();
                ctx.roundedRect(cx - capW / 2, topY, capW, capH, 2.2 * u, 2.2 * u);
                ctx.fillStyle = cg;
                ctx.fill();
            }
        }
    }

    Repeater {
        model: 8
        delegate: Item {
            id: wreathLight
            required property int index
            readonly property var bulbColors: [Festive.red, Festive.gold, Festive.blue, Festive.green]
            readonly property color lightColor: bulbColors[(index + decor.coreIndex) % bulbColors.length]
            readonly property real angle: (index / 8) * Math.PI * 2 + 0.12
            readonly property real orbitR: decor.width / 2 + 2.8 * decor.u
            readonly property real dotSize: Math.max(3, 4.2 * decor.u * decor.sizeScale)
            property real glow: 1.0

            width: dotSize * 3.4
            height: width
            x: decor.width / 2 + Math.cos(angle) * orbitR - width / 2
            y: decor.height / 2 + Math.sin(angle) * orbitR - height / 2
            opacity: decor.wreathFade
            visible: opacity > 0.01

            SequentialAnimation on glow {
                running: decor.running && wreathLight.visible
                loops: Animation.Infinite
                PauseAnimation { duration: (wreathLight.index * 370 + decor.coreIndex * 230) % 1300 }
                NumberAnimation { to: 0.28; duration: 850 + wreathLight.index * 110; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 850 + wreathLight.index * 110; easing.type: Easing.InOutSine }
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: width
                radius: width / 2
                color: Qt.rgba(wreathLight.lightColor.r, wreathLight.lightColor.g, wreathLight.lightColor.b, 0.28)
                opacity: wreathLight.glow
            }

            Rectangle {
                anchors.centerIn: parent
                width: wreathLight.dotSize
                height: width
                radius: width / 2
                color: Qt.lighter(wreathLight.lightColor, 0.78)

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: Qt.lighter(wreathLight.lightColor, 1.23)
                    opacity: wreathLight.glow
                }

                Rectangle {
                    x: parent.width * 0.22
                    y: parent.height * 0.18
                    width: parent.width * 0.38
                    height: width
                    radius: width / 2
                    color: "white"
                    opacity: 0.35 + 0.45 * wreathLight.glow
                }
            }
        }
    }

    Item {
        id: scanFlakes
        anchors.centerIn: parent
        width: parent.width + 26 * decor.u
        height: width
        opacity: decor.showScanning ? 0.72 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { enabled: decor.window.visible; NumberAnimation { duration: 350; easing.type: Easing.InOutQuad } }

        RotationAnimation on rotation {
            running: decor.running && scanFlakes.visible
            from: 0
            to: 360
            duration: 28000
            loops: Animation.Infinite
        }

        Repeater {
            model: 4
            delegate: FestiveSnowflake {
                required property int index
                readonly property real angle: index * Math.PI / 2 + Math.PI / 4
                readonly property real rad: scanFlakes.width / 2 - 4 * decor.u
                size: 11 * decor.u
                x: scanFlakes.width / 2 + Math.cos(angle) * rad - width / 2
                y: scanFlakes.height / 2 + Math.sin(angle) * rad - height / 2
            }
        }
    }

    Item {
        id: hatMirrorWrap
        anchors.fill: parent
        visible: decor.isPrimary
        transform: Scale {
            origin.x: hatMirrorWrap.width / 2
            xScale: I18n.rtl ? -1 : 1
        }

        SantaHat {
            readonly property real rad: decor.width / 2
            u: decor.u * 1.72 * decor.sizeScale
            swaying: decor.running && hatMirrorWrap.visible
            baseRotation: 23
            x: decor.width / 2 + rad * 0.34 - width * 0.48
            y: decor.height / 2 - rad * 0.92 - height * 0.68
        }
    }
}
