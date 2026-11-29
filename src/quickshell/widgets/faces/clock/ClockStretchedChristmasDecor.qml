pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: decor
    anchors.fill: parent
    enabled: false

    property bool running: false
    property var chars: ["0", "0", ":", "0", "0"]
    property real digitsX: 0
    property real digitsY: 0
    property real digitsWidth: 0
    property real digitsHeight: 0
    property real cw: 1
    property real gap: 0
    property real colonW: 1
    property real stroke: 1

    readonly property real u: Math.max(0.45, Math.min(width, height) / 140)
    readonly property real colonCenterX: digitsX + 2 * (cw + gap) + colonW / 2
    readonly property real dotSize: Math.max(1, stroke * 1.1)
    readonly property string hatDigit: {
        if (!chars || chars.length === 0) return "0";
        return I18n.rtl ? String(chars[chars.length - 1] || "0") : String(chars[0] || "0");
    }
    readonly property real hatDigitX: I18n.rtl
        ? (digitsX + 3 * (cw + gap) + colonW + gap)
        : digitsX

    ClockDigitHat {
        visible: decor.cw >= 10 && decor.height >= 72
        digit: decor.hatDigit
        digitX: decor.hatDigitX
        digitY: decor.digitsY
        digitWidth: decor.cw
        digitHeight: decor.digitsHeight
        stretched: true
        mirrored: I18n.rtl
        running: decor.running
        boundsWidth: decor.width
        boundsHeight: decor.height
    }

    Repeater {
        model: 2
        delegate: Item {
            id: colonDot
            required property int index

            readonly property color dotColor: index === 0 ? Festive.red : Festive.green
            property real glow: 1.0

            width: decor.dotSize * 2.4
            height: width
            x: decor.colonCenterX - width / 2
            y: decor.digitsY + decor.digitsHeight * (index === 0 ? 0.35 : 0.65) - height / 2

            SequentialAnimation on glow {
                running: decor.running && decor.visible
                loops: Animation.Infinite
                PauseAnimation { duration: colonDot.index * 650 }
                NumberAnimation { to: 0.45; duration: 1100; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 1100; easing.type: Easing.InOutSine }
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: width
                radius: width / 2
                color: Qt.rgba(colonDot.dotColor.r, colonDot.dotColor.g, colonDot.dotColor.b, 0.26 * colonDot.glow)
            }

            Rectangle {
                anchors.centerIn: parent
                width: decor.dotSize
                height: width
                radius: width / 2
                color: Qt.lighter(colonDot.dotColor, 0.86 + 0.28 * colonDot.glow)
            }
        }
    }

    FestiveHolly {
        visible: decor.width >= 96 && decor.height >= 96
        u: Math.max(0.36, Math.min(decor.width, decor.height) / 160)
        mirrored: !I18n.rtl
        leafColor: Festive.green
        berryColor: Festive.red
        x: I18n.rtl ? Math.max(2, decor.digitsX - width * 0.15) : Math.min(decor.width - width - 2, decor.digitsX + decor.digitsWidth - width * 0.85)
        y: Math.max(0, decor.digitsY + decor.digitsHeight - height * 0.92)
    }

    WidgetTwinkleStars {
        u: decor.u
        running: decor.running
        maxOpacity: 0.56
        seed: 457
        customPoints: [
            { fx: 0.12, fy: 0.88, size: 4.6, gold: true, period: 1400 },
            { fx: 0.88, fy: 0.10, size: 4.4, gold: false, period: 1650 },
            { fx: 0.50, fy: 0.94, size: 4.5, gold: true, period: 1800 }
        ]
    }
}
