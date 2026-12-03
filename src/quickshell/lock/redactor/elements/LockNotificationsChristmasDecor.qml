pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../widgets/faces/christmas"
import "../../../bar/faces/christmas"

Item {
    id: decor
    anchors.fill: parent
    enabled: false

    property bool plain: false
    property real cornerRadius: Scaler.s(16)
    property bool running: false

    readonly property real u: Math.max(0.55, Math.min(width, height) / 200)

    WidgetSnowDrift {
        visible: !decor.plain
        anchors.fill: parent
        u: decor.u
        running: decor.running && visible
        count: 3
        maxOpacity: 0.22
        minFaceSize: 120
        seed: 853
    }

    WidgetSnowCap {
        visible: !decor.plain
        anchors.fill: parent
        u: decor.u
        radius: decor.cornerRadius
        seed: 851
        thickness: 0.9
        showIcicles: decor.height >= 120
        showBottomDrift: true
        driftScale: 0.72
    }

    WidgetGarland {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        u: decor.u
        running: decor.running && decor.visible
        inset: decor.plain ? 12 * decor.u : Math.max(decor.cornerRadius * 0.85, 16 * decor.u)
        hookY: 2.6 * decor.u
        sag: (decor.plain ? 3.4 : 4.2) * decor.u
        bulbScale: decor.plain ? 0.64 : 0.68
        showBows: true
        seed: decor.plain ? 859 : 857
    }

    FestiveHolly {
        visible: decor.width >= 140 && decor.height >= 100
        u: decor.u * 0.66
        mirrored: I18n.rtl
        leafColor: Festive.green
        berryColor: Festive.red
        readonly property real pad: Math.max(5, decor.cornerRadius * 0.35)
        x: I18n.rtl ? pad : Math.max(0, decor.width - width - pad)
        y: Math.max(0, decor.height - height - 4 * decor.u)
        rotation: I18n.rtl ? 10 : -10
    }

    WidgetTwinkleStars {
        visible: decor.plain && decor.width >= 140 && decor.height >= 100
        anchors.fill: parent
        u: decor.u
        running: decor.running && visible
        maxOpacity: 0.56
        seed: 861
        customPoints: I18n.rtl ? [
            { fx: 0.92, fy: 0.9, size: 5.4, gold: true, period: 1450 },
            { fx: 0.08, fy: 0.18, size: 4.6, gold: false, period: 1750 }
        ] : [
            { fx: 0.08, fy: 0.9, size: 5.4, gold: true, period: 1450 },
            { fx: 0.92, fy: 0.18, size: 4.6, gold: false, period: 1750 }
        ]
    }
}
