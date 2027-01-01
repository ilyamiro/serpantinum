import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import "../../reusables"
import "../../reusables/guide"
import "../plugins"

DisplayWidgetsState {
    id: displayWidgetsRoot

    GuideScrollView {
        rootObj: displayWidgetsRoot.rootObj

        SettingsRow {
            rootObj: displayWidgetsRoot.rootObj
            settingId: "widgets_hide_bar"
            icon: "󰘓"
            title: I18n.t("guide.display.widgets.hide_bar.title", "Hide the bar in the redactor")
            description: I18n.t("guide.display.widgets.hide_bar.desc", "Automatically hide the bar when editing widgets in redactor mode")
            searchKeywords: "widgets redactor hide bar panel"

            Toggle {
                id: hideBarToggle
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: displayWidgetsRoot.currentHideBarInRedactor
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: function(val) {
                    displayWidgetsRoot.updateWidgetsSetting("hideBarInRedactor", val);
                }
            }
        }

        SettingsRow {
            rootObj: displayWidgetsRoot.rootObj
            settingId: "widgets_show_distances"
            icon: "󰑭"
            title: I18n.t("guide.display.widgets.show_distances.title", "Show distances")
            description: I18n.t("guide.display.widgets.show_distances.desc", "Show the distances between widgets while moving or resizing them in the redactor")
            searchKeywords: "widgets redactor distances spacing gaps measurements"

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: displayWidgetsRoot.currentShowDistances
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: function(val) {
                    displayWidgetsRoot.updateWidgetsSetting("showDistances", val);
                }
            }
        }

        SettingsRow {
            id: editorStyleRow
            rootObj: displayWidgetsRoot.rootObj
            settingId: "widgets_editor_style"
            icon: "󰏘"
            title: I18n.t("guide.display.widgets.editor_style.title", "Redactor look")
            description: I18n.t("guide.display.widgets.editor_style.desc", "Choose how the widget redactor looks")
            searchKeywords: "widgets redactor editor style look old classic toolbar sidebar"

            bottomContent: GridLayout {
                id: editorStyles
                Layout.fillWidth: true
                columns: Math.max(1, Math.min(3, Math.floor(editorStyleRow.width / rootObj.s(160))))
                rowSpacing: rootObj.s(10)
                columnSpacing: rootObj.s(10)

                Repeater {
                    model: [
                        { id: "sidebar", name: I18n.t("guide.display.widgets.editor_style.sidebar", "Sidebar") },
                        { id: "classic", name: I18n.t("guide.display.widgets.editor_style.classic", "Classic") }
                    ]
                    delegate: WidgetEditorStyleCard {
                        required property var modelData
                        tab: displayWidgetsRoot
                        variant: modelData
                        selected: displayWidgetsRoot.currentEditorStyle === modelData.id
                        onPicked: id => displayWidgetsRoot.updateWidgetsSetting("editorStyle", id)
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    visible: editorStyles.columns === 3
                }
            }
        }

        Repeater {
            model: displayWidgetsRoot.monitorsList
            delegate: WidgetMonitorCard { tab: displayWidgetsRoot }
        }

        PluginCards { page: "widgets"; tab: displayWidgetsRoot }
    }
}
