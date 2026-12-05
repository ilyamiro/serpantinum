import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../"
import "../../../reusables"
import "../../../reusables/guide"

BarModuleCard {
    id: card
    title: I18n.t("guide.bar.modules.dock", "Dock")
    moduleId: "dock"
    previewSideHeight: 160

    widgetComponent: Component {
        BarPreviewWidget {
            property var dockApps: tab.dockApps
            property bool dockIconsOnly: tab.dockIconsOnly
            property bool dockEnableScrolling: tab.dockEnableScrolling
            property int dockVisibleElements: tab.dockVisibleElements
            property bool dockShowRunningIndicators: tab.dockShowRunningIndicators
            property bool dockShowRunningApps: tab.dockShowRunningApps
            property string dockAccent: tab.accentFor("dock")
        }
    }

    onVisibleChanged: {
        if (!visible && scopeDropdown.isOpen) {
            scopeDropdown.closePopup();
        }
    }

    Connections {
        target: card.tab
        function onVisibleChanged() {
            if (!card.tab.visible && scopeDropdown.isOpen) {
                scopeDropdown.closePopup();
            }
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_dock_apps"
        searchKeywords: "bar dock bardock applications apps pins shortcuts favorites add remove edit"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰀻"
        title: I18n.t("guide.bar.dock.apps.title", "Applications")
        description: I18n.t("guide.bar.dock.apps.desc", "Add, remove or reorder applications displayed in the bar dock")

        RowLayout {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: rootObj.s(10)

            Text {
                text: "(" + card.tab.dockApps.length + " " + (card.tab.dockApps.length === 1 ? I18n.t("guide.dock.apps.singular", "app") : I18n.t("guide.dock.apps.plural", "apps")) + ")"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(11)
                color: ThemeBackend.subtext0
            }

            ClickButton {
                implicitHeight: rootObj.s(32)
                horizontalPadding: rootObj.s(14)
                cornerRadius: ThemeBackend.borderRadius
                buttonText: I18n.t("guide.dock.apps.enter_edit", "Edit")
                buttonIcon: "󰏫"
                iconFontSize: rootObj.s(14)
                textFontSize: rootObj.s(12)
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                onClicked: card.tab.openDockAppPicker()
            }
        }

        bottomContent: ColumnLayout {
            Layout.fillWidth: true
            spacing: rootObj.s(8)

            GridLayout {
                id: appsGrid
                Layout.fillWidth: true
                columns: width < rootObj.s(500) ? 1 : 2
                rowSpacing: rootObj.s(8)
                columnSpacing: rootObj.s(8)
                visible: card.tab.dockApps.length > 0

                property real colWidth: Math.max(0, (width - columnSpacing * (columns - 1)) / columns)

                Repeater {
                    model: card.tab.dockApps
                    delegate: Rectangle {
                        id: appItemCard
                        required property var modelData
                        required property int index

                        Layout.preferredWidth: appsGrid.colWidth
                        Layout.maximumWidth: appsGrid.colWidth
                        Layout.fillWidth: false
                        Layout.preferredHeight: rootObj.s(48)
                        radius: ThemeBackend.borderRadius
                        color: appCardGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.55)

                        GlassFill {
                            id: appCardGlass
                            anchors.fill: parent
                            radius: parent.radius
                            tintColor: Qt.alpha(ThemeBackend.surface0, 0.55)
                            tintAmount: 0.25
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: rootObj.s(8)
                            anchors.rightMargin: rootObj.s(8)
                            spacing: rootObj.s(6)

                            Rectangle {
                                implicitWidth: rootObj.s(32)
                                implicitHeight: rootObj.s(32)
                                Layout.alignment: Qt.AlignVCenter
                                radius: Math.round(rootObj.s(32) * 0.28)
                                color: iconGlass.active ? "transparent" : ThemeBackend.surface0
                                clip: true

                                GlassFill {
                                    id: iconGlass
                                    anchors.fill: parent
                                    radius: parent.radius
                                    tintColor: ThemeBackend.surface0
                                    tintAmount: 0.25
                                }

                                Image {
                                    id: appCardIcon
                                    anchors.fill: parent
                                    anchors.margins: rootObj.s(4)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    smooth: true
                                    mipmap: true
                                    sourceSize: {
                                        let sz = Math.max(1, Math.ceil(rootObj.s(32) * (Screen.devicePixelRatio || 1)));
                                        return Qt.size(sz, sz);
                                    }
                                    property bool failedLoad: false

                                    visible: source !== "" && status === Image.Ready && !failedLoad && !AppMatcher.iconMissing(source)
                                    source: AppMatcher.iconSource(modelData.icon || "")

                                    onSourceChanged: failedLoad = false
                                    onStatusChanged: {
                                        if (status === Image.Error) failedLoad = true;
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !appCardIcon.visible
                                    text: modelData.name ? modelData.name.charAt(0).toUpperCase() : "?"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: rootObj.s(13)
                                    font.bold: true
                                    color: ThemeBackend.text
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: rootObj.s(1)

                                Text {
                                    text: modelData.name || modelData.desktop_id || "App"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: rootObj.s(12)
                                    font.bold: true
                                    color: ThemeBackend.text
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: modelData.comment || modelData.desktop_id || ""
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: rootObj.s(10)
                                    color: ThemeBackend.subtext0
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            IconButton {
                                visible: card.tab.dockApps.length > 1
                                enabled: appItemCard.index > 0
                                opacity: enabled ? 1.0 : 0.35
                                size: rootObj.s(24)
                                cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(6))
                                buttonIcon: "󰅁"
                                iconFontSize: rootObj.s(14)
                                accentColor: ThemeBackend.surface1
                                textColor: ThemeBackend.text
                                Layout.alignment: Qt.AlignVCenter
                                onClicked: card.tab.moveBarDockApp(appItemCard.index, appItemCard.index - 1)
                            }

                            IconButton {
                                visible: card.tab.dockApps.length > 1
                                enabled: appItemCard.index < card.tab.dockApps.length - 1
                                opacity: enabled ? 1.0 : 0.35
                                size: rootObj.s(24)
                                cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(6))
                                buttonIcon: "󰅂"
                                iconFontSize: rootObj.s(14)
                                accentColor: ThemeBackend.surface1
                                textColor: ThemeBackend.text
                                Layout.alignment: Qt.AlignVCenter
                                onClicked: card.tab.moveBarDockApp(appItemCard.index, appItemCard.index + 1)
                            }

                            DeleteButton {
                                size: rootObj.s(26)
                                cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                                iconFontSize: rootObj.s(14)
                                Layout.alignment: Qt.AlignVCenter
                                onClicked: card.tab.removeBarDockAppAt(appItemCard.index)
                            }
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: rootObj.s(36)
                visible: card.tab.dockApps.length === 0

                Text {
                    anchors.centerIn: parent
                    text: I18n.t("guide.bar.dock.apps.empty", "No applications configured for the bar dock")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(12)
                    color: ThemeBackend.subtext0
                }
            }
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_dock_icons_only"
        searchKeywords: "bar dock bardock icons only minimal transparent tiles boxes"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰀻"
        title: I18n.t("guide.dock.icons_only.title", "Icons only")
        description: I18n.t("guide.dock.icons_only.desc", "Hide the box behind each app and show only its icon")

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: card.tab.dockIconsOnly
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(val) { card.tab.setBarProp("dockIconsOnly", val); }
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_dock_scrolling"
        searchKeywords: "bar dock bardock scroll wheel touchpad pagination overflow items"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰍽"
        title: I18n.t("guide.dock.scrolling.title", "Enable element scrolling")
        description: I18n.t("guide.dock.scrolling.desc", "Limit visible elements and allow mouse wheel or touchpad scrolling")

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: card.tab.dockEnableScrolling
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(val) { card.tab.setBarProp("dockEnableScrolling", val); }
        }
    }

    SettingsRow {
        readonly property bool hideRow: !card.tab.dockEnableScrolling

        rootObj: card.rootObj
        settingId: "bar_dock_visible_elements"
        searchKeywords: "bar dock bardock visible items count limit scroll max icons"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰅫"
        title: I18n.t("guide.dock.visible_elements.title", "Visible elements")
        description: I18n.t("guide.dock.visible_elements.desc", "Number of dock items visible at the same time")
        visible: !hideRow
        searchable: !hideRow
        hiddenByConfig: hideRow

        NumberSelector {
            id: visibleElementsSelector
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: rootObj.s(120)
            implicitHeight: rootObj.s(32)
            from: 1
            to: 20
            stepSize: 1
            decimals: 0
            value: card.tab.dockVisibleElements
            baseColor: ThemeBackend.surface0
            accentColor: ThemeBackend.mauve
            buttonColor: ThemeBackend.surface1
            buttonTextColor: ThemeBackend.text
            textColor: ThemeBackend.text
            subTextColor: ThemeBackend.subtext0
            borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
            cornerRadius: ThemeBackend.borderRadius
            fontFamily: ThemeBackend.fontFamily
            fontPixelSize: rootObj.s(11)
            onValueChanged: {
                let v = Math.round(visibleElementsSelector.value);
                if (!isNaN(v) && v > 0 && card.tab.dockVisibleElements !== v) {
                    card.tab.setBarProp("dockVisibleElements", v);
                }
            }
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_dock_focus_running"
        searchKeywords: "bar dock bardock focus raise switch existing running window click activate"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󱂬"
        title: I18n.t("guide.dock.focus_running.title", "Focus existing window")
        description: I18n.t("guide.dock.focus_running.desc", "Clicking an app icon activates its open window instead of launching a new instance")

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: card.tab.dockFocusRunning
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(val) { card.tab.setBarProp("dockFocusRunning", val); }
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_dock_show_running_indicators"
        searchKeywords: "bar dock bardock running indicators dots pills open apps active"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰄯"
        title: I18n.t("guide.dock.show_running_indicators.title", "Running indicators")
        description: I18n.t("guide.dock.show_running_indicators.desc", "Show dot or pill indicators on open application icons")

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: card.tab.dockShowRunningIndicators
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(val) { card.tab.setBarProp("dockShowRunningIndicators", val); }
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_dock_show_running_apps"
        searchKeywords: "bar dock bardock running open unpinned apps taskbar windows"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰘓"
        title: I18n.t("guide.dock.show_running_apps.title", "Show open applications")
        description: I18n.t("guide.dock.show_running_apps.desc", "Display unpinned open applications in the dock")

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: card.tab.dockShowRunningApps
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(val) { card.tab.setBarProp("dockShowRunningApps", val); }
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_dock_running_scope"
        searchKeywords: "bar dock bardock scope filter monitor workspace output active windows"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰍹"
        title: I18n.t("guide.dock.running_scope.title", "Active window scope")
        description: I18n.t("guide.dock.running_scope.desc", "Filter running windows displayed and controlled by the dock")

        Dropdown {
            id: scopeDropdown
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: rootObj.s(220)
            implicitHeight: rootObj.s(32)
            options: [
                I18n.t("guide.dock.running_scope.auto", "Automatic (compositor default)"),
                I18n.t("guide.dock.running_scope.all", "All workspaces & monitors"),
                I18n.t("guide.dock.running_scope.output", "Current monitor only"),
                I18n.t("guide.dock.running_scope.workspace", "Active workspace only")
            ]
            currentIndex: {
                if (card.tab.dockRunningScope === "all") return 1;
                if (card.tab.dockRunningScope === "output") return 2;
                if (card.tab.dockRunningScope === "workspace") return 3;
                return 0;
            }
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface0
            hoverColor: ThemeBackend.surface1
            dropdownColor: ThemeBackend.surface0
            borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
            textColor: ThemeBackend.text
            activeTextColor: ThemeBackend.crust
            fontPixelSize: rootObj.s(11)
            onValueChanged: function(index, value) {
                let sc = "auto";
                if (index === 1) sc = "all";
                else if (index === 2) sc = "output";
                else if (index === 3) sc = "workspace";
                card.tab.setBarProp("dockRunningScope", sc);
            }
        }
    }
}
