import QtQuick
import "../../../reusables"
import "../../../"
import "../christmas"

Item {
    id: face
    property var widget: null

    readonly property bool isVertical: widget ? widget.orientation === "vertical" : false
    readonly property bool isCompact: widget ? Boolean(widget.isCompact) : false
    readonly property bool showDate: widget ? Boolean(widget.showDate) : true

    readonly property real px: widget ? widget.s(10) / 10 : 1
    readonly property real k: isCompact ? 0.86 : 1

    readonly property string hours: (widget && widget.hourStr !== undefined && widget.hourStr !== "") ? String(widget.hourStr) : "14"
    readonly property string minutes: (widget && widget.minuteStr !== undefined) ? String(widget.minuteStr) : ""
    readonly property string seconds: (widget && widget.secondStr !== undefined) ? String(widget.secondStr) : ""
    readonly property string ampm: (widget && widget.ampmStr !== undefined) ? String(widget.ampmStr) : ""
    readonly property string dayStr: (widget && widget.dayStr !== undefined) ? String(widget.dayStr) : "18"
    readonly property string monthStr: (widget && widget.monthStr !== undefined) ? String(widget.monthStr) : "Dec"
    readonly property string dateStr: (widget && widget.dateStr !== undefined) ? String(widget.dateStr) : ""
    readonly property bool hasMinutes: minutes !== ""
    readonly property bool hasSeconds: seconds !== ""
    readonly property bool hasAmPm: ampm !== ""

    readonly property bool animate: {
        if (!widget || !face.visible) return false;
        if (widget.moduleActive === false) return false;
        let bw = widget.barWindow;
        return !bw || bw.isStartupReady === undefined || Boolean(bw.isStartupReady);
    }

    property real pulse: 1
    SequentialAnimation on pulse {
        running: face.animate
        loops: Animation.Infinite
        NumberAnimation { to: 0; duration: 900; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
    }

    readonly property color inkColor: ThemeBackend.text
    readonly property color mutedColor: ThemeBackend.subtext0

    readonly property real hatU: px * 0.4 * k
    readonly property real hollyU: px * 0.44 * k
    readonly property real bulbU: px * 0.8 * k

    implicitWidth: bodyLoader.item ? bodyLoader.item.implicitWidth : 0
    implicitHeight: bodyLoader.item ? bodyLoader.item.implicitHeight : 0

    Loader {
        id: bodyLoader
        anchors.centerIn: parent
        sourceComponent: face.isVertical ? sideBody : topBody
    }

    component Colon: Item {
        id: colon
        property real fontPx: 15
        property bool flat: false
        readonly property real dot: Math.max(2, face.px * 3.2 * face.k)
        width: flat ? fontPx * 0.9 : dot + face.px * 1.2
        height: flat ? dot : fontPx * 1.15

        Rectangle {
            width: colon.dot
            height: width
            radius: width / 2
            color: Festive.red
            opacity: face.animate ? 0.4 + 0.6 * face.pulse : 1
            x: colon.flat ? colon.width / 2 - colon.dot * 1.35 : (colon.width - width) / 2
            y: colon.flat ? 0 : colon.height * 0.54 - colon.fontPx * 0.2 - height / 2
        }

        Rectangle {
            width: colon.dot
            height: width
            radius: width / 2
            color: Festive.green
            opacity: face.animate ? 0.4 + 0.6 * (1 - face.pulse) : 1
            x: colon.flat ? colon.width / 2 + colon.dot * 0.35 : (colon.width - width) / 2
            y: colon.flat ? 0 : colon.height * 0.54 + colon.fontPx * 0.2 - height / 2
        }
    }

    component Flake: Canvas {
        id: flk
        property real size: face.px * 5
        property real drift: 0
        width: size
        height: size
        onSizeChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let c = width / 2;
            ctx.lineCap = "round";
            for (let pass = 0; pass < 2; pass++) {
                ctx.lineWidth = pass === 0 ? Math.max(1.6, width * 0.22) : Math.max(0.8, width * 0.11);
                ctx.strokeStyle = pass === 0 ? Qt.rgba(0.55, 0.65, 0.8, 0.55) : "#fbfdff";
                for (let i = 0; i < 6; i++) {
                    let ang = i * Math.PI / 3;
                    let ca = Math.cos(ang), sa = Math.sin(ang);
                    ctx.beginPath();
                    ctx.moveTo(c, c);
                    ctx.lineTo(c + ca * (c - 0.5), c + sa * (c - 0.5));
                    let mx = c + ca * c * 0.58, my = c + sa * c * 0.58;
                    for (let s = -1; s <= 1; s += 2) {
                        let ba = ang + s * 0.8;
                        ctx.moveTo(mx, my);
                        ctx.lineTo(mx + Math.cos(ba) * c * 0.38, my + Math.sin(ba) * c * 0.38);
                    }
                    ctx.stroke();
                }
            }
        }
    }

    component Snowfall: Item {
        id: snow
        property var lanes: [0.15, 0.7, 0.4]
        clip: true
        Repeater {
            model: 3
            Item {
                id: fall
                required property int index
                width: face.px * (4.2 + index * 0.6)
                height: width
                x: snow.width * snow.lanes[index] - width / 2
                y: -height
                opacity: 0.95

                property real sway: 0
                SequentialAnimation on sway {
                    running: face.animate && snow.height > 0
                    loops: Animation.Infinite
                    NumberAnimation { to: 1; duration: 1500 + fall.index * 300; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -1; duration: 1500 + fall.index * 300; easing.type: Easing.InOutSine }
                }

                SequentialAnimation on y {
                    running: face.animate && snow.height > 0
                    loops: Animation.Infinite
                    PauseAnimation { duration: fall.index * 1700 }
                    NumberAnimation { from: -fall.height; to: snow.height; duration: 5200 + fall.index * 900 }
                }

                Flake {
                    size: parent.width
                    x: fall.sway * face.px * 1.5
                    RotationAnimation on rotation {
                        running: face.animate && snow.height > 0
                        loops: Animation.Infinite
                        from: 0
                        to: 360
                        duration: 9000 + fall.index * 2500
                    }
                }
            }
        }
    }

    component Drift: Canvas {
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            ctx.beginPath();
            ctx.moveTo(0, h);
            let n = Math.max(3, Math.round(w / (h * 3)));
            let step = w / n;
            for (let i = 0; i < n; i++) {
                let peak = h * (i % 2 === 0 ? 0.15 : 0.45);
                ctx.quadraticCurveTo(i * step + step * 0.5, peak - h * 0.25, (i + 1) * step, h * 0.72);
            }
            ctx.lineTo(w, h);
            ctx.closePath();
            let g = ctx.createLinearGradient(0, 0, 0, h);
            g.addColorStop(0, "#fbfdff");
            g.addColorStop(1, "#c9d8ee");
            ctx.fillStyle = g;
            ctx.fill();
        }
    }

    component Garland: Item {
        id: garland
        property real startX: 0
        readonly property real sag: face.px * 2.2
        readonly property var palette: [Festive.red, Festive.blue, Festive.gold, Festive.red, Festive.blue]

        function px_(t) { return startX + (width - startX) * t; }
        function py_(t) { return sag * 4 * t * (1 - t) + face.px * 0.8; }

        Canvas {
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let sx = garland.startX, w = width;
                ctx.beginPath();
                ctx.moveTo(sx, garland.py_(0));
                ctx.quadraticCurveTo((sx + w) / 2, garland.py_(0.5) * 2 - garland.py_(0), w, garland.py_(1));
                ctx.lineWidth = Math.max(1.4, face.px * 1.5);
                ctx.lineCap = "round";
                ctx.strokeStyle = Qt.darker(Festive.green, 1.35);
                ctx.stroke();
                ctx.lineWidth = Math.max(0.7, face.px * 0.6);
                ctx.strokeStyle = Qt.lighter(Festive.green, 1.35);
                ctx.stroke();
            }
        }

        Repeater {
            model: 5
            Rectangle {
                required property int index
                readonly property real t: 0.1 + index * 0.2
                width: Math.max(2, face.px * 2.4)
                height: width * 1.25
                radius: width / 2
                x: garland.px_(t) - width / 2
                y: garland.py_(t) + face.px * 0.4
                color: garland.palette[index]
                opacity: face.animate ? (index % 2 === 0 ? 0.5 + 0.5 * face.pulse : 0.5 + 0.5 * (1 - face.pulse)) : 1
            }
        }
    }

    component TimeText: Text {
        font.family: ThemeBackend.fontFamily
        font.weight: Font.Black
        color: face.inkColor
    }

    Component {
        id: topBody

        Row {
            id: topRow
            spacing: face.px * 3
            leftPadding: face.px * 3

            Item {
                width: bodyCol.width
                height: bodyCol.height
                anchors.verticalCenter: parent.verticalCenter

                Column {
                    id: bodyCol
                    spacing: -2

                    Row {
                        id: timeRow
                        spacing: face.px * 0.5

                        TimeText {
                            id: hourText
                            text: face.hours
                            font.pixelSize: face.px * (face.isCompact ? 14 : 15)
                        }

                        Colon {
                            visible: face.hasMinutes
                            anchors.verticalCenter: hourText.verticalCenter
                            fontPx: hourText.font.pixelSize
                        }

                        TimeText {
                            visible: face.hasMinutes
                            text: face.minutes
                            font.pixelSize: hourText.font.pixelSize
                        }

                        Colon {
                            visible: face.hasSeconds
                            anchors.verticalCenter: hourText.verticalCenter
                            fontPx: hourText.font.pixelSize * 0.8
                            opacity: 0.85
                        }

                        TimeText {
                            visible: face.hasSeconds
                            text: face.seconds
                            font.pixelSize: hourText.font.pixelSize * 0.8
                            font.weight: Font.Bold
                            color: Festive.blue
                            anchors.verticalCenter: hourText.verticalCenter
                        }

                        Text {
                            visible: face.hasAmPm
                            text: face.ampm
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Bold
                            font.pixelSize: face.px * (face.isCompact ? 8 : 9)
                            color: Festive.gold
                            leftPadding: face.px * 2
                            anchors.verticalCenter: hourText.verticalCenter
                        }
                    }

                    Text {
                        id: dateText
                        visible: face.showDate
                        text: face.dateStr
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        font.pixelSize: face.px * (face.isCompact ? 9 : 10)
                        color: face.mutedColor
                    }
                }

                Garland {
                    visible: !face.showDate
                    x: 0
                    y: -face.px * 1.5
                    width: timeRow.width
                    height: face.px * 6
                    startX: hat.width * 0.4
                }

                Drift {
                    visible: face.showDate
                    x: -face.px * 1
                    y: parent.height - height + face.px * 2
                    width: Math.max(dateText.width, timeRow.width) + face.px * 2
                    height: face.px * 3.5
                }

                SantaHat {
                    id: hat
                    u: face.hatU * 0.9
                    swaying: face.animate
                    baseRotation: 14
                    x: -width * 0.38
                    y: -height + face.px * 4.5
                }
            }

            Item {
                width: zoneRow.width + face.px * 2
                height: bodyCol.height
                anchors.verticalCenter: parent.verticalCenter

                Snowfall {
                    anchors.fill: parent
                    lanes: [0.25, 0.8, 0.55]
                }

                Row {
                    id: zoneRow
                    anchors.centerIn: parent
                    spacing: face.px * 2.5

                    FestiveHolly {
                        u: face.hollyU * 1.1
                        mirrored: true
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Row {
                        spacing: face.px * 2.5
                        anchors.verticalCenter: parent.verticalCenter

                        FestiveBulb {
                            u: face.bulbU * 0.85
                            bulbColor: Festive.red
                            period: 900
                            running: face.animate
                        }

                        FestiveBulb {
                            u: face.bulbU * 0.85
                            bulbColor: Festive.blue
                            period: 1300
                            running: face.animate
                        }
                    }
                }
            }
        }
    }

    Component {
        id: sideBody

        Item {
            id: sideRoot
            implicitWidth: sideCol.width
            implicitHeight: sideCol.height
            readonly property real margin: face.px * 9

            Snowfall {
                x: -sideRoot.margin
                width: sideCol.width + sideRoot.margin * 2
                height: sideCol.height
                lanes: [sideRoot.margin * 0.5 / width, 1 - sideRoot.margin * 0.5 / width, 1 - sideRoot.margin * 0.9 / width]
            }

        Column {
            id: sideCol
            spacing: face.px * 1
            topPadding: face.px * 3

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: sideHours.width
                height: sideHours.height

                TimeText {
                    id: sideHours
                    text: face.hours
                    font.pixelSize: face.px * (face.isCompact ? 13 : 14)
                }

                SantaHat {
                    u: face.hatU * 0.85
                    swaying: face.animate
                    baseRotation: 14
                    x: -width * 0.4
                    y: -height + face.px * 4
                }
            }

            Colon {
                flat: true
                visible: face.hasMinutes
                anchors.horizontalCenter: parent.horizontalCenter
                fontPx: face.px * 12
            }

            TimeText {
                visible: face.hasMinutes
                anchors.horizontalCenter: parent.horizontalCenter
                text: face.minutes
                font.pixelSize: face.px * (face.isCompact ? 13 : 14)
            }

            TimeText {
                visible: face.hasSeconds
                anchors.horizontalCenter: parent.horizontalCenter
                text: face.seconds
                font.weight: Font.Bold
                font.pixelSize: face.px * (face.isCompact ? 11 : 12)
                color: Festive.blue
            }

            Text {
                visible: face.hasAmPm
                anchors.horizontalCenter: parent.horizontalCenter
                text: face.ampm
                font.family: ThemeBackend.fontFamily
                font.weight: Font.Bold
                font.pixelSize: face.px * (face.isCompact ? 8 : 9)
                color: Festive.gold
            }

            Item {
                visible: face.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                width: face.px * (face.isCompact ? 16 : 18)
                height: face.px * 8

                Canvas {
                    id: cane
                    anchors.centerIn: parent
                    width: parent.width
                    height: Math.max(2, face.px * 3)
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.reset();
                        let w = width, h = height, r = h / 2;
                        ctx.beginPath();
                        ctx.moveTo(r, 0);
                        ctx.lineTo(w - r, 0);
                        ctx.arc(w - r, r, r, -Math.PI / 2, Math.PI / 2);
                        ctx.lineTo(r, h);
                        ctx.arc(r, r, r, Math.PI / 2, Math.PI * 1.5);
                        ctx.closePath();
                        ctx.save();
                        ctx.clip();
                        ctx.fillStyle = "#fbfdff";
                        ctx.fillRect(0, 0, w, h);
                        ctx.fillStyle = Qt.color(Festive.red).toString();
                        let step = h * 2.2;
                        for (let x = -h; x < w + h; x += step) {
                            ctx.beginPath();
                            ctx.moveTo(x, h);
                            ctx.lineTo(x + step * 0.5, h);
                            ctx.lineTo(x + step * 0.5 + h, 0);
                            ctx.lineTo(x + h, 0);
                            ctx.closePath();
                            ctx.fill();
                        }
                        ctx.restore();
                    }
                }
            }

            TimeText {
                visible: face.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                text: face.dayStr
                font.weight: Font.Bold
                font.pixelSize: face.px * (face.isCompact ? 11 : 12)
            }

            Text {
                visible: face.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                text: face.monthStr
                font.family: ThemeBackend.fontFamily
                font.weight: Font.Bold
                font.pixelSize: face.px * (face.isCompact ? 9 : 10)
                color: face.mutedColor
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: face.px * 1
                topPadding: face.px * 1

                FestiveHolly {
                    u: face.hollyU * 0.9
                    mirrored: true
                }

                FestiveBulb {
                    u: face.bulbU * 0.8
                    bulbColor: Festive.red
                    period: 1000
                    running: face.animate
                    anchors.verticalCenter: parent.verticalCenter
                }

                FestiveBulb {
                    u: face.bulbU * 0.8
                    bulbColor: Festive.blue
                    period: 1400
                    running: face.animate
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
        }
    }
}
