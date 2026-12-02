import QtQuick
import QtQuick.Layouts
import "../../../"
import "../../../reusables"
import "../../../reusables/guide"

BarModuleCard {
    id: card
    title: I18n.t("guide.bar.modules.wellbeing", "Wellbeing")
    moduleId: "wellbeing"
    previewSideHeight: 150
    styles: card.tab.wellbeingStyles
    currentStyle: card.tab.wellbeingStyle
    styleSettingId: "bar_wellbeing_style"
    styleKeywords: "wellbeing screen time style pill text circle wave ring look"
    styleIcon: "󰄉"
    styleTitle: I18n.t("guide.bar.wellbeing.style.title", "Style")
    styleDescription: I18n.t("guide.bar.wellbeing.style.desc", "Choose the visual appearance of the wellbeing module")
    stylesFirst: true
    onStyleSelected: id => card.tab.setWellbeingStyle(id)

    widgetComponent: Component {
        BarPreviewWidget {
            property string wellbeingStyle: variantId !== "" ? variantId : tab.wellbeingStyle
            property bool wellbeingShowTime: tab.wellbeingShowTime
            property string wellbeingAccent: tab.accentFor("wellbeing")
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_wellbeing_show_time"
        searchKeywords: "wellbeing screen time show hide text hours minutes label"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰔛"
        title: I18n.t("guide.bar.wellbeing.show_time.title", "Show time")
        description: I18n.t("guide.bar.wellbeing.show_time.desc", "Display today's screen time next to the icon")

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: card.tab.wellbeingShowTime
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                card.tab.setBarProp("wellbeingShowTime", c);
            }
        }
    }
}
