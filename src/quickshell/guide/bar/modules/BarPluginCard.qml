import QtQuick
import QtQuick.Layouts
import "../../../"
import "../../../bar"
import "../../plugins"

BarModuleCard {
    id: card

    readonly property var info: BarModuleRegistry.types[card.moduleId] || ({})
    readonly property var variantEntries: BarModuleRegistry.variantList(card.moduleId)

    title: info.name || card.moduleId
    styles: variantEntries.length > 1 ? variantEntries : []
    currentStyle: {
        let saved = (card.tab.barValues.moduleStyles || {})[card.moduleId];
        return saved && info.variants && info.variants[saved] ? saved : BarModuleRegistry.defaultVariant(card.moduleId);
    }
    styleSettingId: "bar_" + card.moduleId + "_style"
    styleKeywords: "plugin style look " + card.title
    styleIcon: info.icon || "󰒓"
    styleTitle: I18n.t("guide.bar.plugin.style.title", "Style")
    styleDescription: I18n.t("guide.bar.plugin.style.desc", "Choose the visual appearance of this module")
    onStyleSelected: id => card.tab.setPluginModuleStyle(card.moduleId, id)

    widgetComponent: Component {
        BarPreviewWidget {}
    }

    PluginSettingsForm {
        Layout.fillWidth: true
        visible: schema.length > 0
        rootObj: card.rootObj
        context: (PluginManager.faceProps(card.moduleId) || {}).plugin || null
        schema: card.info.settings || []
        searchPrefix: "bar_" + card.moduleId + "_"
    }

    PluginCards {
        page: "bar-modules"
        barModule: card.moduleId
        tab: card.tab
    }
}
