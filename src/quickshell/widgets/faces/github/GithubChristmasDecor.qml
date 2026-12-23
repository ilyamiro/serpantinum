pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: decorRoot
    anchors.fill: parent
    enabled: false

    property bool running: false
    property real cardRadius: ThemeBackend.clampedBorderRadius !== undefined ? ThemeBackend.clampedBorderRadius : ThemeBackend.borderRadius

    readonly property real u: Math.max(0.55, Math.min(width, height) / 145)

    WidgetSnowCap {
        u: decorRoot.u
        radius: decorRoot.cardRadius
        seed: 503
        showIcicles: true
        showBottomDrift: true
        driftScale: 0.8
    }

    WidgetGarland {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        u: decorRoot.u
        running: decorRoot.running && decorRoot.visible
        inset: Math.max(decorRoot.cardRadius * 0.85, 18 * decorRoot.u)
        hookY: 2.5 * decorRoot.u
        sag: 4.0 * decorRoot.u
        bulbScale: 0.7
        showBows: true
        seed: 509
    }

    FestiveHolly {
        visible: decorRoot.width >= 200 && decorRoot.height >= 90
        u: decorRoot.u * 0.62
        mirrored: true
        leafColor: Festive.green
        berryColor: Festive.red
        x: Math.max(3, decorRoot.cardRadius * 0.3)
        y: Math.max(2, 3.0 * decorRoot.u)
        rotation: -12
    }

    FestiveHolly {
        visible: decorRoot.width >= 200 && decorRoot.height >= 90
        u: decorRoot.u * 0.62
        mirrored: false
        leafColor: Festive.green
        berryColor: Festive.red
        x: Math.max(0, decorRoot.width - width - Math.max(3, decorRoot.cardRadius * 0.3))
        y: Math.max(2, 3.0 * decorRoot.u)
        rotation: 12
    }
}
