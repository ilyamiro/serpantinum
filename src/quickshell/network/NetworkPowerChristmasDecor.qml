import QtQuick
import "../"
import "../reusables"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var window
    required property real pwrMorph
    required property bool hovered

    anchors.fill: parent
    enabled: false

    readonly property bool running: window.visible && visible
    readonly property real u: window.s(1)
    readonly property real offAmount: Math.max(0, 1.0 - pwrMorph * 1.6)
    readonly property real cornerAmount: Math.max(0, (pwrMorph - 0.55) / 0.45)

    FestiveCandyRing {
        id: candyRing
        anchors.fill: parent
        opacity: decor.hovered ? 0.95 : (0.55 + 0.25 * decor.pwrMorph)
        Behavior on opacity { enabled: decor.window.visible; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        circle: true
        lineWidth: Math.max(1.2, (2.2 - 0.8 * decor.pwrMorph) * decor.u)
        dashLength: Math.max(2.5, (5.5 - 2.3 * decor.pwrMorph) * decor.u)
        stripeColor: Festive.red
        creamColor: Festive.cream
    }

    Item {
        id: hatWrap
        anchors.fill: parent
        opacity: decor.offAmount
        visible: opacity > 0.01
        transform: Scale {
            origin.x: hatWrap.width / 2
            xScale: I18n.rtl ? -1 : 1
        }

        SantaHat {
            readonly property real rad: decor.width / 2
            u: decor.u * 1.62 * (decor.width > 0 ? decor.width / (140 * decor.u) : 1)
            swaying: decor.running && hatWrap.visible
            baseRotation: 22
            x: decor.width / 2 + rad * 0.34 - width * 0.48
            y: decor.height / 2 - rad * 0.92 - height * 0.68
        }
    }

    FestiveHolly {
        opacity: decor.cornerAmount
        visible: opacity > 0.01
        u: 0.5 * decor.u
        mirrored: false
        leafColor: Festive.green
        berryColor: Festive.red
        x: -width * 0.25
        y: -height * 0.25
    }
}
