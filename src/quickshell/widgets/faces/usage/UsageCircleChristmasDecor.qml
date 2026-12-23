pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../christmas"

Item {
    id: decorRoot
    anchors.fill: parent
    enabled: false

    property bool running: false
    property int seed: 307

    WidgetBaubleAccent {
        anchors.fill: parent
        diameter: Math.min(width, height)
        running: decorRoot.running && decorRoot.visible
        showCap: true
        showCandyRing: false
        showHolly: true
        showSparkle: true
        mirrored: I18n.rtl
        seed: decorRoot.seed
    }
}
