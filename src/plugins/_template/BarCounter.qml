import QtQuick
import qs.sdk

BarFace {
    id: root

    tooltip: plugin.t("tooltip", "Click to open, middle click to add")

    onClicked: root.togglePopup("counter")
    onMiddleClicked: if (plugin.main && !root.isPreview) plugin.main.add()

    Grid {
        columns: root.isVertical ? 1 : 2
        spacing: root.s(6)
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        PluginIcon {
            text: "󰐕"
            font.pixelSize: root.s(14)
        }

        PluginText {
            text: plugin.main ? plugin.main.count : 0
            font.pixelSize: root.s(13)
            font.bold: true
        }
    }
}
