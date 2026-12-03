pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../christmas"

Item {
    id: decor
    anchors.fill: parent
    enabled: false
    clip: true

    property var currentLevels: []
    property int levelCount: 16
    property real spacing: 4
    property real maxLength: height
    property real minLength: 2
    property real radiusRatio: 0.35
    property bool edgeFade: false
    property bool continuous: false
    property bool running: false

    readonly property real u: Math.max(0.45, Math.min(width, height) / 110)

    Canvas {
        id: snowCanvas
        anchors.fill: parent
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property var levels: decor.currentLevels
        property int countVal: decor.levelCount
        property real spacingVal: decor.spacing
        property real maxLen: decor.maxLength
        property real minLen: decor.minLength
        property real radRatio: decor.radiusRatio
        property bool fadeEdges: decor.edgeFade
        property bool contMode: decor.continuous

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onLevelsChanged: requestPaint()
        onCountValChanged: requestPaint()
        onSpacingValChanged: requestPaint()
        onMaxLenChanged: requestPaint()
        onMinLenChanged: requestPaint()
        onRadRatioChanged: requestPaint()
        onFadeEdgesChanged: requestPaint()
        onContModeChanged: requestPaint()

        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 2 || h <= 2) return;
            let n = Math.max(2, countVal);
            let lv = levels || [];
            let unit = decor.u;

            if (contMode) {
                let stepX = w / (n - 1);
                function py(k) {
                    let v = (k >= 0 && k < lv.length) ? (lv[k] || 0.0) : 0.0;
                    return h - v * maxLen;
                }

                ctx.beginPath();
                ctx.moveTo(0, py(0));
                ctx.lineTo(0.5 * stepX, (py(0) + py(1)) * 0.5);
                for (let k = 1; k < n - 1; k++) {
                    let mx = (k + 0.5) * stepX;
                    let my = (py(k) + py(k + 1)) * 0.5;
                    ctx.quadraticCurveTo(k * stepX, py(k), mx, my);
                }
                ctx.lineTo(w, py(n - 1));

                ctx.lineCap = "round";
                ctx.lineJoin = "round";
                ctx.lineWidth = Math.max(2.2, 3.6 * unit);
                ctx.strokeStyle = Qt.rgba(snow.r, snow.g, snow.b, 0.34);
                ctx.stroke();

                ctx.lineWidth = Math.max(1.1, 1.7 * unit);
                ctx.strokeStyle = Qt.rgba(snow.r, snow.g, snow.b, 0.88);
                ctx.stroke();

                let baseG = ctx.createLinearGradient(0, h - Math.max(2.5, 4.0 * unit), 0, h);
                baseG.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.0));
                baseG.addColorStop(1, Qt.rgba(snow.r, snow.g, snow.b, 0.52));
                ctx.fillStyle = baseG;
                ctx.fillRect(0, h - Math.max(2.5, 4.0 * unit), w, Math.max(2.5, 4.0 * unit));
            } else {
                let thickness = (w - (n - 1) * spacingVal) / n;
                if (thickness > 1.2) {
                    let slot = thickness + spacingVal;
                    let capH = Math.max(1.8, Math.min(thickness * 0.55, 4.6 * unit));
                    for (let i = 0; i < n; i++) {
                        let x0 = i * slot;
                        let level = (i < lv.length) ? (lv[i] || 0.0) : 0.0;
                        let e = 1.0;
                        if (fadeEdges) {
                            e = Math.min(1.0, Math.sin(i / Math.max(1, n - 1) * Math.PI) * 2.0);
                            e = e * e * (3.0 - 2.0 * e);
                            level *= e;
                        }
                        let alpha = (0.45 + 0.5 * Math.min(1.0, level * 1.4)) * e;
                        if (alpha < 0.04) continue;
                        let len = Math.max(minLen, level * maxLen);
                        let topY = h - len;
                        let r = Math.min(thickness * radRatio, len * 0.5);
                        let overhang = Math.min(spacingVal * 0.25, 1.0 * unit);
                        let cx0 = x0 - overhang;
                        let cw = thickness + overhang * 2;
                        let ch = Math.min(capH, Math.max(1.6, len * 0.55));
                        let crownY = Math.max(0.5, topY - ch * 0.42);

                        let cg = ctx.createLinearGradient(0, crownY, 0, topY + ch * 0.7);
                        cg.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, alpha * 0.94));
                        cg.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, alpha * 0.72));

                        ctx.beginPath();
                        ctx.moveTo(cx0, topY + Math.min(r * 0.7, ch * 0.55));
                        ctx.quadraticCurveTo(cx0 + cw * 0.22, crownY, cx0 + cw * 0.5, crownY - ch * 0.08);
                        ctx.quadraticCurveTo(cx0 + cw * 0.78, crownY, cx0 + cw, topY + Math.min(r * 0.7, ch * 0.55));
                        ctx.quadraticCurveTo(cx0 + cw * 0.72, topY + ch * 0.65, cx0 + cw * 0.5, topY + ch * 0.42);
                        ctx.quadraticCurveTo(cx0 + cw * 0.28, topY + ch * 0.65, cx0, topY + Math.min(r * 0.7, ch * 0.55));
                        ctx.closePath();
                        ctx.fillStyle = cg;
                        ctx.fill();
                    }
                }

                let baseH = Math.max(2.0, 3.2 * unit);
                let bg = ctx.createLinearGradient(0, h - baseH, 0, h);
                bg.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.12));
                bg.addColorStop(0.5, Qt.rgba(snow.r, snow.g, snow.b, 0.48));
                bg.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.6));
                ctx.fillStyle = bg;
                ctx.fillRect(0, h - baseH, w, baseH);
            }
        }
    }

    Repeater {
        model: (!decor.continuous && decor.width >= 60) ? Math.max(3, Math.min(12, Math.floor(decor.width / Math.max(40, 75 * decor.u)))) : 0
        delegate: Item {
            id: baseLight
            required property int index
            readonly property int total: Math.max(3, Math.min(12, Math.floor(decor.width / Math.max(40, 75 * decor.u))))
            readonly property var colors: [Festive.red, Festive.gold, Festive.green, Festive.blue]
            readonly property color lightColor: colors[index % colors.length]
            readonly property real dotSize: Math.max(2.0, Math.min(4.0, 2.8 * decor.u))
            property real glow: 1.0

            width: dotSize * 3.0
            height: width
            x: decor.width * ((index + 0.5) / total) - width / 2
            y: decor.height - dotSize * 1.8 - height / 2

            SequentialAnimation on glow {
                running: decor.running && decor.visible
                loops: Animation.Infinite
                PauseAnimation { duration: (baseLight.index * 330) % 1400 }
                NumberAnimation { to: 0.28; duration: 850 + baseLight.index * 85; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 850 + baseLight.index * 85; easing.type: Easing.InOutSine }
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: width
                radius: width / 2
                color: Qt.rgba(baseLight.lightColor.r, baseLight.lightColor.g, baseLight.lightColor.b, 0.28 * baseLight.glow)
            }

            Rectangle {
                anchors.centerIn: parent
                width: baseLight.dotSize
                height: width
                radius: width / 2
                color: Qt.lighter(baseLight.lightColor, 0.78 + 0.45 * baseLight.glow)
            }
        }
    }

    WidgetSnowDrift {
        visible: decor.continuous
        anchors.fill: parent
        u: decor.u
        running: decor.running && decor.continuous
        count: 3
        maxOpacity: 0.28
        minFaceSize: 90
        seed: 561
    }
}
