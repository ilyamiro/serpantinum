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

    property real sparkle: 0
    property real phase: 0
    property real shake: 0
    property real amp: 0.6 + 2.2 * Math.max(0, Math.min(1, value))
    Behavior on amp { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }

    readonly property real swing: !running ? 0 : Math.sin(phase * 2 * Math.PI) * amp + Math.sin(phase * 2 * Math.PI * 9) * 3.5 * shake
    readonly property real pivotY: -cap.height + 1.2 * u

    NumberAnimation on phase {
        running: bauble.running
        from: 0
        to: 1
        duration: 2800 + bauble.sparkleOffset % 700
        loops: Animation.Infinite
    }

    NumberAnimation {
        id: jingle
        target: bauble
        property: "shake"
        from: 1
        to: 0
        duration: 1100
        easing.type: Easing.OutCubic
    }

    property bool hot: value > 0.85
    onHotChanged: if (hot && running && !jingle.running) jingle.restart()

    SequentialAnimation {
        running: bauble.running
        loops: Animation.Infinite
        onRunningChanged: if (!running) bauble.sparkle = 0
        PauseAnimation { duration: bauble.sparkleOffset }
        NumberAnimation { target: bauble; property: "sparkle"; to: 1; duration: 260; easing.type: Easing.OutBack }
        NumberAnimation { target: bauble; property: "sparkle"; to: 0; duration: 320; easing.type: Easing.InCubic }
        PauseAnimation { duration: bauble.sparkleDelay }
    }

    ShaderEffect {
        anchors.centerIn: parent
        width: Math.ceil(parent.width * 1.3)
        height: width

        property vector2d itemSize: Qt.vector2d(width, height)
        property real diameter: Math.min(bauble.width, bauble.height)
        property real fillRatio: Math.max(0, Math.min(1, bauble.value))
        property real strokeWidth: bauble.stroke
        property real sparkle: Math.max(0, bauble.sparkle)
        property color warmColor: bauble.warm
        property color stripeColor: Festive.red
        property color snowColor: Festive.snow

        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/gauges/christmas_bauble.frag.qsb"
    }

    Canvas {
        id: cap
        readonly property real capW: bauble.width * 0.3
        readonly property real capH: Math.max(2, bauble.width * 0.1)
        readonly property real hookH: Math.max(2, bauble.width * 0.1)
        property color gold: Festive.gold
        anchors.horizontalCenter: parent.horizontalCenter
        width: capW + 2
        height: capH + hookH + 1
        y: -height + 1.2 * bauble.u
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onGoldChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let cx = width / 2;
            ctx.beginPath();
            ctx.arc(cx, hookH * 0.55, hookH * 0.5, 0, Math.PI * 2);
            ctx.lineWidth = Math.max(0.7, bauble.u * 0.6);
            ctx.strokeStyle = Qt.darker(gold, 1.2);
            ctx.stroke();
            let g = ctx.createLinearGradient(0, hookH, 0, hookH + capH);
            g.addColorStop(0, Qt.lighter(gold, 1.2));
            g.addColorStop(1, Qt.darker(gold, 1.35));
            ctx.beginPath();
            ctx.roundedRect(cx - capW / 2, hookH, capW, capH, capH * 0.35, capH * 0.35);
            ctx.fillStyle = g;
            ctx.fill();
        }
    }
}
