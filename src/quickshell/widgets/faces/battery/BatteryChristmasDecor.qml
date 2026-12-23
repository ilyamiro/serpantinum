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
    property real cardRadius: ThemeBackend.borderRadius

    readonly property real u: Math.max(0.5, Math.min(width, height) / 110)

    WidgetSnowCap {
        u: decorRoot.u
        radius: decorRoot.cardRadius
        seed: 421
        thickness: 0.9
        showIcicles: decorRoot.height >= 76
    }

    WidgetGarland {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        u: decorRoot.u
        running: decorRoot.running && decorRoot.visible
        inset: Math.max(decorRoot.cardRadius * 0.85, 14 * decorRoot.u)
        hookY: 2.5 * decorRoot.u
        sag: 3.6 * decorRoot.u
        bulbsPerSwag: 2
        bulbScale: 0.65
        showBows: false
        seed: 431
    }

    FestiveHolly {
        id: cornerHolly
        visible: decorRoot.width >= 110 && decorRoot.height >= 56
        u: decorRoot.u * 0.62
        mirrored: I18n.rtl
        leafColor: Festive.green
        berryColor: Festive.red
        x: {
            let pad = Math.max(4, decorRoot.cardRadius * 0.35);
            return I18n.rtl ? pad : Math.max(0, decorRoot.width - width - pad);
        }
        y: Math.max(0, decorRoot.height - height - 3 * decorRoot.u)
        rotation: I18n.rtl ? 12 : -12
    }
}
