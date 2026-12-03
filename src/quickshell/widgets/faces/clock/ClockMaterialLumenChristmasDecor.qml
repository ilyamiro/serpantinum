pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../bar/faces/christmas"

Item {
    id: decor
    anchors.fill: parent
    enabled: false

    property bool running: false

    readonly property real size: Math.min(width, height)
    readonly property real u: Math.max(0.42, size / 140)
    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real ringR: size * 0.455

    Canvas {
        id: frostRing
        anchors.fill: parent
        visible: decor.size >= 64

        property color snowColor: Festive.snow
        property color shadeColor: Festive.snowShade
        property real radiusVal: decor.ringR
        property real unit: decor.u

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onSnowColorChanged: requestPaint()
        onShadeColorChanged: requestPaint()
        onRadiusValChanged: requestPaint()
        onUnitChanged: requestPaint()

        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0 || decor.size < 64) return;
            let cx = width / 2;
            let cy = height / 2;
            let r = radiusVal;
            let u = unit;

            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2);
            ctx.strokeStyle = Qt.rgba(snowColor.r, snowColor.g, snowColor.b, 0.26);
            ctx.lineWidth = Math.max(0.8, 1.1 * u);
            ctx.stroke();

            ctx.lineCap = "round";
            for (let k = 0; k < 12; k++) {
                let a = (k / 12) * Math.PI * 2;
                let tx = cx + r * Math.sin(a);
                let ty = cy - r * Math.cos(a);
                let arm = (k % 3 === 0 ? 2.6 : 1.8) * u;
                ctx.strokeStyle = Qt.rgba(snowColor.r, snowColor.g, snowColor.b, k % 3 === 0 ? 0.62 : 0.42);
                ctx.lineWidth = Math.max(0.65, 0.85 * u);
                for (let j = 0; j < 3; j++) {
                    let fa = a + (j * Math.PI) / 3;
                    ctx.beginPath();
                    ctx.moveTo(tx - Math.cos(fa) * arm, ty - Math.sin(fa) * arm);
                    ctx.lineTo(tx + Math.cos(fa) * arm, ty + Math.sin(fa) * arm);
                    ctx.stroke();
                }
            }
        }
    }

    Repeater {
        model: decor.size >= 64 ? 4 : 0
        delegate: Item {
            id: glint
            required property int index

            readonly property real angle: (index * 90 + 45) * (Math.PI / 180)
            property real tw: 0.3

            width: Math.max(5, 6.2 * decor.u)
            height: width
            x: decor.cx + decor.ringR * Math.sin(angle) - width / 2
            y: decor.cy - decor.ringR * Math.cos(angle) - height / 2

            SequentialAnimation on tw {
                running: decor.running && decor.visible
                loops: Animation.Infinite
                PauseAnimation { duration: (glint.index * 520) % 1500 }
                NumberAnimation { to: 1.0; duration: 1200 + glint.index * 160; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.3; duration: 1200 + glint.index * 160; easing.type: Easing.InOutSine }
            }

            opacity: 0.72 * (decor.running ? tw : 0.65)
            scale: 0.6 + 0.4 * tw

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: Math.max(1, parent.width * 0.18)
                radius: height / 2
                color: Festive.gold
            }

            Rectangle {
                anchors.centerIn: parent
                width: Math.max(1, parent.width * 0.18)
                height: parent.height
                radius: width / 2
                color: Festive.gold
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

    FestiveHolly {
        visible: decor.size >= 96
        u: Math.max(0.32, decor.size / 195)
        mirrored: !I18n.rtl
        leafColor: Festive.green
        berryColor: Festive.red
        x: I18n.rtl
            ? Math.max(2 * decor.u, decor.cx - decor.size * 0.36 - width * 0.3)
            : Math.min(decor.width - width - 2 * decor.u, decor.cx + decor.size * 0.36 - width * 0.7)
        y: Math.min(decor.height - height - 2 * decor.u, decor.cy + decor.size * 0.35 - height * 0.65)
    }

    Item {
        anchors.centerIn: parent
        width: Math.max(6, decor.size * 0.06)
        height: width

        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 1.5
            height: width
            radius: width / 2
            color: Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.25)
        }

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Festive.gold
            border.width: Math.max(0.7, 0.75 * decor.u)
            border.color: Qt.darker(Festive.gold, 1.55)
        }

        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.72
            height: Math.max(1, parent.width * 0.18)
            radius: height / 2
            color: Festive.snow
            opacity: 0.9
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.max(1, parent.width * 0.18)
            height: parent.height * 0.72
            radius: width / 2
            color: Festive.snow
            opacity: 0.9
        }
    }
}
