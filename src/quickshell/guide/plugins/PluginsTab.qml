import QtQuick
import QtQuick.Layouts
import "../"
import "../../"
import "../../reusables"

GuideTab {
    id: pluginsTabRoot

    readonly property bool managerReady: typeof PluginManager !== "undefined"
    readonly property var pluginList: managerReady ? PluginManager.plugins : []
    readonly property bool busy: managerReady && PluginManager.busy
    readonly property string managerError: managerReady ? PluginManager.lastError : ""

    property string installSource: ""
    property string installError: ""
    property var updates: []
    property bool updatesChecked: false
    property string expandedId: ""

    function iconGlyph(info) {
        let icon = info.icon || "";
        return (icon !== "" && icon.indexOf(".") < 0 && icon.indexOf("/") < 0) ? icon : "󰏗";
    }

    function displayName(info) {
        let name = info.name || "";
        return (name === "" || name.charAt(0) === "@") ? info.id : name;
    }

    function plainText(value) {
        return (value && value.charAt(0) !== "@") ? value : "";
    }

    function updateFor(id) {
        for (let i = 0; i < updates.length; i++) {
            if (updates[i].id === id) return updates[i];
        }
        return null;
    }

    function checkUpdates() {
        if (!managerReady) return;
        PluginManager.checkUpdates(function(list, error) {
            updates = list || [];
            updatesChecked = list !== null;
            if (!list && error) installError = error;
        });
    }

    Flickable {
        anchors.fill: parent
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(8)
        contentHeight: pluginsCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: pluginsCol
            width: parent.width
            spacing: rootObj.s(6)

            Text {
                Layout.fillWidth: true
                Layout.leftMargin: rootObj.s(4)
                visible: pluginsTabRoot.managerError !== "" || pluginsTabRoot.installError !== ""
                text: pluginsTabRoot.installError !== "" ? pluginsTabRoot.installError : pluginsTabRoot.managerError
                color: ThemeBackend.red
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(12)
                wrapMode: Text.WordWrap
            }

            SettingsBlob {
                SettingsRow {
                    rootObj: pluginsTabRoot.rootObj
                    icon: "󰏗"
                    searchable: false
                    title: I18n.t("guide.plugins.install.title", "Install plugin")
                    description: I18n.t("guide.plugins.install.desc", "Enter a GitHub repository as owner/repo or owner/repo@ref")

                    Input {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(220)
                        implicitHeight: rootObj.s(32)
                        text: pluginsTabRoot.installSource
                        placeholderText: I18n.t("guide.plugins.install.placeholder", "owner/repo")
                        baseColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.text
                        subTextColor: ThemeBackend.subtext0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        onTextEdited: function(newText) { pluginsTabRoot.installSource = newText; }
                        onAccepted: function(finalText) {
                            pluginsTabRoot.installSource = finalText;
                            installFlow.start(pluginsTabRoot.installSource);
                        }
                    }

                    ClickButton {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitHeight: rootObj.s(32)
                        horizontalPadding: rootObj.s(14)
                        enabled: !pluginsTabRoot.busy && pluginsTabRoot.installSource.trim() !== ""
                        opacity: enabled ? 1.0 : 0.5
                        buttonText: I18n.t("guide.plugins.install.button", "Install")
                        buttonIcon: "󰇚"
                        iconFontSize: rootObj.s(15)
                        textFontSize: rootObj.s(12)
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        onClicked: installFlow.start(pluginsTabRoot.installSource)
                    }
                }

                PluginInstallFlow {
                    id: installFlow
                    rootObj: pluginsTabRoot.rootObj
                    onInstalled: pluginsTabRoot.installSource = ""
                }
            }

            SettingsBlob {
                SettingsRow {
                    rootObj: pluginsTabRoot.rootObj
                    icon: "󰏔"
                    searchable: false
                    title: I18n.t("guide.plugins.installed.title", "Installed plugins")
                    description: pluginsTabRoot.updatesChecked
                        ? (pluginsTabRoot.updates.length > 0
                            ? I18n.t("guide.plugins.update.available", { count: pluginsTabRoot.updates.length })
                            : I18n.t("guide.plugins.update.none", "All plugins are up to date"))
                        : I18n.t("guide.plugins.installed.count", { count: pluginsTabRoot.pluginList.length })

                    ClickButton {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitHeight: rootObj.s(32)
                        horizontalPadding: rootObj.s(14)
                        enabled: !pluginsTabRoot.busy
                        opacity: enabled ? 1.0 : 0.5
                        buttonText: I18n.t("guide.plugins.update.check", "Check for updates")
                        buttonIcon: "󰚰"
                        iconFontSize: rootObj.s(15)
                        textFontSize: rootObj.s(12)
                        accentColor: ThemeBackend.surface1
                        textColor: ThemeBackend.text
                        cornerRadius: ThemeBackend.borderRadius
                        onClicked: pluginsTabRoot.checkUpdates()
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.margins: rootObj.s(14)
                    visible: pluginsTabRoot.pluginList.length === 0
                    text: I18n.t("guide.plugins.installed.empty", "No plugins installed yet")
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(12)
                }

                Repeater {
                    model: pluginsTabRoot.pluginList

                    delegate: ColumnLayout {
                        id: pluginDelegate
                        required property var modelData
                        readonly property string pluginId: modelData.id
                        readonly property bool expanded: pluginsTabRoot.expandedId === pluginId
                        readonly property var pendingUpdate: pluginsTabRoot.updateFor(pluginId)
                        readonly property int problemCount: modelData.problems ? modelData.problems.length : 0

                        Layout.fillWidth: true
                        spacing: 0

                        SettingsRow {
                            rootObj: pluginsTabRoot.rootObj
                            searchable: false
                            clickable: true
                            showDivider: false
                            icon: pluginsTabRoot.iconGlyph(pluginDelegate.modelData)
                            title: pluginsTabRoot.displayName(pluginDelegate.modelData)
                            description: {
                                let parts = [pluginDelegate.modelData.version || ""];
                                parts.push(I18n.t("guide.plugins.source." + pluginDelegate.modelData.source, pluginDelegate.modelData.source));
                                if (pluginDelegate.problemCount > 0) parts.push(I18n.t("guide.plugins.problems_count", { count: pluginDelegate.problemCount }));
                                return parts.filter(function(p) { return p !== ""; }).join("  •  ");
                            }
                            onClicked: pluginsTabRoot.expandedId = pluginDelegate.expanded ? "" : pluginDelegate.pluginId

                            ClickButton {
                                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                visible: pluginDelegate.pendingUpdate !== null
                                implicitHeight: rootObj.s(30)
                                horizontalPadding: rootObj.s(12)
                                enabled: !pluginsTabRoot.busy
                                opacity: enabled ? 1.0 : 0.5
                                buttonText: I18n.t("guide.plugins.update.button", "Update")
                                buttonIcon: "󰚰"
                                iconFontSize: rootObj.s(14)
                                textFontSize: rootObj.s(11)
                                accentColor: ThemeBackend.mauve
                                textColor: ThemeBackend.crust
                                cornerRadius: ThemeBackend.borderRadius
                                onClicked: PluginManager.update(pluginDelegate.pluginId, function(ok, error) {
                                    if (ok) pluginsTabRoot.updates = pluginsTabRoot.updates.filter(function(u) { return u.id !== pluginDelegate.pluginId; });
                                    else pluginsTabRoot.installError = error;
                                })
                            }

                            Toggle {
                                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                checked: pluginDelegate.modelData.enabled
                                accentColor: ThemeBackend.mauve
                                baseColor: ThemeBackend.surface1
                                handleColor: ThemeBackend.crust
                                handleOffColor: ThemeBackend.text
                                onToggled: function(val) { PluginManager.setEnabled(pluginDelegate.pluginId, val); }
                            }
                        }

                        Loader {
                            id: detailsLoader
                            Layout.fillWidth: true
                            Layout.preferredHeight: item ? item.implicitHeight : 0
                            active: pluginDelegate.expanded
                            visible: active
                            sourceComponent: PluginDetails {
                                width: detailsLoader.width
                                rootObj: pluginsTabRoot.rootObj
                                pluginId: pluginDelegate.pluginId
                                hasUpdate: pluginDelegate.pendingUpdate !== null
                            }
                        }
                    }
                }
            }

            SettingsBlob {
                SettingsRow {
                    rootObj: pluginsTabRoot.rootObj
                    icon: "󰒲"
                    searchable: false
                    title: I18n.t("guide.plugins.safe.title", "Disable all plugins")
                    description: I18n.t("guide.plugins.safe.desc", "Load no plugins, useful when the shell misbehaves")

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: pluginsTabRoot.managerReady && PluginManager.globallyDisabled
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(val) { PluginManager.setGloballyDisabled(val); }
                    }
                }
            }
        }
    }
}
