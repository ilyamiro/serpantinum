import QtQuick
import qs.sdk

BarFace {
    id: root

    readonly property bool showSeconds: plugin.settings.showSeconds === true

    property date now: new Date()

    tooltip: plugin.t("bar_tooltip", "Toggle the panel")

    onClicked: root.toggleWindow("panel")
    onRightClicked: plugin.popups.toggle("stats")

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    PluginText {
        text: Qt.formatTime(root.now, root.showSeconds ? "hh:mm:ss" : "hh:mm")
        font.pixelSize: root.s(13)
        font.bold: true
    }
}
