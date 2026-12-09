pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: decorRoot
    anchors.fill: parent
    enabled: false

    property bool running: false
    property real cardRadius: Scaler.s(ThemeBackend.clampedBorderRadius)
    property bool compact: false
    property string mode: "card"
    property int seed: 101

    readonly property real u: Math.max(0.5, Math.min(width, height) / 130)

    WidgetSnowCap {
        u: decorRoot.u
        radius: decorRoot.cardRadius
        seed: decorRoot.seed
        showIcicles: !decorRoot.compact && decorRoot.width >= 105 && decorRoot.height >= 72
        thickness: decorRoot.compact ? 0.8 : 0.95
        showBottomDrift: decorRoot.mode === "graph"
        driftScale: 0.7
    }

    Loader {
        active: decorRoot.mode === "card" && decorRoot.width >= 80 && decorRoot.height >= 56
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.min(parent.height, Math.ceil(Math.max(4, 2.5 * decorRoot.u + 2)))
        sourceComponent: Canvas {
            id: bottomTrimCanvas
            anchors.fill: parent
            property color colA: Festive.red
            property color colB: Festive.cream
            property real rad: decorRoot.cardRadius
            property real unit: decorRoot.u
            property real fullH: decorRoot.height

            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onFullHChanged: requestPaint()
            onColAChanged: requestPaint()
            onColBChanged: requestPaint()
            onRadChanged: requestPaint()
            onUnitChanged: requestPaint()

            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let w = width, h = height, fh = fullH;
                if (w <= 2 || h <= 2 || fh <= 2) return;
                let r = Math.max(0, Math.min(rad, Math.min(w, fh) / 2));
                let barH = Math.max(2, 2.5 * unit);
                let yOff = fh - h;

                ctx.save();
                ctx.translate(0, -yOff);
                ctx.beginPath();
                ctx.roundedRect(0, 0, w, fh, r, r);
                ctx.clip();

                ctx.fillStyle = Qt.rgba(colB.r, colB.g, colB.b, 0.36);
                ctx.fillRect(0, fh - barH, w, barH);

                let step = Math.max(7, 10 * unit);
                ctx.fillStyle = Qt.rgba(colA.r, colA.g, colA.b, 0.38);
                for (let sx = -barH; sx < w + step; sx += step) {
                    ctx.beginPath();
                    ctx.moveTo(sx, fh);
                    ctx.lineTo(sx + step * 0.45, fh);
                    ctx.lineTo(sx + step * 0.45 + barH, fh - barH);
                    ctx.lineTo(sx + barH, fh - barH);
                    ctx.closePath();
                    ctx.fill();
                }

                ctx.restore();
            }
        }
    }

    Loader {
        active: decorRoot.mode === "graph" && decorRoot.width >= 95 && decorRoot.height >= 64
        anchors.fill: parent
        sourceComponent: WidgetTwinkleStars {
            u: decorRoot.u * 0.85
            running: decorRoot.running && decorRoot.visible
            seed: decorRoot.seed + 37
            maxOpacity: 0.55
            customPoints: [
                { fx: 0.22, fy: 0.28, size: 5.2, gold: true },
                { fx: 0.52, fy: 0.20, size: 4.4, gold: false },
                { fx: 0.76, fy: 0.30, size: 5.0, gold: true }
            ]
        }
    }

    FestiveHolly {
        id: cornerHolly
        visible: decorRoot.width >= 90 && decorRoot.height >= 64
        u: decorRoot.u * (decorRoot.compact ? 0.52 : 0.65)
        mirrored: I18n.rtl
        leafColor: Festive.green
        berryColor: Festive.red
        x: {
            let pad = Math.max(2, decorRoot.cardRadius * 0.25);
            return I18n.rtl ? pad : Math.max(0, decorRoot.width - width - pad);
        }
        y: Math.max(2, 3.2 * decorRoot.u)
        rotation: I18n.rtl ? -10 : 10
    }
}
