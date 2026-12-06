pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../bar/faces/christmas"

Item {
    id: decorRoot
    anchors.fill: parent
    enabled: false

    property var snakeItem: null
    property rect snakeRect: Qt.rect(0, 0, 0, 0)
    property real unit: 1
    property bool running: false

    readonly property real u: Math.max(0.45, unit)
    readonly property bool hasSnake: snakeRect.width > 1 && snakeRect.height > 1
    readonly property real pad: 12 * u

    property bool hasHead: false
    property real headX: 0
    property real headY: 0
    property real headAngle: 0

    function syncHead() {
        const s = decorRoot.snakeItem;
        if (!s || !s._sim || !s._sim.isInitialized()) {
            decorRoot.hasHead = false;
            return;
        }
        const hv = s._sim.headVector();
        if (!hv || isNaN(hv.x) || isNaN(hv.y) || isNaN(hv.z) || isNaN(hv.w)) {
            decorRoot.hasHead = false;
            return;
        }
        const scale = Math.max(0.01, decorRoot.unit);
        decorRoot.headX = hv.x * scale;
        decorRoot.headY = hv.y * scale;
        decorRoot.headAngle = Math.atan2(hv.w, hv.z) * 180 / Math.PI;
        decorRoot.hasHead = true;
    }

    Component.onCompleted: syncHead()
    onSnakeItemChanged: syncHead()
    onUnitChanged: syncHead()

    property bool _destroyed: false
    Component.onDestruction: _destroyed = true

    Connections {
        target: decorRoot.snakeItem
        ignoreUnknownSignals: true
        function on_SyncedVersionChanged() {
            if (!decorRoot._destroyed) decorRoot.syncHead();
        }
    }

    readonly property var sparkles: [
        { fx: 0.14, fy: 0.22, size: 7.5, kind: 0, period: 1150, delay: 0 },
        { fx: 0.84, fy: 0.18, size: 6.5, kind: 1, period: 1450, delay: 340 },
        { fx: 0.52, fy: 0.48, size: 8.0, kind: 2, period: 1300, delay: 680 },
        { fx: 0.22, fy: 0.82, size: 6.8, kind: 0, period: 1550, delay: 920 },
        { fx: 0.80, fy: 0.78, size: 7.2, kind: 1, period: 1250, delay: 510 }
    ]

    Repeater {
        model: decorRoot.sparkles
        delegate: Item {
            id: spark
            required property var modelData
            required property int index
            visible: decorRoot.hasSnake
            z: 1
            width: Math.max(4, modelData.size * decorRoot.u)
            height: width

            readonly property real rawX: decorRoot.snakeRect.x - decorRoot.pad + (decorRoot.snakeRect.width + decorRoot.pad * 2) * modelData.fx - width / 2
            readonly property real rawY: decorRoot.snakeRect.y - decorRoot.pad + (decorRoot.snakeRect.height + decorRoot.pad * 2) * modelData.fy - height / 2
            x: Math.max(0, Math.min(Math.max(0, decorRoot.width - width), rawX))
            y: Math.max(0, Math.min(Math.max(0, decorRoot.height - height), rawY))

            property real tw: 0.28
            SequentialAnimation on tw {
                running: decorRoot.running && decorRoot.visible && decorRoot.hasSnake
                loops: Animation.Infinite
                PauseAnimation { duration: spark.modelData.delay }
                NumberAnimation { to: 1.0; duration: spark.modelData.period; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.24; duration: spark.modelData.period; easing.type: Easing.InOutSine }
                PauseAnimation { duration: Math.round(spark.modelData.period * 0.5) }
            }

            opacity: 0.72 * (decorRoot.running ? tw : 0.65)
            scale: 0.55 + 0.45 * tw
            rotation: 45 * tw

            readonly property color sparkColor: modelData.kind === 0
                ? Festive.gold
                : (modelData.kind === 1 ? Festive.red : Festive.snow)

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: Math.max(1, parent.width * 0.17)
                radius: height / 2
                color: spark.sparkColor
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(1, parent.width * 0.17)
                height: parent.height
                radius: width / 2
                color: spark.sparkColor
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.34
                height: width
                radius: width / 2
                color: Festive.snow
            }
        }
    }

    Item {
        id: flakeOrbiter
        visible: decorRoot.hasSnake && Math.min(decorRoot.width, decorRoot.height) >= 48
        z: 2
        width: Math.max(6, 10.5 * decorRoot.u)
        height: width
        opacity: 0.56

        property real phase: 0
        NumberAnimation on phase {
            running: decorRoot.running && decorRoot.visible && flakeOrbiter.visible
            from: 0
            to: 1
            duration: 9500
            loops: Animation.Infinite
        }

        readonly property real cx: decorRoot.snakeRect.x + decorRoot.snakeRect.width / 2
        readonly property real cy: decorRoot.snakeRect.y + decorRoot.snakeRect.height / 2
        readonly property real rx: Math.min(decorRoot.snakeRect.width * 0.42 + 8 * decorRoot.u, decorRoot.width * 0.45)
        readonly property real ry: Math.min(decorRoot.snakeRect.height * 0.42 + 8 * decorRoot.u, decorRoot.height * 0.45)

        x: Math.max(0, Math.min(Math.max(0, decorRoot.width - width), cx + Math.cos(phase * Math.PI * 2) * rx - width / 2))
        y: Math.max(0, Math.min(Math.max(0, decorRoot.height - height), cy + Math.sin(phase * Math.PI * 2) * ry - height / 2))

        FestiveSnowflake {
            anchors.fill: parent
            size: parent.width
            rotation: flakeOrbiter.phase * 360
        }
    }

    Canvas {
        id: snakeHat
        visible: decorRoot.hasHead && decorRoot.hasSnake
        z: 5
        enabled: false

        readonly property real uScale: Math.max(0.1, decorRoot.unit)
        readonly property real originX: 28
        readonly property real originY: 19

        width: 46 * uScale
        height: 38 * uScale
        x: decorRoot.headX - originX * uScale
        y: decorRoot.headY - originY * uScale

        transform: Rotation {
            origin.x: snakeHat.originX * snakeHat.uScale
            origin.y: snakeHat.originY * snakeHat.uScale
            angle: decorRoot.headAngle
        }

        property color felt: Festive.red
        property color fluffLight: Festive.snow
        property color fluffShade: Festive.snowShade

        onUScaleChanged: requestPaint()
        onFeltChanged: requestPaint()
        onFluffLightChanged: requestPaint()
        onFluffShadeChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()

        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0) return;

            ctx.scale(uScale, uScale);
            ctx.translate(originX, originY);

            ctx.save();
            ctx.fillStyle = Qt.rgba(0, 0, 0, 0.24);
            ctx.beginPath();
            ctx.moveTo(4.0, -9.2);
            ctx.bezierCurveTo(-3.5, -9.6, -12.5, -2.2, -18.5, 6.8);
            ctx.bezierCurveTo(-11.0, 11.2, -1.0, 10.6, 5.2, 9.4);
            ctx.bezierCurveTo(9.8, 6.4, 9.8, -6.2, 4.0, -9.2);
            ctx.closePath();
            ctx.fill();
            ctx.restore();

            let coneGrad = ctx.createLinearGradient(6, -9, -15, 9);
            coneGrad.addColorStop(0, Qt.lighter(felt, 1.24));
            coneGrad.addColorStop(0.55, felt);
            coneGrad.addColorStop(1, Qt.darker(felt, 1.48));

            ctx.beginPath();
            ctx.moveTo(5.6, -8.8);
            ctx.bezierCurveTo(-2.5, -9.2, -11.5, -2.5, -17.6, 6.2);
            ctx.bezierCurveTo(-9.4, 10.2, -0.6, 9.6, 5.6, 8.8);
            ctx.bezierCurveTo(8.2, 4.5, 8.2, -4.5, 5.6, -8.8);
            ctx.closePath();
            ctx.fillStyle = coneGrad;
            ctx.fill();
            ctx.strokeStyle = Qt.darker(felt, 1.85);
            ctx.lineWidth = 0.65;
            ctx.stroke();

            ctx.beginPath();
            ctx.moveTo(3.8, -5.2);
            ctx.bezierCurveTo(-2.2, -4.6, -8.8, -0.8, -14.2, 4.2);
            ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.25);
            ctx.lineWidth = 1.25;
            ctx.lineCap = "round";
            ctx.stroke();

            function puff(px, py, rad) {
                let g = ctx.createRadialGradient(px + rad * 0.22, py - rad * 0.28, rad * 0.1, px, py, rad);
                g.addColorStop(0, fluffLight);
                g.addColorStop(1, fluffShade);
                ctx.beginPath();
                ctx.arc(px, py, rad, 0, Math.PI * 2);
                ctx.fillStyle = g;
                ctx.fill();
                ctx.strokeStyle = Qt.rgba(0, 0, 0, 0.14);
                ctx.lineWidth = 0.45;
                ctx.stroke();
            }

            let brim = [
                [4.2, -8.6, 2.9],
                [6.0, -5.6, 3.2],
                [7.1, -2.0, 3.3],
                [7.1, 2.0, 3.3],
                [6.0, 5.6, 3.2],
                [4.2, 8.6, 2.9]
            ];
            for (let i = 0; i < brim.length; i++)
                puff(brim[i][0], brim[i][1], brim[i][2]);

            puff(-18.2, 6.6, 4.1);
            puff(-17.4, 5.6, 2.3);
        }
    }
}
