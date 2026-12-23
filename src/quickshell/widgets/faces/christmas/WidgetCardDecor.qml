pragma ComponentBehavior: Bound
import QtQuick
import "../../../"

Item {
    id: decorRoot
    anchors.fill: parent
    enabled: false

    property bool running: false
    property real cardRadius: ThemeBackend.borderRadius
    property int seed: 809

    readonly property real u: Math.max(0.55, Math.min(width, height) / 140)

    WidgetSnowCap {
        u: decorRoot.u
        radius: decorRoot.cardRadius
        seed: decorRoot.seed
        thickness: 0.9
        showIcicles: decorRoot.height >= 120
    }

    WidgetGarland {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        u: decorRoot.u
        running: decorRoot.running && decorRoot.visible
        inset: Math.max(decorRoot.cardRadius * 0.85, 16 * decorRoot.u)
        hookY: 2.5 * decorRoot.u
        sag: 3.8 * decorRoot.u
        bulbScale: 0.68
        showBows: true
        seed: decorRoot.seed + 2
    }
}
