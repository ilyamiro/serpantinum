import QtQuick
import "../../../"

Item {
    id: root
    anchors.fill: parent
    clip: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 100
    property real minHeight: 100
    property real maxWidth: 800
    property real maxHeight: 800
    property real minAspect: 1.0
    property real maxAspect: 1.0
    property bool isRound: true

    property bool showSeconds: true

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode
    readonly property real faceSize: Math.min(root.width, root.height)

    property real hourAngle: 0
    property real minuteAngle: 0
    property real secondAngle: 0
    property vector4d weights0: Qt.vector4d(0, 0, 0, 0)
    property vector4d weights1: Qt.vector4d(0, 0, 0, 0)
    property vector4d weights2: Qt.vector4d(0, 0, 0, 0)
    property var _scratch: ({ intensity: new Array(12).fill(0), source: new Array(12).fill(0) })

    function tick() {
        let d = new Date();
        let s = d.getSeconds();
        let m = d.getMinutes();
        let ms = d.getMilliseconds();
        let hAng = (d.getHours() % 12) * 30 + m * 0.5 + s * (0.5 / 60);
        let mAng = m * 6 + s * 0.1;
        let sAng = (s + ms / 1000) * 6;
        root.hourAngle = hAng;
        root.minuteAngle = mAng;
        root.secondAngle = sAng;

        let intensity = root._scratch.intensity;
        let source = root._scratch.source;
        let showSec = root.showSeconds;
        for (let k = 0; k < 12; k++) {
            let target = k * 30;
            let iHour = root.beam(hAng, target, 45);
            let iMin = root.beam(mAng, target, 40);
            let iSec = showSec ? root.beam(sAng, target, 32) * 0.85 : 0;
            let val = Math.max(iHour, iMin, iSec);
            let src = (iSec >= iHour && iSec >= iMin) ? 2 : (iMin >= iHour ? 1 : 0);
            intensity[k] = val;
            source[k] = src;
            let idx = (k === 0) ? 11 : (k - 1);
            let del = numbersRepeater.itemAt(idx);
            if (del) {
                if (del.intensity !== val) del.intensity = val;
                if (del.sourceIdx !== src) del.sourceIdx = src;
            }
        }
        root.weights0 = Qt.vector4d(intensity[0], intensity[1], intensity[2], intensity[3]);
        root.weights1 = Qt.vector4d(intensity[4], intensity[5], intensity[6], intensity[7]);
        root.weights2 = Qt.vector4d(intensity[8], intensity[9], intensity[10], intensity[11]);
    }

    function glowColor(sourceIdx) {
        return sourceIdx === 2 ? root.secondHandColor : (sourceIdx === 1 ? root.minuteHandColor : root.hourHandColor);
    }

    Timer {
        interval: root.showSeconds ? 40 : 1000
        running: root.visible && !root.previewMode
        repeat: true
        onTriggered: root.tick()
    }

    onVisibleChanged: {
        if (root.visible) root.tick();
    }

    onShowSecondsChanged: root.tick()

    Component.onCompleted: root.tick()

    function resolveColor(token, fallback) {
        if (typeof ThemeBackend !== "undefined" && ThemeBackend.matugenColors) {
            var val = ThemeBackend.matugenColors[token];
            if (val) {
                if (typeof val === "string") return Qt.color(val);
                if (typeof val === "object") {
                    if (val.hex) return Qt.color(val.hex);
                    if (val.color) return Qt.color(val.color);
                    if (val.default && val.default.hex) return Qt.color(val.default.hex);
                }
            }
        }
        return fallback;
    }

    readonly property color dialColor: resolveColor("primary_container", ThemeBackend.surface0)
    readonly property color hourHandColor: resolveColor("secondary", ThemeBackend.peach)
    readonly property color minuteHandColor: resolveColor("primary", ThemeBackend.mauve)
    readonly property color secondHandColor: resolveColor("tertiary", ThemeBackend.teal)
    readonly property color numberColor: resolveColor("on_primary_container", ThemeBackend.text)

    readonly property real handWidth: root.faceSize * 0.054
    readonly property real secondHandWidth: root.handWidth

    function normDeg(deg) {
        return ((deg % 360) + 360) % 360;
    }

    function angleDiff(a, b) {
        var diff = Math.abs(normDeg(a) - normDeg(b));
        return diff > 180 ? 360 - diff : diff;
    }

    function beam(handAngle, targetAngle, spread) {
        var diff = angleDiff(handAngle, targetAngle);
        if (diff >= spread) return 0;
        var rad = (diff / spread) * (Math.PI / 2);
        var c = Math.cos(rad);
        return c * c;
    }

    Item {
        anchors.fill: parent

        ShaderEffect {
            id: dialCanvas
            anchors.fill: parent
            opacity: root.surfaceOpacity

            property vector2d itemSize: Qt.vector2d(width, height)
            property color fillColor: root.dialColor

            property vector4d weights0: root.weights0
            property vector4d weights1: root.weights1
            property vector4d weights2: root.weights2
            property vector4d params: Qt.vector4d(root.faceSize * 0.435, root.faceSize * 0.042, 0.0, 0.0)

            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/gauges/clock_lumen_dial.frag.qsb"
        }

        Item {
            id: numbersLayer
            anchors.fill: parent

            Repeater {
                id: numbersRepeater
                model: 12

                Item {
                    id: numDelegate
                    required property int index

                    readonly property int hourVal: index + 1
                    readonly property real angleRad: ((hourVal % 12) * 30) * (Math.PI / 180)
                    readonly property real sinA: Math.sin(angleRad)
                    readonly property real cosA: Math.cos(angleRad)

                    property real intensity: 0
                    property int sourceIdx: 0
                    readonly property color activeColor: root.glowColor(sourceIdx)

                    readonly property real rDist: root.faceSize * (0.382 + 0.028 * intensity)

                    width: root.faceSize * 0.11
                    height: width
                    x: (root.width / 2) + rDist * sinA - width / 2
                    y: (root.height / 2) - rDist * cosA - height / 2
                    visible: intensity > 0.001

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width * 0.92
                        height: width
                        radius: width / 2
                        color: numDelegate.activeColor
                        opacity: numDelegate.intensity * 0.24
                        antialiasing: true
                    }

                    Text {
                        anchors.centerIn: parent
                        text: numDelegate.hourVal
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.faceSize * 0.054
                        font.weight: Font.Bold
                        color: numDelegate.intensity > 0.5 ? root.numberColor : numDelegate.activeColor
                        opacity: numDelegate.intensity
                    }
                }
            }
        }

        Item {
            id: hourPivot
            anchors.centerIn: parent
            z: 1
            rotation: root.hourAngle

            Rectangle {
                width: root.handWidth
                height: Math.min(root.width, root.height) * 0.22
                radius: width / 2
                color: root.hourHandColor
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.top
                anchors.bottomMargin: -width / 2
                antialiasing: true
            }
        }

        Item {
            id: minutePivot
            anchors.centerIn: parent
            z: 2
            rotation: root.minuteAngle

            Rectangle {
                width: root.handWidth
                height: Math.min(root.width, root.height) * 0.32
                radius: width / 2
                color: root.minuteHandColor
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.top
                anchors.bottomMargin: -width / 2
                antialiasing: true
            }
        }

        Item {
            id: secondPivot
            visible: root.showSeconds
            anchors.centerIn: parent
            z: 3
            rotation: root.secondAngle

            Rectangle {
                width: root.secondHandWidth
                height: Math.min(root.width, root.height) * 0.38
                radius: width / 2
                color: root.secondHandColor
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.top
                anchors.bottomMargin: -width / 2
                antialiasing: true
            }
        }

        Loader {
            active: Festive.decorations
            anchors.fill: parent
            z: 4
            sourceComponent: Component {
                ClockMaterialLumenChristmasDecor {
                    running: root.christmasRunning
                }
            }
        }
    }
}
