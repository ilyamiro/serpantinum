import QtQuick
import QtQuick.Layouts
import "../../../"
import "../../../reusables"
import "../../../reusables/guide"

BarModuleCard {
    id: card
    title: I18n.t("guide.bar.modules.sysmon", "System monitor")
    moduleId: "sysmon"
    previewSideHeight: 150
    styles: card.tab.sysmonStyles
    currentStyle: card.tab.sysmonStyle
    styleSettingId: "bar_sysmon_style"
    styleKeywords: "sysmon system monitor circle style wave ring christmas festive snow"
    styleIcon: "󱐋"
    styleTitle: I18n.t("guide.bar.sysmon.style.title", "Circle style")
    styleDescription: I18n.t("guide.bar.sysmon.style.desc", "Visual appearance of the progress rings")
    stylesFirst: true
    onStyleSelected: id => card.tab.setSysmonStyle(id)

    widgetComponent: Component {
        BarPreviewWidget {
            property string sysmonStyle: variantId !== "" ? variantId : tab.sysmonStyle
            property var sysmonStats: tab.sysmonStats
            property real sysmonLineThickness: tab.sysmonLineThickness
            property string sysmonAccent: tab.accentFor("sysmon")
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_sysmon_stats"
        searchKeywords: "sysmon stats order reorder drag cpu processor gpu graphics ram memory temperature disk storage show hide"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰍛"
        title: I18n.t("guide.bar.sysmon.items.title", "Stats")
        description: I18n.t("guide.bar.sysmon.items.desc", "Drag stats to reorder them, or move them to available to hide them")

        bottomContent: DragChipEditor {
            rootObj: card.rootObj
            items: [
                { id: "cpu", icon: "󰍛", label: I18n.t("guide.bar.sysmon.items.cpu", "CPU") },
                { id: "gpu", icon: "󰢮", label: I18n.t("guide.bar.sysmon.items.gpu", "GPU") },
                { id: "ram", icon: "󰘚", label: I18n.t("guide.bar.sysmon.items.ram", "Memory") },
                { id: "temp", icon: "󰔏", label: I18n.t("guide.bar.sysmon.items.temp", "Temperature") },
                { id: "disk", icon: "󰋊", label: I18n.t("guide.bar.sysmon.items.disk", "Disk") }
            ]
            lists: [
                { key: "shown", title: I18n.t("guide.bar.config.shown", "Shown"), ids: card.tab.sysmonStats },
                { key: "available", title: I18n.t("guide.bar.config.available", "Available") }
            ]
            onEdited: result => card.tab.setSysmonStats(result.shown)
        }
    }

    SettingsRow {
        readonly property bool hideRow: card.tab.sysmonStyle === "christmas" || card.tab.sysmonStyle === "text"

        rootObj: card.rootObj
        settingId: "bar_sysmon_line_thickness"
        searchKeywords: "sysmon system monitor ring circle line thickness width stroke"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰝦"
        title: I18n.t("guide.bar.ring_thickness.title", "Ring thickness")
        description: I18n.t("guide.bar.ring_thickness.desc", "Width of the progress ring line")
        visible: !hideRow
        searchable: !hideRow
        hiddenByConfig: hideRow

        NumberSelector {
            id: lineThicknessSelector
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: rootObj.s(140)
            implicitHeight: rootObj.s(32)
            from: 1
            to: 5
            stepSize: 0.5
            decimals: 1
            value: card.tab.sysmonLineThickness
            baseColor: ThemeBackend.surface0
            accentColor: ThemeBackend.mauve
            buttonColor: ThemeBackend.surface1
            buttonTextColor: ThemeBackend.text
            textColor: ThemeBackend.text
            subTextColor: ThemeBackend.subtext0
            borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
            cornerRadius: ThemeBackend.borderRadius
            fontFamily: ThemeBackend.fontFamily
            fontPixelSize: rootObj.s(12)
            onTriggered: card.tab.setBarProp("sysmonLineThickness", Math.round(lineThicknessSelector.value * 10) / 10)
        }
    }
}
