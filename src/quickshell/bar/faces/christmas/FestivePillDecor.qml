import QtQuick
import "../../../"
import "../../../reusables"

Item {
    id: decor

    property real u: 1
    property real radius: 8
    property bool compact: false
    property bool hovered: false
    property bool active: false
    property bool running: true
    property bool mirrored: false
    property bool ringAlways: false
    property real activeRing: 0.6
    property bool showHolly: true
    property bool showSparkle: true
    property bool showGarland: true
    property bool showHat: true
    property real idleRing: 0.35
    property int seed: 1
    property color bulbColor: Festive.red
    property int bulbPeriod: 1300

    readonly property real capH: u * (compact ? 2.6 : 3.2)
    readonly property real bulbU: u * (compact ? 0.62 : 0.75)
    readonly property real corner: Math.min(radius, width / 2, height / 2)
    readonly property real bulbX: mirrored ? corner * 0.6 + u : width - corner * 0.6 - u - 5 * bulbU
    readonly property bool roomForHolly: showHolly && !compact && width >= u * 44 && height >= u * 28
    readonly property real ringTarget: hovered ? 1.0 : (ringAlways ? 1.0 : (active ? Math.max(activeRing, idleRing) : idleRing))
    readonly property real garlandY: height - u * (compact ? 2.4 : 2.8)
    readonly property real garlandInset: corner * 0.55 + u

    enabled: false

    Canvas {
        id: ring
        anchors.fill: parent
        opacity: decor.ringTarget
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: decor
            function onRadiusChanged() { ring.requestPaint(); }
            function onUChanged() { ring.requestPaint(); }
        }
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0) return;
            let lw = Math.max(1, decor.u * 1.1);
            let r = Math.max(0, decor.radius - lw / 2);
            let x = lw / 2, y = lw / 2, w = width - lw, h = height - lw;
            ctx.lineWidth = lw;
            ctx.beginPath();
            ctx.roundedRect(x, y, w, h, r, r);
            ctx.strokeStyle = Festive.cream;
            ctx.stroke();
            let d = Math.max(2, decor.u * 2.6);
            ctx.setLineDash([d, d]);
            ctx.lineDashOffset = 0;
            ctx.beginPath();
            ctx.roundedRect(x, y, w, h, r, r);
            ctx.strokeStyle = Festive.red;
            ctx.stroke();
        }
    }

    Canvas {
        id: cap
        x: 0
        y: 0
        width: decor.width
        height: decor.capH + decor.u * 5
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: decor
            function onRadiusChanged() { cap.requestPaint(); }
            function onUChanged() { cap.requestPaint(); }
            function onCompactChanged() { cap.requestPaint(); }
            function onMirroredChanged() { cap.requestPaint(); }
        }
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width;
            if (w <= 0) return;
            let u = decor.u, capH = decor.capH, r = decor.corner;
            function edge(x) {
                if (x < r) return r - Math.sqrt(Math.max(0, r * r - (r - x) * (r - x)));
                if (x > w - r) return r - Math.sqrt(Math.max(0, r * r - (x - (w - r)) * (x - (w - r))));
                return 0;
            }
            let rnd = Festive.rng(decor.seed * 7 + 3);
            let ph = rnd() * 3;
            let lump = 3.6 * u;
            function bottom(x) {
                return edge(x) + capH * (0.55 + 0.45 * Math.abs(Math.sin(Math.PI * (x + ph * u) / lump)));
            }
            let x0 = r * 0.3, x1 = w - r * 0.3;
            ctx.beginPath();
            ctx.moveTo(x0, edge(x0));
            for (let x = x0; x <= x1; x += 1) ctx.lineTo(x, edge(x));
            ctx.lineTo(x1, edge(x1));
            ctx.lineTo(x1, bottom(x1));
            for (let x = x1; x >= x0; x -= 1) ctx.lineTo(x, bottom(x));
            ctx.closePath();
            let g = ctx.createLinearGradient(0, 0, 0, capH * 1.4);
            g.addColorStop(0, Festive.snow);
            g.addColorStop(1, Festive.snowShade);
            ctx.fillStyle = g;
            ctx.fill();
            let n = Math.max(1, Math.min(5, Math.round(w / (13 * u))));
            let span = (x1 - x0) - 8 * u;
            let bulbCx = decor.bulbX + 2.5 * decor.bulbU;
            let strokeCol = Qt.darker(Festive.snowShade, 1.3);
            for (let i = 0; i < n; i++) {
                let xc = x0 + 4 * u + span * ((i + 0.25 + rnd() * 0.5) / n);
                if (Math.abs(xc - bulbCx) < 3.2 * u) continue;
                let len = (2.2 + rnd() * 2.2) * u;
                let hw = (0.9 + rnd() * 0.5) * u;
                let by = bottom(xc) - 0.6 * u;
                ctx.beginPath();
                ctx.moveTo(xc - hw, by);
                ctx.lineTo(xc + hw, by);
                ctx.lineTo(xc + hw * 0.1, by + len + 0.6 * u);
                ctx.closePath();
                let ig = ctx.createLinearGradient(0, by, 0, by + len);
                ig.addColorStop(0, Festive.snowShade);
                ig.addColorStop(1, Qt.rgba(0.78, 0.9, 1.0, 0.95));
                ctx.fillStyle = ig;
                ctx.fill();
            }
            ctx.lineWidth = Math.max(0.6, 0.5 * u);
            ctx.strokeStyle = Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, 0.55);
            ctx.beginPath();
            ctx.moveTo(x0, bottom(x0));
            for (let x = x0; x <= x1; x += 1) ctx.lineTo(x, bottom(x));
            ctx.stroke();
        }
    }

    FestiveBulb {
        x: decor.bulbX
        y: decor.u * 0.2
        u: decor.bulbU
        bulbColor: decor.bulbColor
        period: decor.bulbPeriod
        running: decor.running && decor.visible
    }

    Loader {
        active: decor.roomForHolly
        sourceComponent: Component {
            FestiveHolly {
                u: decor.u * 0.36
                mirrored: !decor.mirrored
                leafColor: Festive.green
                berryColor: Festive.red
                x: decor.mirrored ? decor.width - width - decor.corner * 0.3 - decor.u : decor.corner * 0.3 + decor.u
                y: decor.height - height - decor.u * 0.4
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: decor.showGarland
        sourceComponent: Component {
            Canvas {
                id: garland
                anchors.fill: parent
                property color pine: Festive.green
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPineChanged: requestPaint()
                Connections {
                    target: decor
                    function onUChanged() { garland.requestPaint(); }
                    function onRadiusChanged() { garland.requestPaint(); }
                    function onCompactChanged() { garland.requestPaint(); }
                }
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();
                    let w = width;
                    if (w <= 0) return;
                    let u = decor.u, gy = decor.garlandY, x0 = decor.garlandInset, x1 = w - decor.garlandInset;
                    if (x1 - x0 < u * 6) return;
                    let rnd = Festive.rng(decor.seed * 13 + 5);
                    let sag = u * 0.9;
                    function yAt(x) { let t = (x - x0) / (x1 - x0); return gy - sag + sag * 4 * t * (1 - t) * 0.5; }
                    ctx.lineCap = "round";
                    ctx.strokeStyle = Qt.darker(pine, 1.8);
                    ctx.lineWidth = Math.max(1, u * 1.1);
                    ctx.beginPath();
                    ctx.moveTo(x0, yAt(x0));
                    for (let x = x0; x <= x1; x += 1) ctx.lineTo(x, yAt(x));
                    ctx.stroke();
                    let light = Qt.lighter(pine, 1.35), dark = Qt.darker(pine, 1.4);
                    let n = Math.ceil((x1 - x0) / Math.max(1, u * 0.9));
                    ctx.lineWidth = Math.max(0.7, u * 0.6);
                    for (let k = 0; k <= n; k++) {
                        let x = x0 + (x1 - x0) * k / n;
                        let y = yAt(x);
                        let side = k % 2 === 0 ? 1 : -1;
                        let ang = side * (0.7 + rnd() * 0.6) + (rnd() < 0.5 ? Math.PI : 0);
                        let len = u * (1.3 + rnd() * 0.7);
                        ctx.strokeStyle = k % 3 === 0 ? light : (k % 3 === 1 ? pine : dark);
                        ctx.beginPath();
                        ctx.moveTo(x, y);
                        ctx.lineTo(x + Math.cos(ang) * len, y + Math.sin(ang) * len);
                        ctx.stroke();
                    }
                }
            }
        }
    }

    FestiveTimeline {
        id: twinkleTimeline
        running: decor.running && decor.visible && decor.showGarland
    }

    Repeater {
        model: decor.showGarland ? Math.max(2, Math.min(5, Math.floor((decor.width - 2 * decor.garlandInset) / (decor.u * 9)))) : 0

        Item {
            id: twinkle
            required property int index
            readonly property int count: Math.max(2, Math.min(5, Math.floor((decor.width - 2 * decor.garlandInset) / (decor.u * 9))))
            readonly property var palette: [Festive.red, Festive.gold, Festive.blue, Festive.green, Festive.red]
            readonly property color lightColor: palette[(index + decor.seed) % palette.length]
            readonly property real span: decor.width - 2 * decor.garlandInset
            readonly property real t: (index + 0.5) / count
            readonly property real dot: Math.max(2, decor.u * (decor.compact ? 1.7 : 2))
            readonly property real glow: Festive.sequence(twinkleTimeline.elapsed * 1000, 1, [
                [null, (twinkle.index * 530 + decor.seed * 170) % 1400],
                [0.3, 900 + twinkle.index * 170, 1],
                [1, 900 + twinkle.index * 170, 1]
            ])
            width: dot * 3
            height: width
            x: decor.garlandInset + span * t - width / 2
            y: decor.garlandY - decor.u * 0.9 + decor.u * 0.9 * 4 * t * (1 - t) * 0.5 - height / 2 + dot * 0.35

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: width
                radius: width / 2
                color: Qt.alpha(twinkle.lightColor, 0.28)
                opacity: twinkle.glow
            }

            Rectangle {
                anchors.centerIn: parent
                width: twinkle.dot
                height: width
                radius: width / 2
                color: Qt.lighter(twinkle.lightColor, 0.75)

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: Qt.lighter(twinkle.lightColor, 1.2)
                    opacity: twinkle.glow
                }

                Rectangle {
                    x: parent.width * 0.2
                    y: parent.height * 0.15
                    width: parent.width * 0.4
                    height: width
                    radius: width / 2
                    color: "white"
                    opacity: 0.3 + 0.45 * twinkle.glow
                }
            }
        }
    }

    Loader {
        active: decor.showHat && decor.width >= decor.u * 24
        sourceComponent: Component {
            SantaHat {
                u: decor.u * (decor.compact ? 0.3 : 0.34)
                swaying: decor.running && decor.visible
                baseRotation: decor.mirrored ? 18 : -18
                x: decor.mirrored ? decor.width - width * 0.72 - decor.corner * 0.15 : -width * 0.28 + decor.corner * 0.15
                y: -height * 0.5
            }
        }
    }

    Loader {
        active: decor.showSparkle && !decor.showGarland && decor.width >= decor.u * 28
        sourceComponent: Component {
            Item {
                id: spark
                readonly property real tw: Festive.sequence(sparkTimeline.elapsed * 1000, 0, [
                    [null, 2200 + (decor.seed * 397) % 1900],
                    [1, 420, 1],
                    [0, 560, 1]
                ])
                width: 5 * decor.u
                height: width
                x: decor.mirrored ? decor.corner * 0.5 + decor.u : decor.width - width - decor.corner * 0.5 - decor.u
                y: decor.height - height - decor.u * 1.2
                opacity: decor.running ? tw : 0
                scale: 0.55 + 0.5 * tw
                rotation: tw * 50

                FestiveTimeline {
                    id: sparkTimeline
                    running: decor.running && spark.visible && decor.visible
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: Math.max(1, decor.u * 0.9)
                    radius: height / 2
                    color: Festive.gold
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.max(1, decor.u * 0.9)
                    height: parent.height
                    radius: width / 2
                    color: Festive.gold
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.4
                    height: width
                    radius: width / 2
                    color: Festive.snow
                }
            }
        }
    }
}
