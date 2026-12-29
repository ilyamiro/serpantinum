import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

SettingsRow {
    id: row
    required property var tab
    property alias providerDropdown: providerDropdown

    readonly property var sources: PluginManager.additionsFor("wallpaper.source")
    readonly property var providers: ["ddg", "wallhaven"].concat(sources.map(source => source.key))
    readonly property string currentProvider: Config.getSetting("wallpaperSearchProvider", "ddg")

    rootObj: row.tab.rootObj
    settingId: "wallpaper_search_provider"
    icon: "󰍉"
    title: I18n.t("guide.theme.wallpaper.search_provider.title", "Wallpaper search provider")
    description: I18n.t("guide.theme.wallpaper.search_provider.desc", "Where the wallpaper picker searches for wallpapers online")
    searchKeywords: "wallpaper search provider online internet web duckduckgo ddg bing wallhaven source download"

    Dropdown {
        id: providerDropdown
        Layout.preferredWidth: rootObj.s(200)
        Layout.preferredHeight: rootObj.s(32)
        Layout.alignment: Qt.AlignVCenter
        options: ["ddg", "wallhaven"].map(p => I18n.t("guide.theme.wallpaper.search_provider." + p)).concat(row.sources.map(source => source.name))
        Binding on currentIndex { value: Math.max(0, row.providers.indexOf(row.currentProvider)) }
        fuzzySearch: false
        fontFamily: ThemeBackend.fontFamily
        accentColor: ThemeBackend.mauve
        baseColor: ThemeBackend.surface0
        hoverColor: ThemeBackend.surface1
        dropdownColor: ThemeBackend.surface0
        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
        textColor: ThemeBackend.text
        activeTextColor: ThemeBackend.crust
        cornerRadius: ThemeBackend.borderRadius
        fontPixelSize: rootObj.s(11)
        onValueChanged: function(index, value) {
            if (index >= 0 && index < row.providers.length && row.providers[index] !== row.currentProvider) {
                Config.setSetting("wallpaperSearchProvider", row.providers[index]);
            }
        }
    }
}
