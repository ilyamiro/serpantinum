pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../widgets/faces/christmas"
import "../../../bar/faces/christmas"

Item {
    id: decor
    anchors.fill: parent
    enabled: false

    property string shape: "round"
    property real cornerRadius: 0
    property bool running: false

    readonly property real side: Math.min(width, height)
    readonly property real u: Math.max(0.45, side / 140)
    readonly property bool showDetails: side >= 64
    readonly property bool isRound: shape === "round"

    WidgetWreathRing {
        visible: decor.isRound
        anchors.fill: parent
        diameter: decor.side
        u: decor.u
        running: decor.running && visible
        lightCount: decor.showDetails ? 8 : 0
        showBow: decor.showDetails
        bowAtBottom: true
        insetRatio: 0.02
        seed: 811
    }

    WidgetSnowCap {
        visible: !decor.isRound
        anchors.fill: parent
        u: decor.u
        radius: decor.cornerRadius
        thickness: 0.9
        showIcicles: decor.showDetails
        seed: 817
    }

    SantaHat {
        visible: decor.side >= 48
        u: Math.max(0.5, decor.side / (decor.isRound ? 92 : 82))
        swaying: decor.running && visible
        baseRotation: I18n.rtl ? (decor.isRound ? 24 : 16) : (decor.isRound ? -24 : -16)
        felt: Festive.red
        x: decor.isRound
            ? (I18n.rtl ? decor.width * 0.5 + decor.side * 0.296 - width * 0.51 : decor.width * 0.5 - decor.side * 0.296 - width * 0.49)
            : (I18n.rtl ? decor.width - width * 0.82 : -width * 0.18)
        y: decor.isRound
            ? (decor.height * 0.5 - decor.side * 0.378 - height * 0.81)
            : -height * 0.32
    }

    FestiveHolly {
        visible: !decor.isRound && decor.showDetails
        u: decor.u * 0.68
        mirrored: I18n.rtl
        leafColor: Festive.green
        berryColor: Festive.red
        readonly property real padX: Math.max(3, decor.cornerRadius * 0.28)
        readonly property real padY: Math.max(2, 3 * decor.u)
        x: I18n.rtl ? padX : Math.max(0, decor.width - width - padX)
        y: padY
        rotation: I18n.rtl ? -10 : 10
    }

    WidgetTwinkleStars {
        visible: decor.showDetails
        anchors.fill: parent
        u: decor.u
        running: decor.running && visible
        maxOpacity: 0.62
        seed: decor.isRound ? 823 : 829
        customPoints: decor.isRound
            ? (I18n.rtl ? [
                { fx: 0.14, fy: 0.22, size: 5.6, gold: true, period: 1450 },
                { fx: 0.88, fy: 0.78, size: 4.8, gold: false, period: 1750 }
              ] : [
                { fx: 0.86, fy: 0.22, size: 5.6, gold: true, period: 1450 },
                { fx: 0.12, fy: 0.78, size: 4.8, gold: false, period: 1750 }
              ])
            : (I18n.rtl ? [
                { fx: 0.88, fy: 0.88, size: 6.0, gold: true, period: 1400 },
                { fx: 0.14, fy: 0.84, size: 4.8, gold: false, period: 1800 }
              ] : [
                { fx: 0.12, fy: 0.88, size: 6.0, gold: true, period: 1400 },
                { fx: 0.86, fy: 0.84, size: 4.8, gold: false, period: 1800 }
              ])
    }
}
