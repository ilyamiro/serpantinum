import QtQuick
import "../../"

Item {
    id: decor
    required property var card
    anchors.fill: parent

    readonly property color primary: card.accentColor
    readonly property color splat: Qt.hsva(primary.hsvHue, Math.min(1, primary.hsvSaturation * 1.5 + 0.35), 0.78, 1)
    readonly property real iconCx: (I18n.rtl ? width - card.s(10) - card.s(40) : card.s(10)) + card.s(20)
    readonly property real iconCy: card.contentTopPad + card.s(20)

    function trace(ctx, cx, cy, r, radiusAt) {
        let n = 144;
        ctx.beginPath();
        for (let i = 0; i <= n; i++) {
            let t = i / n * Math.PI * 2;
            let rr = r * radiusAt(t);
            let x = cx + Math.cos(t) * rr, y = cy + Math.sin(t) * rr;
            if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
        }
        ctx.closePath();
    }

    Canvas {
        id: shapes
        anchors.fill: parent
        property color splatColor: decor.splat
        property color blobColor: decor.primary
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onSplatColorChanged: requestPaint()
        onBlobColorChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height, u = decor.card.s(1);
            if (w <= 0 || h <= 0) return;
            let mx = I18n.rtl ? (x => w - x) : (x => x);

            ctx.fillStyle = splatColor;
            decor.trace(ctx, mx(w - 2 * u), -8 * u, 27 * u, t => 1 + 0.2 * Math.sin(3 * t + 0.6) + 0.12 * Math.sin(5 * t + 2.1) + 0.06 * Math.sin(9 * t));
            ctx.fill();
            ctx.beginPath();
            ctx.arc(mx(w - 38 * u), 6 * u, 3.6 * u, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.arc(mx(w - 9 * u), 29 * u, 2.4 * u, 0, Math.PI * 2);
            ctx.fill();

            ctx.fillStyle = Qt.rgba(blobColor.r, blobColor.g, blobColor.b, 0.32);
            decor.trace(ctx, mx(w - 70 * u), h + 5 * u, 14 * u, t => 1 + 0.24 * Math.cos(3 * t + 0.5));
            ctx.fill();
        }
    }

    Canvas {
        id: cog
        readonly property real u: decor.card.s(1)
        width: 22 * u
        height: width
        x: I18n.rtl ? decor.card.s(14) : decor.width - width - decor.card.s(14)
        y: Math.max(decor.card.s(36), decor.height - height - decor.card.s(8))
        property color tone: Qt.tint(Qt.lighter(ThemeBackend.surface2, 1.25), Qt.rgba(decor.primary.r, decor.primary.g, decor.primary.b, 0.22))
        onToneChanged: requestPaint()
        onWidthChanged: requestPaint()
        onAvailableChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            ctx.fillStyle = tone;
            decor.trace(ctx, width / 2, height / 2, width * 0.42, t => 1 + 0.13 * Math.cos(9 * t));
            ctx.fill();
        }
        RotationAnimation on rotation {
            running: decor.card.decorActive && decor.card.isHovered
            from: cog.rotation
            to: cog.rotation + 360
            duration: 9000
            loops: Animation.Infinite
        }
    }

    Loader {
        active: decor.card.showIcon && decor.card.materialIconFrame !== false
        sourceComponent: Item {
            id: iconFrame
            readonly property real cookieRadius: decor.card.s(22.5)
            readonly property real strokeWidth: decor.card.s(1.8)
            readonly property vector4d cookie: Qt.vector4d(10, 0.055, 1, 1)
            width: cookieRadius / 0.72 * 2
            height: width
            x: decor.iconCx - width / 2
            y: decor.iconCy - height / 2

            ShaderEffect {
                anchors.fill: parent
                property vector2d itemSize: Qt.vector2d(width, height)
                property color accentColor: Qt.lighter(decor.primary, 1.1)
                property vector4d cfg1: iconFrame.cookie
                property vector4d cfg2: iconFrame.cookie
                property vector4d params: Qt.vector4d(0, 0, 0, 0)
                fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/loader_blob.frag.qsb"
            }

            ShaderEffect {
                anchors.centerIn: parent
                anchors.alignWhenCentered: false
                width: (iconFrame.cookieRadius - iconFrame.strokeWidth) / 0.72 * 2
                height: width
                property vector2d itemSize: Qt.vector2d(width, height)
                property color accentColor: Qt.tint(ThemeBackend.surface2, Qt.rgba(decor.primary.r, decor.primary.g, decor.primary.b, 0.14))
                property vector4d cfg1: iconFrame.cookie
                property vector4d cfg2: iconFrame.cookie
                property vector4d params: Qt.vector4d(0, 0, 0, 0)
                fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/loader_blob.frag.qsb"
            }
        }
    }
}
