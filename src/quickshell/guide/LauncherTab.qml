import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../"
import "../reusables"
import "../launcher/SearchProviders.js" as SearchProviders
import "plugins"

GuideTab {
    id: launcherTabRoot

    ConfigSection {
        id: launcherCfg
        section: "launcher"
        defaults: ({
            "position": "top",
            "width": 600,
            "itemCount": 6,
            "terminalCommand": "kitty -e",
            "smartRanking": true,
            "searchProvider": SearchProviders.DEFAULT_ID,
            "appLayout": "list",
            "gridShowNames": true,
            "gridRows": 3,
            "gridColumns": 5
        })
    }

    readonly property string currentPosition: String(launcherCfg.values.position !== undefined ? launcherCfg.values.position : "top")
    readonly property int currentWidth: Number(launcherCfg.values.width !== undefined ? launcherCfg.values.width : 600)
    readonly property int currentItemCount: Number(launcherCfg.values.itemCount !== undefined ? launcherCfg.values.itemCount : 6)
    readonly property string currentTerminalCommand: String(launcherCfg.values.terminalCommand !== undefined ? launcherCfg.values.terminalCommand : "kitty -e")
    readonly property bool currentSmartRanking: Boolean(launcherCfg.values.smartRanking !== undefined ? launcherCfg.values.smartRanking : true)
    readonly property string currentSearchProvider: String(launcherCfg.values.searchProvider !== undefined ? launcherCfg.values.searchProvider : SearchProviders.DEFAULT_ID)
    readonly property string currentAppLayout: String(launcherCfg.values.appLayout !== undefined ? launcherCfg.values.appLayout : "list")
    readonly property bool currentGridShowNames: Boolean(launcherCfg.values.gridShowNames !== undefined ? launcherCfg.values.gridShowNames : true)
    readonly property int currentGridRows: Number(launcherCfg.values.gridRows !== undefined ? launcherCfg.values.gridRows : 3)
    readonly property int currentGridColumns: Number(launcherCfg.values.gridColumns !== undefined ? launcherCfg.values.gridColumns : 5)
    readonly property bool isGridLayout: currentAppLayout === "grid"

    onVisibleChanged: {
        if (!visible) {
            launcherCfg.flush();
            if (posDropdown.isOpen) posDropdown.closePopup();
            if (searchDropdown.isOpen) searchDropdown.closePopup();
            if (layoutDropdown.isOpen) layoutDropdown.closePopup();
        }
    }

    GuideScrollView {
        rootObj: launcherTabRoot.rootObj

        SettingsSection {
            title: I18n.t("guide.sections.placement", "Size and position")

            SettingsBlob {
                SettingsRow {
                    rootObj: launcherTabRoot.rootObj
                    settingId: "launcher_position"
                    searchKeywords: "launcher position edge side top bottom left right center placement"
                    icon: "󰍹"
                    title: I18n.t("guide.launcher.position.title", "Screen position")
                    description: I18n.t("guide.launcher.position.desc", "Select which screen edge the launcher attaches to")

                    Dropdown {
                        id: posDropdown
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(180)
                        implicitHeight: rootObj.s(32)
                        options: [
                            I18n.t("guide.launcher.position.top", "Top"),
                            I18n.t("guide.launcher.position.bottom", "Bottom"),
                            I18n.t("guide.launcher.position.left", "Left"),
                            I18n.t("guide.launcher.position.right", "Right"),
                            I18n.t("guide.launcher.position.center", "Center")
                        ]
                        currentIndex: {
                            if (launcherTabRoot.currentPosition === "bottom") return 1;
                            if (launcherTabRoot.currentPosition === "left") return 2;
                            if (launcherTabRoot.currentPosition === "right") return 3;
                            if (launcherTabRoot.currentPosition === "center") return 4;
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
                            let pos = "top";
                            if (index === 1) pos = "bottom";
                            else if (index === 2) pos = "left";
                            else if (index === 3) pos = "right";
                            else if (index === 4) pos = "center";
                            launcherCfg.set("position", pos);
                        }
                    }
                }

                SettingsRow {
                    rootObj: launcherTabRoot.rootObj
                    settingId: "launcher_width"
                    searchKeywords: "launcher width size pixels horizontal window"
                    icon: "󰘖"
                    title: I18n.t("guide.launcher.width.title", "Launcher width")
                    description: I18n.t("guide.launcher.width.desc", "Total width of the launcher window in pixels")

                    NumberSelector {
                        id: widthSelector
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(150)
                        implicitHeight: rootObj.s(32)
                        from: 320
                        to: 1400
                        stepSize: 10
                        decimals: 0
                        suffix: "px"
                        value: launcherTabRoot.currentWidth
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
                        onValueChanged: function(val) {
                            let num = (typeof val === "number" && !isNaN(val)) ? val : value;
                            let rounded = Math.round(num);
                            if (!isNaN(rounded) && rounded >= 320 && rounded <= 1400 && launcherTabRoot.currentWidth !== rounded) {
                                launcherCfg.setDebounced("width", rounded, 150);
                            }
                        }
                        onTriggered: {
                            launcherCfg.set("width", Math.round(widthSelector.value));
                        }
                    }
                }

                SettingsRow {
                    rootObj: launcherTabRoot.rootObj
                    settingId: "launcher_visible_items"
                    searchKeywords: "launcher visible items rows count results list height"
                    icon: "󰅫"
                    title: I18n.t("guide.launcher.items.title", "Visible items")
                    description: I18n.t("guide.launcher.items.desc", "Number of search results displayed simultaneously")

                    NumberSelector {
                        id: itemsSelector
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(150)
                        implicitHeight: rootObj.s(32)
                        from: 3
                        to: 15
                        stepSize: 1
                        decimals: 0
                        value: launcherTabRoot.currentItemCount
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
                        onValueChanged: function(val) {
                            let num = (typeof val === "number" && !isNaN(val)) ? val : value;
                            let rounded = Math.round(num);
                            if (!isNaN(rounded) && rounded >= 3 && rounded <= 15 && launcherTabRoot.currentItemCount !== rounded) {
                                launcherCfg.setDebounced("itemCount", rounded, 150);
                            }
                        }
                        onTriggered: {
                            launcherCfg.set("itemCount", Math.round(itemsSelector.value));
                        }
                    }
                }
            }

            SettingsBlob {
                SettingsGroup {
                    rootObj: launcherTabRoot.rootObj
                    settingId: "launcher_app_layout"
                    searchKeywords: "launcher apps layout list grid view style icons tiles"
                    icon: "󰕰"
                    title: I18n.t("guide.launcher.layout.title", "Apps layout")
                    description: I18n.t("guide.launcher.layout.desc", "Show apps as a list or as a grid of icons")
                    expanded: launcherTabRoot.isGridLayout
                    forceOpen: gridNamesRow.tempVisible || gridSizeRow.tempVisible

                    Dropdown {
                        id: layoutDropdown
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(180)
                        implicitHeight: rootObj.s(32)
                        options: [
                            I18n.t("guide.launcher.layout.list", "List"),
                            I18n.t("guide.launcher.layout.grid", "Grid")
                        ]
                        currentIndex: launcherTabRoot.isGridLayout ? 1 : 0
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface0
                        hoverColor: ThemeBackend.surface1
                        dropdownColor: ThemeBackend.surface0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        textColor: ThemeBackend.text
                        activeTextColor: ThemeBackend.crust
                        fontPixelSize: rootObj.s(11)
                        onValueChanged: function(index, value) {
                            launcherCfg.set("appLayout", index === 1 ? "grid" : "list");
                        }
                    }

                    subSettings: [
                        RevealableSettingsRow {
                            id: gridNamesRow
                            rootObj: launcherTabRoot.rootObj
                            settingId: "launcher_grid_show_names"
                            searchKeywords: "launcher grid app names labels titles icons only text"
                            icon: "󰗴"
                            title: I18n.t("guide.launcher.grid_names.title", "Show app names")
                            description: I18n.t("guide.launcher.grid_names.desc", "Display names under icons in the grid, or show icons only")
                            pinToParent: false
                            revealWhenClosed: !launcherTabRoot.isGridLayout

                            Toggle {
                                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                checked: launcherTabRoot.currentGridShowNames
                                accentColor: ThemeBackend.mauve
                                baseColor: ThemeBackend.surface1
                                handleColor: ThemeBackend.crust
                                handleOffColor: ThemeBackend.text
                                onToggled: function(val) {
                                    launcherCfg.set("gridShowNames", val);
                                }
                            }
                        },

                        RevealableSettingsRow {
                            id: gridSizeRow
                            rootObj: launcherTabRoot.rootObj
                            settingId: "launcher_grid_size"
                            searchKeywords: "launcher grid size rows columns vertical horizontal dimensions"
                            icon: "󰋁"
                            title: I18n.t("guide.launcher.grid_size.title", "Grid size")
                            description: I18n.t("guide.launcher.grid_size.desc", "Number of rows and columns in the apps grid")
                            pinToParent: false
                            revealWhenClosed: !launcherTabRoot.isGridLayout

                            RowLayout {
                                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                spacing: rootObj.s(8)

                                NumberSelector {
                                    id: gridRowsSelector
                                    implicitWidth: rootObj.s(110)
                                    implicitHeight: rootObj.s(32)
                                    from: 1
                                    to: 10
                                    stepSize: 1
                                    decimals: 0
                                    value: launcherTabRoot.currentGridRows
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
                                    onValueChanged: function(val) {
                                        let num = (typeof val === "number" && !isNaN(val)) ? val : value;
                                        let rounded = Math.round(num);
                                        if (!isNaN(rounded) && rounded >= 1 && rounded <= 10 && launcherTabRoot.currentGridRows !== rounded) {
                                            launcherCfg.setDebounced("gridRows", rounded, 150);
                                        }
                                    }
                                    onTriggered: {
                                        launcherCfg.set("gridRows", Math.round(gridRowsSelector.value));
                                    }
                                }

                                Text {
                                    text: "×"
                                    color: ThemeBackend.subtext0
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: rootObj.s(13)
                                }

                                NumberSelector {
                                    id: gridColumnsSelector
                                    implicitWidth: rootObj.s(110)
                                    implicitHeight: rootObj.s(32)
                                    from: 1
                                    to: 12
                                    stepSize: 1
                                    decimals: 0
                                    value: launcherTabRoot.currentGridColumns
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
                                    onValueChanged: function(val) {
                                        let num = (typeof val === "number" && !isNaN(val)) ? val : value;
                                        let rounded = Math.round(num);
                                        if (!isNaN(rounded) && rounded >= 1 && rounded <= 12 && launcherTabRoot.currentGridColumns !== rounded) {
                                            launcherCfg.setDebounced("gridColumns", rounded, 150);
                                        }
                                    }
                                    onTriggered: {
                                        launcherCfg.set("gridColumns", Math.round(gridColumnsSelector.value));
                                    }
                                }
                            }
                        }
                    ]
                }
            }

            SettingsBlob {
            }
        }

        SettingsSection {
            title: I18n.t("guide.sections.search", "Searching and opening")

            SettingsBlob {
                SettingsRow {
                    rootObj: launcherTabRoot.rootObj
                    settingId: "launcher_smart_ranking"
                    searchKeywords: "launcher smart rank frequency recency frecency sort usage apps"
                    icon: "󰓥"
                    title: I18n.t("guide.launcher.smart_ranking.title", "Smart rank by usage")
                    description: I18n.t("guide.launcher.smart_ranking.desc", "Rank apps and widgets based on usage frequency and recency")

                    Toggle {
                        id: smartRankToggle
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: launcherTabRoot.currentSmartRanking
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(val) {
                            launcherCfg.set("smartRanking", val);
                        }
                    }
                }

                SettingsRow {
                    rootObj: launcherTabRoot.rootObj
                    settingId: "launcher_terminal_command"
                    searchKeywords: "launcher terminal command shell kitty alacritty foot wezterm ghostty exec run"
                    icon: "󰆍"
                    title: I18n.t("guide.launcher.terminal.title", "Terminal command")
                    description: I18n.t("guide.launcher.terminal.desc", "Command prefix used for > executions (e.g. kitty -e, alacritty -e, foot -e)")

                    Input {
                        id: terminalInput
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(220)
                        implicitHeight: rootObj.s(32)
                        text: launcherTabRoot.currentTerminalCommand
                        placeholderText: "kitty -e"
                        baseColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.text
                        subTextColor: ThemeBackend.subtext0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        onTextEdited: function(newText) {
                            launcherCfg.setDebounced("terminalCommand", newText, 150);
                        }
                        onAccepted: function(finalText) {
                            launcherCfg.set("terminalCommand", finalText);
                        }
                        onHasFocusChanged: {
                            if (!hasFocus) launcherCfg.flush();
                        }
                    }
                }

                SettingsRow {
                    rootObj: launcherTabRoot.rootObj
                    settingId: "launcher_search_provider"
                    searchKeywords: "launcher web search engine browser google duckduckgo bing kagi query"
                    icon: "󰖟"
                    title: I18n.t("guide.launcher.search.title", "Web search provider")
                    description: I18n.t("guide.launcher.search.desc", "Search engine used when a query starts with ?")

                    Dropdown {
                        id: searchDropdown
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(180)
                        implicitHeight: rootObj.s(32)
                        options: SearchProviders.names()
                        currentIndex: SearchProviders.indexOf(launcherTabRoot.currentSearchProvider)
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface0
                        hoverColor: ThemeBackend.surface1
                        dropdownColor: ThemeBackend.surface0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        textColor: ThemeBackend.text
                        activeTextColor: ThemeBackend.crust
                        fontPixelSize: rootObj.s(11)
                        onValueChanged: function(index, value) {
                            let id = SearchProviders.PROVIDERS[index].id;
                            launcherCfg.set("searchProvider", id);
                        }
                    }
                }
            }
        }

        PluginCards { page: "launcher"; tab: launcherTabRoot }

        ClickButton {
            Layout.alignment: I18n.rtl ? Qt.AlignLeft : Qt.AlignRight
            Layout.topMargin: rootObj.s(4)
            Layout.rightMargin: rootObj.s(4)
            Layout.leftMargin: rootObj.s(4)
            implicitHeight: rootObj.s(36)
            horizontalPadding: rootObj.s(16)
            buttonText: I18n.t("guide.launcher.test", "Open launcher")
            buttonIcon: "󰵆"
            iconFontSize: rootObj.s(16)
            textFontSize: rootObj.s(12)
            accentColor: ThemeBackend.mauve
            textColor: ThemeBackend.crust
            cornerRadius: ThemeBackend.borderRadius
            onClicked: ShellRouter.toggle("launcher")
        }
    }
}
