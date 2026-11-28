import QtQuick
import "../../../"

Item {
    id: bauble

    property real value: 0
    property real u: 1
    property bool running: false
    property int sparkleDelay: 2600
    property int sparkleOffset: 0

    readonly property real stroke: Math.max(2, 2.5 * u)
    readonly property color warm: {
        let v = Math.max(0, Math.min(1, value));
        let a = v < 0.5 ? Festive.green : Festive.gold;
        let b = v < 0.5 ? Festive.gold : Festive.red;
        let t = v < 0.5 ? v / 0.5 : (v - 0.5) / 0.5;
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1);
    }

    Rectangle {
        anchors.centerIn: parent
        width: parent.width * 1.3
        height: width
        radius: width / 2
        color: Qt.alpha(bauble.warm, 0.05 + 0.2 * bauble.value)
    }

    Canvas {
        id: ring
        anchors.fill: parent
        property real v: bauble.value
        property color warmColor: bauble.warm
        property color trackColor: ThemeBackend.surface2
        onVChanged: requestPaint()
        onWarmColorChanged: requestPaint()
        onTrackColorChanged: requestPaint()
        onWidthChanged: requestPaint()
        Connections {
            target: Festive
            function onRedChanged() { ring.requestPaint(); }
        }
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            let sw = bauble.stroke;
            let cx = w / 2, cy = h / 2;
            let start0 = -Math.PI / 2;
            let r = Math.min(w, h) / 2 - sw / 2;
            let ir = r - sw / 2;

            let g = ctx.createRadialGradient(cx - ir * 0.35, cy - ir * 0.4, ir * 0.1, cx, cy, ir);
            g.addColorStop(0, Qt.rgba(warmColor.r, warmColor.g, warmColor.b, 0.5));
            g.addColorStop(1, Qt.rgba(warmColor.r, warmColor.g, warmColor.b, 0.16 + 0.22 * v));
            ctx.beginPath();
            ctx.arc(cx, cy, ir, 0, Math.PI * 2);
            ctx.fillStyle = g;
            ctx.fill();

            ctx.save();
            ctx.beginPath();
            ctx.arc(cx, cy, ir, 0, Math.PI * 2);
            ctx.clip();
            ctx.lineWidth = Math.max(0.7, sw * 0.28);
            ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.2);
            let bands = [-0.5, 0.5];
            for (let b = 0; b < bands.length; b++) {
                let by = cy + bands[b] * ir;
                let hw = Math.sqrt(Math.max(0, ir * ir - (by - cy) * (by - cy)));
                ctx.beginPath();
                ctx.moveTo(cx - hw, by);
                ctx.lineTo(cx + hw, by);
                ctx.stroke();
            }
            ctx.restore();

            ctx.lineWidth = sw;
            ctx.lineCap = "butt";
            let seg0 = Math.PI * 2 / 14;
            for (let i = 0; i < 14; i++) {
                ctx.beginPath();
                ctx.arc(cx, cy, r, start0 + i * seg0, start0 + (i + 1) * seg0);
                ctx.strokeStyle = i % 2 === 0 ? Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.3) : Qt.rgba(1, 1, 1, 0.16);
                ctx.stroke();
            }

            let start = -Math.PI / 2;
            let total = Math.max(0, Math.min(1, v)) * Math.PI * 2;
            if (total > 0.001) {
                let seg = Math.PI * 2 / 14;
                let n = Math.ceil(total / seg);
                for (let i = 0; i < n; i++) {
                    let a0 = start + i * seg;
                    let a1 = start + Math.min(total, (i + 1) * seg);
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, a0, a1);
                    ctx.strokeStyle = i % 2 === 0 ? Festive.red : Festive.snow;
                    ctx.stroke();
                }
            }

            ctx.beginPath();
            ctx.arc(cx, cy, ir, Math.PI * 1.08, Math.PI * 1.42);
            ctx.lineWidth = Math.max(0.8, sw * 0.4);
            ctx.lineCap = "round";
            ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.55);
            ctx.stroke();
        }
    }

    Canvas {
        id: cap
        readonly property real capW: bauble.width * 0.3
        readonly property real capH: Math.max(2, bauble.width * 0.1)
        readonly property real hookH: Math.max(2, bauble.width * 0.1)
        anchors.horizontalCenter: parent.horizontalCenter
        width: capW + 2
        height: capH + hookH + 1
        y: -height + 1.2 * bauble.u
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: Festive
            function onGoldChanged() { cap.requestPaint(); }
        }
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let cx = width / 2;
            ctx.beginPath();
            ctx.arc(cx, hookH * 0.55, hookH * 0.5, 0, Math.PI * 2);
            ctx.lineWidth = Math.max(0.7, bauble.u * 0.6);
            ctx.strokeStyle = Qt.darker(Festive.gold, 1.2);
            ctx.stroke();
            let g = ctx.createLinearGradient(0, hookH, 0, hookH + capH);
            g.addColorStop(0, Qt.lighter(Festive.gold, 1.2));
            g.addColorStop(1, Qt.darker(Festive.gold, 1.35));
            ctx.beginPath();
            ctx.roundedRect(cx - capW / 2, hookH, capW, capH, capH * 0.35, capH * 0.35);
            ctx.fillStyle = g;
            ctx.fill();
        }
    }

    Item {
        id: sparkle
        readonly property real size: 7 * bauble.u
        width: size
        height: size
        x: bauble.width * 0.3 - size / 2
        y: bauble.height * 0.3 - size / 2
        opacity: 0
        scale: 0.5
        visible: opacity > 0

        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.85
            height: width
            radius: width / 2
            color: Qt.rgba(1, 1, 1, 0.16)
        }

        Canvas {
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let c = width / 2, e = width / 2 - 0.2, k = width * 0.07;
                ctx.beginPath();
                ctx.moveTo(c, c - e);
                ctx.quadraticCurveTo(c + k, c - k, c + e, c);
                ctx.quadraticCurveTo(c + k, c + k, c, c + e);
                ctx.quadraticCurveTo(c - k, c + k, c - e, c);
                ctx.quadraticCurveTo(c - k, c - k, c, c - e);
                ctx.closePath();
                ctx.fillStyle = "rgba(255,255,255,0.95)";
                ctx.fill();
            }
        }

        SequentialAnimation {
            running: bauble.running
            loops: Animation.Infinite
            PauseAnimation { duration: bauble.sparkleOffset }
            ParallelAnimation {
                NumberAnimation { target: sparkle; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutCubic }
                NumberAnimation { target: sparkle; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack }
            }
            ParallelAnimation {
                NumberAnimation { target: sparkle; property: "opacity"; to: 0; duration: 320; easing.type: Easing.InCubic }
                NumberAnimation { target: sparkle; property: "scale"; to: 0.4; duration: 320 }
            }
            PauseAnimation { duration: bauble.sparkleDelay }
        }
    }
}
