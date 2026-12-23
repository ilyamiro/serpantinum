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
            property real wellbeingLineThickness: tab.wellbeingLineThickness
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

    SettingsRow {
        readonly property bool hideRow: card.tab.wellbeingStyle !== "circle" && card.tab.wellbeingStyle !== "wave"

        rootObj: card.rootObj
        settingId: "bar_wellbeing_line_thickness"
        searchKeywords: "wellbeing screen time ring circle wave line thickness width stroke"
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
            value: card.tab.wellbeingLineThickness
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
            onTriggered: card.tab.setBarProp("wellbeingLineThickness", Math.round(lineThicknessSelector.value * 10) / 10)
        }
    }
}
