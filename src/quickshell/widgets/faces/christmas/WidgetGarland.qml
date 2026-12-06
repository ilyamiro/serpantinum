pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../bar/faces/christmas"

Item {
    id: garland
    enabled: false

    property real u: 1
    property bool running: false
    property real inset: 16 * u
    property real hookY: 3.0 * u
    property real sag: 4.5 * u
    property int swags: Math.max(1, Math.min(4, Math.round(span / Math.max(1, 125 * u))))
    property int bulbsPerSwag: 3
    property int seed: 211
    property bool showBows: true
    property real bulbScale: 0.72

    readonly property real safeU: Math.max(0.45, u)
    readonly property real span: Math.max(0, width - 2 * inset)
    readonly property bool activeStrand: span >= 26 * safeU
    readonly property int effectiveSwags: activeStrand ? Math.max(1, swags) : 0

    height: hookY + sag + 11 * safeU

    function pointAt(i, t) {
        let s = span / Math.max(1, effectiveSwags);
        return {
            x: inset + s * (i + t),
            y: hookY + sag * 4 * t * (1 - t),
            a: Math.atan2(sag * 4 * (1 - 2 * t), Math.max(1, s))
        };
    }

    readonly property var bulbList: {
        let out = [];
        if (!activeStrand || effectiveSwags <= 0) return out;
        let colors = [Festive.red, Festive.gold, Festive.green, Festive.blue];
        let r = Festive.rng(seed + 7);
        let swagW = span / effectiveSwags;
        let per = Math.min(bulbsPerSwag, Math.max(1, Math.floor(swagW / (22 * safeU))));
        let ts = per >= 3 ? [0.22, 0.5, 0.78] : (per === 2 ? [0.32, 0.68] : [0.5]);
        let k = 0;
        for (let i = 0; i < effectiveSwags; i++) {
            for (let j = 0; j < ts.length; j++) {
                let p = pointAt(i, ts[j]);
                out.push({
                    x: p.x,
                    y: p.y,
                    c: colors[k % colors.length],
                    period: 850 + Math.floor(r() * 1350),
                    tilt: (r() - 0.5) * 18
                });
                k++;
            }
        }
        return out;
    }

    Canvas {
        id: strandCanvas
        anchors.fill: parent
        visible: garland.activeStrand
        property color pine: Festive.green
        property color bow: Festive.red
        property int swagCount: garland.effectiveSwags
        property real unit: garland.safeU
        property real spanVal: garland.span
        property real sagVal: garland.sag
        property real hookVal: garland.hookY
        property bool bows: garland.showBows

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPineChanged: requestPaint()
        onBowChanged: requestPaint()
        onSwagCountChanged: requestPaint()
        onUnitChanged: requestPaint()
        onSpanValChanged: requestPaint()
        onSagValChanged: requestPaint()
        onHookValChanged: requestPaint()
        onBowsChanged: requestPaint()

        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || !visible || swagCount <= 0) return;
            let u = unit;
            let r = Festive.rng(garland.seed + 19);
            let dark = Qt.darker(pine, 1.7);
            let mid = pine;
            let light = Qt.lighter(pine, 1.35);
            let needle = 2.6 * u;
            ctx.lineCap = "round";

            let swagW = spanVal / swagCount;
            for (let i = 0; i < swagCount; i++) {
                ctx.beginPath();
                for (let t = 0; t <= 1.0001; t += 0.04) {
                    let p = garland.pointAt(i, t);
                    if (t === 0) ctx.moveTo(p.x, p.y);
                    else ctx.lineTo(p.x, p.y);
                }
                ctx.strokeStyle = dark;
                ctx.lineWidth = Math.max(1.0, 1.8 * u);
                ctx.stroke();

                let n = Math.max(4, Math.ceil(swagW / (2.0 * u)));
                let segs = [[], [], []];
                for (let k = 0; k <= n; k++) {
                    let p = garland.pointAt(i, k / n);
                    let side = (k % 2 === 0) ? 1 : -1;
                    let ang = p.a + side * (0.9 + r() * 0.5) + (r() < 0.5 ? Math.PI : 0);
                    let len = needle * (0.68 + r() * 0.45);
                    segs[k % 3].push(p.x, p.y, p.x + Math.cos(ang) * len, p.y + Math.sin(ang) * len);
                }
                let cols = [light, mid, dark];
                ctx.lineWidth = Math.max(0.65, 0.72 * u);
                for (let c = 0; c < 3; c++) {
                    let s = segs[c];
                    ctx.strokeStyle = cols[c];
                    ctx.beginPath();
                    for (let j = 0; j < s.length; j += 4) {
                        ctx.moveTo(s[j], s[j + 1]);
                        ctx.lineTo(s[j + 2], s[j + 3]);
                    }
                    ctx.stroke();
                }
            }

            if (bows && swagCount >= 2) {
                for (let i = 1; i < swagCount; i++) {
                    let p = garland.pointAt(i, 0);
                    ctx.save();
                    ctx.translate(p.x, p.y);
                    ctx.scale(u * 0.72, u * 0.72);
                    ctx.fillStyle = Qt.darker(bow, 1.25);
                    ctx.beginPath();
                    ctx.moveTo(-0.5, 0.5); ctx.lineTo(-2.6, 5.4); ctx.lineTo(-1.3, 4.8); ctx.lineTo(-0.5, 5.9); ctx.lineTo(0, 1);
                    ctx.moveTo(0.5, 0.5); ctx.lineTo(2.6, 5.4); ctx.lineTo(1.3, 4.8); ctx.lineTo(0.5, 5.9); ctx.lineTo(0, 1);
                    ctx.fill();
                    ctx.fillStyle = bow;
                    ctx.beginPath();
                    ctx.moveTo(0, 0); ctx.bezierCurveTo(-1.8, -3.0, -4.8, -2.2, -4.0, 0.4); ctx.bezierCurveTo(-3.5, 2.0, -1.3, 1.2, 0, 0);
                    ctx.moveTo(0, 0); ctx.bezierCurveTo(1.8, -3.0, 4.8, -2.2, 4.0, 0.4); ctx.bezierCurveTo(3.5, 2.0, 1.3, 1.2, 0, 0);
                    ctx.fill();
                    ctx.strokeStyle = Qt.darker(bow, 1.6);
                    ctx.lineWidth = 0.48;
                    ctx.stroke();
                    ctx.beginPath();
                    ctx.arc(0, 0, 1.15, 0, Math.PI * 2);
                    ctx.fillStyle = Qt.lighter(bow, 1.15);
                    ctx.fill();
                    ctx.restore();
                }
            }
        }
    }

    Repeater {
        model: garland.bulbList.length
        delegate: FestiveBulb {
            required property int index
            readonly property var entry: index < garland.bulbList.length ? garland.bulbList[index] : null
            u: garland.safeU * garland.bulbScale
            x: entry ? (entry.x - width / 2) : 0
            y: entry ? (entry.y + 0.35 * garland.safeU) : 0
            rotation: entry ? entry.tilt : 0
            transformOrigin: Item.Top
            bulbColor: entry ? entry.c : Festive.red
            period: entry ? entry.period : 1500
            running: garland.running && garland.visible
        }
    }
}
