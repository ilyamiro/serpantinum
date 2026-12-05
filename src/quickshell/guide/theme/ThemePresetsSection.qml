import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

Rectangle {
    id: section
    required property var tab
    readonly property var rootObj: tab.rootObj

    readonly property bool isSearching: section.tab.themeSearchText.trim() !== ""
    readonly property int visibleThemeCount: section.tab.filteredUserPresets.length + section.tab.filteredSystemPresets.length

    Layout.fillWidth: true
    implicitHeight: themesSectionCol.implicitHeight + rootObj.s(12)
    radius: ThemeBackend.borderRadius
    color: gf2.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

    GlassFill {
        id: gf2
        anchors.fill: parent
        radius: parent.radius
        tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
        tintAmount: 0.25
    }
    clip: true

    ColumnLayout {
        id: themesSectionCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 0

        SettingsRow {
            id: colorSchemesRow
            rootObj: section.tab.rootObj
            settingId: "colors"
            icon: "󰏘"
            title: I18n.t("guide.theme.colors.title")
            description: I18n.t("guide.theme.colors.desc")
            searchKeywords: "colors theme presets scheme palette matugen catppuccin wheel"
            baseColor: "transparent"
            hoverColor: "transparent"
            borderWidth: 0
            color: highlightFlash > 0.001 ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, highlightFlash * 0.18) : "transparent"

            ClickButton {
                Layout.alignment: Qt.AlignVCenter
                implicitHeight: rootObj.s(32)
                buttonText: I18n.t("guide.theme.colors.create", "Create")
                buttonIcon: "󰐕"
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                cornerRadius: ThemeBackend.borderRadius
                horizontalPadding: rootObj.s(14)
                iconFontSize: rootObj.s(14)
                textFontSize: rootObj.s(12)
                onTriggered: section.tab.openThemeEditorForNew()
            }

            Input {
                id: themeSearchInput
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: rootObj.s(180)
                placeholderText: I18n.t("guide.theme.colors.search")
                baseColor: ThemeBackend.surface0
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.text
                subTextColor: ThemeBackend.subtext0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                cornerRadius: ThemeBackend.borderRadius
                fontPixelSize: rootObj.s(11)
                charSpacing: 1
                onTextEdited: newText => section.tab.themeSearchText = newText
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Qt.alpha(ThemeBackend.surface1, 0.3)
        }

        // Matugen pinned at the top
        ThemeMatugenBanner {
            tab: section.tab
            Layout.leftMargin: rootObj.s(12)
            Layout.rightMargin: rootObj.s(12)
            Layout.topMargin: rootObj.s(12)
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: rootObj.s(12)
            Layout.rightMargin: rootObj.s(12)
            Layout.topMargin: rootObj.s(12)
            Layout.preferredHeight: 1
            color: Qt.alpha(ThemeBackend.surface1, 0.3)
        }

        // Rotating Color Wheel + Light / Dark side buttons
        ThemeColorWheel {
            id: colorWheel
            tab: section.tab
            visible: !section.isSearching
            Layout.leftMargin: rootObj.s(12)
            Layout.rightMargin: rootObj.s(12)
            Layout.topMargin: rootObj.s(12)
            Layout.bottomMargin: rootObj.s(4)
        }

        // Subtle search summary when actively searching across all themes
        RowLayout {
            visible: section.isSearching
            Layout.fillWidth: true
            Layout.leftMargin: rootObj.s(14)
            Layout.rightMargin: rootObj.s(14)
            Layout.topMargin: rootObj.s(10)
            spacing: rootObj.s(8)

            Text {
                text: "󰍉"
                font.family: ThemeBackend.iconFont
                font.pixelSize: rootObj.s(13)
                color: ThemeBackend.mauve
            }

            Text {
                Layout.fillWidth: true
                text: I18n.t("guide.theme.wheel.search_results", "Matching themes across all colors") + " (" + section.visibleThemeCount + ")"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(11)
                font.weight: Font.Medium
                color: ThemeBackend.subtext0
                elide: Text.ElideRight
            }
        }

        // Filtered theme tiles for the selected color + mode
        GridLayout {
            id: themesGrid
            visible: section.visibleThemeCount > 0
            Layout.fillWidth: true
            Layout.leftMargin: rootObj.s(12)
            Layout.rightMargin: rootObj.s(12)
            Layout.topMargin: rootObj.s(10)
            Layout.bottomMargin: rootObj.s(12)
            columns: 4
            rowSpacing: rootObj.s(10)
            columnSpacing: rootObj.s(10)

            Repeater {
                model: section.tab.filteredUserPresets
                delegate: ThemePresetDelegate { tab: section.tab }
            }

            Repeater {
                model: section.tab.filteredSystemPresets
                delegate: ThemePresetDelegate { tab: section.tab }
            }
        }

        // Clean empty state when a wheel color has no themes in the selected light/dark mode
        Rectangle {
            visible: section.visibleThemeCount === 0 && section.tab.systemPresets.length > 0
            Layout.fillWidth: true
            Layout.leftMargin: rootObj.s(12)
            Layout.rightMargin: rootObj.s(12)
            Layout.topMargin: rootObj.s(10)
            Layout.bottomMargin: rootObj.s(12)
            implicitHeight: emptyCol.implicitHeight + rootObj.s(28)
            radius: ThemeBackend.borderRadius
            color: Qt.alpha(ThemeBackend.mantle, 0.55)
            border.width: 1
            border.color: Qt.alpha(ThemeBackend.surface2, 0.3)

            ColumnLayout {
                id: emptyCol
                anchors.centerIn: parent
                spacing: rootObj.s(8)

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: section.isSearching
                        ? I18n.t("guide.theme.wheel.no_search_match", "No themes match your search")
                        : I18n.t("guide.theme.wheel.no_themes_in_group", "No themes in this color for the selected mode yet")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(12)
                    color: ThemeBackend.subtext0
                }

                RowLayout {
                    visible: !section.isSearching
                    Layout.alignment: Qt.AlignHCenter
                    spacing: rootObj.s(8)

                    readonly property string otherMode: section.tab.selectedLightnessMode === "light" ? "dark" : "light"
                    readonly property int otherModeCount: (section.tab.wheelCounts[otherMode] && section.tab.wheelCounts[otherMode][section.tab.selectedColorFamily]) ? section.tab.wheelCounts[otherMode][section.tab.selectedColorFamily] : 0

                    ClickButton {
                        visible: parent.otherModeCount > 0
                        implicitHeight: rootObj.s(28)
                        buttonIcon: parent.otherMode === "dark" ? "󰖔" : "󰖨"
                        buttonText: parent.otherMode === "dark"
                            ? I18n.t("guide.theme.wheel.switch_dark", "Switch to Dark")
                            : I18n.t("guide.theme.wheel.switch_light", "Switch to Light")
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        horizontalPadding: rootObj.s(12)
                        iconFontSize: rootObj.s(13)
                        textFontSize: rootObj.s(11)
                        onTriggered: section.tab.setWheelMode(parent.otherMode)
                    }

                    ClickButton {
                        visible: section.tab.selectedColorFamily !== "neutral" && ((section.tab.wheelCounts[section.tab.selectedLightnessMode] && section.tab.wheelCounts[section.tab.selectedLightnessMode].neutral) || 0) > 0
                        implicitHeight: rootObj.s(28)
                        buttonIcon: "󰔎"
                        buttonText: I18n.t("guide.theme.wheel.show_neutral", "Show Neutral")
                        accentColor: ThemeBackend.surface1
                        textColor: ThemeBackend.text
                        cornerRadius: ThemeBackend.borderRadius
                        horizontalPadding: rootObj.s(12)
                        iconFontSize: rootObj.s(13)
                        textFontSize: rootObj.s(11)
                        onTriggered: section.tab.setWheelColor("neutral")
                    }
                }
            }
        }
    }
}
