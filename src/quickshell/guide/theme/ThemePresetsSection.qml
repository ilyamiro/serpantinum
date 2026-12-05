import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

Rectangle {
    id: section
    required property var tab
    property Flickable scrollView: null
    readonly property var rootObj: tab.rootObj

    readonly property real gridTopInScroll: section.y + themesGrid.y
    readonly property real viewTop: scrollView ? (scrollView.contentY - gridTopInScroll - rootObj.s(320)) : -1e9
    readonly property real viewBottom: scrollView ? (scrollView.contentY + scrollView.height - gridTopInScroll + rootObj.s(320)) : 1e9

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

    Timer {
        id: searchDebounce
        interval: 90
        repeat: false
        property string pendingText: ""
        onTriggered: section.tab.themeSearchText = pendingText
    }

    Component {
        id: sharedDividerComp
        Item {
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 1
                color: Qt.alpha(ThemeBackend.surface1, 0.4)
            }
        }
    }

    Component {
        id: sharedTileComp
        ThemePresetTile {
            tab: parent.tab
            modelData: parent.themeData
            itemIndex: parent.itemIndex
        }
    }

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
            searchKeywords: "colors theme presets scheme palette matugen catppuccin"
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
                onTextEdited: function(newText) {
                    searchDebounce.pendingText = newText;
                    searchDebounce.restart();
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Qt.alpha(ThemeBackend.surface1, 0.3)
        }

        GridLayout {
            id: themesGrid
            Layout.fillWidth: true
            Layout.leftMargin: rootObj.s(12)
            Layout.rightMargin: rootObj.s(12)
            Layout.topMargin: rootObj.s(12)
            Layout.bottomMargin: rootObj.s(12)
            columns: 4
            rowSpacing: rootObj.s(10)
            columnSpacing: rootObj.s(10)

            Repeater {
                model: section.tab.filteredUserPresets
                delegate: ThemePresetDelegate {
                    tab: section.tab
                    sectionItem: section
                    dividerComponent: sharedDividerComp
                    tileComponent: sharedTileComp
                }
            }

            Repeater {
                model: section.tab.filteredSystemPresets
                delegate: ThemePresetDelegate {
                    tab: section.tab
                    sectionItem: section
                    dividerComponent: sharedDividerComp
                    tileComponent: sharedTileComp
                }
            }
        }
    }
}
