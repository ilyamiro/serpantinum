import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

SettingsBlob {
    id: section
    required property var tab
    readonly property var rootObj: tab.rootObj

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "notifications_dnd"
        searchKeywords: "notifications do not disturb dnd silent mute pause hide"
        icon: "󰂛"
        title: I18n.t("guide.notifications.dnd.title")
        description: I18n.t("guide.notifications.dnd.desc")

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: section.tab.dnd
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                section.tab.updateNotifSetting("dnd", c);
            }
        }
    }

    SettingsGroup {
        rootObj: section.tab.rootObj
        settingId: "notifications_empty_graphic"
        searchKeywords: "notifications center empty illustration graphic image picture placeholder cat"
        icon: "󰋑"
        title: I18n.t("guide.notifications.empty_graphic.title", "Show image")
        description: I18n.t("guide.notifications.empty_graphic.desc", "Show an image in the notification center when it is empty")
        expanded: section.tab.showEmptyGraphic

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: section.tab.showEmptyGraphic
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                section.tab.updateNotifSetting("showEmptyGraphic", c);
            }
        }

        subSettings: [
            SettingsRow {
                rootObj: section.tab.rootObj
                settingId: "notifications_empty_graphic_image"
                searchKeywords: "notifications center empty custom image picture gif choose select"
                icon: "󰋩"
                title: I18n.t("guide.notifications.empty_graphic.custom.title", "Custom image")
                description: I18n.t("guide.notifications.empty_graphic.custom.desc", "Choose the image shown in the empty notification center")

                RowLayout {
                    spacing: rootObj.s(12)

                    ColumnLayout {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        spacing: rootObj.s(8)

                        RowLayout {
                            Layout.alignment: Qt.AlignRight
                            layoutDirection: I18n.layoutDirection
                            spacing: rootObj.s(8)

                            ClickButton {
                                visible: section.tab.emptyGraphicPath !== ""
                                implicitHeight: rootObj.s(32)
                                buttonText: I18n.t("guide.notifications.empty_graphic.custom.reset", "Use default")
                                buttonIcon: "󰑓"
                                accentColor: ThemeBackend.surface1
                                textColor: ThemeBackend.text
                                cornerRadius: ThemeBackend.borderRadius
                                horizontalPadding: rootObj.s(14)
                                iconFontSize: rootObj.s(15)
                                textFontSize: rootObj.s(11)
                                onTriggered: section.tab.updateNotifSetting("emptyGraphicPath", "")
                            }

                            ClickButton {
                                implicitHeight: rootObj.s(32)
                                buttonText: I18n.t("guide.general.avatar.select", "Select")
                                buttonIcon: "󰉋"
                                accentColor: ThemeBackend.mauve
                                textColor: ThemeBackend.crust
                                cornerRadius: ThemeBackend.borderRadius
                                horizontalPadding: rootObj.s(14)
                                iconFontSize: rootObj.s(15)
                                textFontSize: rootObj.s(11)
                                onTriggered: section.tab.openEmptyGraphicPicker()
                            }
                        }

                        ClickButton {
                            Layout.alignment: Qt.AlignRight
                            implicitHeight: rootObj.s(28)
                            maxWidth: rootObj.s(392)
                            buttonText: section.tab.emptyGraphicPath !== "" ? section.tab.emptyGraphicPath : I18n.t("guide.file_picker.default", "Default")
                            accentColor: ThemeBackend.surface0
                            textColor: ThemeBackend.subtext0
                            cornerRadius: ThemeBackend.borderRadius
                            horizontalPadding: rootObj.s(12)
                            textFontSize: rootObj.s(11)
                            onTriggered: section.tab.openEmptyGraphicPicker()
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: rootObj.s(72)
                        Layout.preferredHeight: rootObj.s(72)
                        radius: ThemeBackend.borderRadius
                        color: ThemeBackend.surface0

                        ImageBox {
                            anchors.fill: parent
                            anchors.margins: rootObj.s(4)
                            size: width
                            cornerRadius: 0
                            imageRadius: 0
                            source: section.tab.emptyGraphicSource
                            isGif: section.tab.emptyGraphicPath === ""
                            playing: true
                            fillMode: Image.PreserveAspectFit
                            interactive: false
                        }
                    }
                }
            }
        ]
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "notifications_right_click_close"
        searchKeywords: "notifications right click dismiss close mouse button"
        icon: "󰍽"
        title: I18n.t("guide.notifications.right_click_close.title", "Close with right click")
        description: I18n.t("guide.notifications.right_click_close.desc", "Dismiss a notification by right-clicking it")

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: section.tab.rightClickClose
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                section.tab.updateNotifSetting("rightClickClose", c);
            }
        }
    }
}
