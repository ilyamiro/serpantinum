pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"
import "../../plugins/PluginUtil.js" as Util

Rectangle {
    id: root

    property var rootObj: null
    property string pluginId: ""
    property string armed: ""
    property bool hasUpdate: false

    signal updateRequested()

    readonly property var info: PluginManager.plugins.find(plugin => plugin.id === root.pluginId) || null
    readonly property var context: (info && info.loaded) ? PluginManager.contextFor(pluginId) : null
    readonly property var permissions: info ? info.permissions : []
    readonly property bool removable: info !== null && info.source !== "bundled" && info.source !== "nix"
    readonly property bool unchecked: info !== null && !info.approved && (info.source === "github" || info.source === "url")
    readonly property bool revoked: info !== null && Boolean(info.revokedReason)
    readonly property bool formSettings: info !== null && info.settingsSchema.length > 0
    readonly property string website: {
        if (!info) return "";
        if (info.homepage !== "") return info.homepage;
        if (info.repo === "") return "";
        return info.repo.indexOf("://") >= 0 ? info.repo : "https://github.com/" + info.repo;
    }

    readonly property string origin: {
        if (!info) return "";
        let parts = [info.id, info.repo, String(info.commit).substring(0, 7)];
        if (info.source === "nix") parts.push(I18n.t("guide.plugins.managed_nix", "Managed by Nix"));
        if (info.source === "link") parts.push(I18n.t("guide.plugins.live_reload", "Live reload"));
        return parts.filter(part => part !== "").join("  •  ");
    }

    readonly property var contributions: {
        if (!info) return [];
        return [
            { key: "barModules", icon: "󰖲" },
            { key: "widgets", icon: "󰕰" },
            { key: "windows", icon: "󰖯" },
            { key: "popups", icon: "󰏌" },
            { key: "launcher", icon: "󰵆" },
            { key: "quickActions", icon: "󱐋" },
            { key: "settingsTabs", icon: "󰒓" },
            { key: "settingsCards", icon: "󰒓" },
            { key: "menuItems", icon: "󰍜" },
            { key: "ipc", icon: "󰘦" }
        ].filter(kind => info.contributions[kind.key].length > 0);
    }

    readonly property var windowNames: ({
        "system": I18n.t("widgets.system.name", "System controls"),
        "network": I18n.t("widgets.network.name", "Network settings"),
        "volume": I18n.t("widgets.volume.name", "Volume & audio"),
        "music": I18n.t("widgets.music.name", "Media player"),
        "wallpaper": I18n.t("widgets.wallpaper.name", "Wallpaper picker"),
        "desktop": I18n.t("guide.plugins.additions.desktop_menu", "Desktop menu"),
        "dock": I18n.t("guide.tabs.dock", "Dock"),
        "screenshot": I18n.t("guide.tabs.screenshot", "Screenshot")
    })

    function s(val) {
        return rootObj ? rootObj.s(val) : Math.round(Scaler.s(val));
    }

    function arm(kind) {
        armed = kind;
        armTimer.restart();
    }

    function removePlugin(purge) {
        armed = "";
        PluginManager.remove(pluginId, purge, function() {});
    }

    implicitHeight: column.implicitHeight + s(24)
    radius: ThemeBackend.borderRadius
    color: ThemeBackend.liquidGlass ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

    onPluginIdChanged: armed = ""

    GlassFill {
        anchors.fill: parent
        radius: parent.radius
        tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
        tintAmount: 0.25
    }

    Timer {
        id: armTimer
        interval: 3000
        onTriggered: root.armed = ""
    }

    component DetailRow: SettingsRow {
        rootObj: root.rootObj
        searchable: false
        wrapText: true
        bottomSpacing: 0
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
    }

    component SectionHeader: ColumnLayout {
        id: section
        property string title: ""
        property string description: ""

        Layout.fillWidth: true
        Layout.leftMargin: root.s(4)
        Layout.rightMargin: root.s(4)
        Layout.topMargin: root.s(10)
        Layout.bottomMargin: root.s(2)
        spacing: root.s(3)

        Text {
            Layout.fillWidth: true
            text: section.title
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(13)
            font.bold: true
            horizontalAlignment: I18n.textAlignment
            elide: Text.ElideRight
        }

        Text {
            Layout.fillWidth: true
            visible: text !== ""
            text: section.description
            color: ThemeBackend.subtext0
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(11)
            horizontalAlignment: I18n.textAlignment
            wrapMode: Text.Wrap
        }
    }

    component DetailButton: ClickButton {
        implicitHeight: root.s(32)
        horizontalPadding: root.s(12)
        enabled: !PluginManager.busy
        opacity: enabled ? 1.0 : 0.5
        textFontSize: root.s(12)
        accentColor: ThemeBackend.surface1
        textColor: ThemeBackend.text
        cornerRadius: ThemeBackend.borderRadius
    }

    ColumnLayout {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.s(12)
        spacing: root.s(6)

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: root.s(4)
            Layout.bottomMargin: root.s(6)
            layoutDirection: I18n.layoutDirection
            spacing: root.s(8)

            ColumnLayout {
                Layout.fillWidth: true
                spacing: root.s(3)

                Text {
                    Layout.fillWidth: true
                    text: root.info ? root.info.name : ""
                    textFormat: Text.PlainText
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(16)
                    font.bold: true
                    horizontalAlignment: I18n.textAlignment
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: root.info ? root.info.description : ""
                    textFormat: Text.PlainText
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(12)
                    horizontalAlignment: I18n.textAlignment
                    wrapMode: Text.Wrap
                }
            }

            DetailButton {
                visible: root.hasUpdate && !root.revoked
                buttonText: I18n.t("guide.plugins.update.button", "Update")
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                onClicked: root.updateRequested()
            }

            Toggle {
                visible: !root.revoked
                Binding on checked { value: root.info !== null && root.info.enabled }
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: function(val) { PluginManager.setEnabled(root.pluginId, val); }
            }
        }

        DetailRow {
            visible: root.revoked
            icon: "󰀦"
            iconTextColor: ThemeBackend.red
            title: I18n.t("guide.plugins.revoked_notice", "Not loaded, this plugin was revoked")
            titleColor: ThemeBackend.red
            description: root.revoked ? root.info.revokedReason : ""
        }

        DetailRow {
            visible: root.info !== null && root.info.problems.length > 0
            icon: "󰀦"
            iconTextColor: ThemeBackend.red
            title: I18n.t("guide.plugins.problems", "Problems")
            titleColor: ThemeBackend.red
            description: root.info ? root.info.problems.join("\n") : ""
        }

        DetailRow {
            visible: root.unchecked
            icon: "󰀦"
            iconTextColor: ThemeBackend.peach
            title: I18n.t("guide.plugins.badge.unchecked", "Unchecked")
            description: I18n.t("guide.plugins.unchecked_notice", "Not checked by Serpantinum. It can only be updated from the terminal") + ": serpantinum plugin update " + root.pluginId
        }

        SectionHeader {
            visible: root.info !== null && (root.info.settingsUrl !== "" || root.formSettings)
            title: I18n.t("guide.plugins.settings", "Plugin settings")
            description: root.context === null ? I18n.t("guide.plugins.settings_unavailable", "Enable the plugin to see its settings") : ""
        }

        PluginSettingsForm {
            Layout.fillWidth: true
            visible: root.formSettings && root.context !== null
            rootObj: root.rootObj
            context: root.context
            schema: root.formSettings ? root.info.settingsSchema : []
        }

        Loader {
            id: settingsLoader
            Layout.fillWidth: true
            visible: item !== null

            function sync() {
                if (root.info && root.info.settingsUrl !== "" && root.context !== null) {
                    setSource(root.info.settingsUrl, { plugin: root.context });
                } else {
                    source = "";
                }
            }

            Component.onCompleted: sync()

            Connections {
                target: root
                function onContextChanged() { settingsLoader.sync(); }
            }
        }

        SectionHeader {
            visible: root.permissions.length > 0
            title: I18n.t("guide.plugins.permissions", "Permissions")
            description: I18n.t("guide.plugins.popup.no_sandbox", "Plugins are not sandboxed. They run with your full access, and switching a permission off only turns off the shell's helper for it.")
        }

        GridLayout {
            Layout.fillWidth: true
            visible: root.permissions.length > 0
            columns: 2
            rowSpacing: root.s(6)
            columnSpacing: root.s(6)

            Repeater {
                model: root.permissions

                delegate: DetailRow {
                    id: permissionRow
                    required property var modelData

                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    stackBelowWidth: 0
                    icon: modelData.icon
                    title: modelData.known ? modelData.label : (I18n.t("guide.plugins.unknown_permission", "Unknown permission") + ": " + modelData.id)
                    description: modelData.description || ""

                    Toggle {
                        enabled: permissionRow.modelData.known
                        Binding on checked { value: permissionRow.modelData.granted }
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(val) { PluginManager.setPermission(root.pluginId, permissionRow.modelData.id, val); }
                    }
                }
            }
        }

        DetailRow {
            visible: root.info !== null && root.info.programs.length > 0
            icon: "󰆍"
            title: I18n.t("guide.plugins.programs.title", "Programs it uses")
            description: root.info ? Util.programText(root.info.programs, I18n.t("guide.plugins.programs.optional", "optional"), I18n.t("guide.plugins.programs.missing", "not installed")) : ""
        }

        SectionHeader {
            visible: additionRows.count > 0
            title: I18n.t("guide.plugins.additions.title", "In the shell's windows")
            description: I18n.t("guide.plugins.additions.desc", "Turn off the ones you don't want to see")
        }

        GridLayout {
            Layout.fillWidth: true
            visible: additionRows.count > 0
            columns: 2
            rowSpacing: root.s(6)
            columnSpacing: root.s(6)

            Repeater {
                id: additionRows
                model: root.info ? root.info.additions : []

                delegate: DetailRow {
                    id: additionRow
                    required property var modelData

                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    stackBelowWidth: 0
                    icon: modelData.icon
                    title: modelData.name
                    description: root.windowNames[modelData.window]

                    Toggle {
                        Binding on checked { value: additionRow.modelData.shown }
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(val) { PluginManager.setAdditionShown(root.pluginId, additionRow.modelData.id, val); }
                    }
                }
            }
        }

        SectionHeader {
            visible: root.contributions.length > 0
            title: I18n.t("guide.plugins.contributions", "Contributes")
        }

        GridLayout {
            Layout.fillWidth: true
            visible: root.contributions.length > 0
            columns: 2
            rowSpacing: root.s(6)
            columnSpacing: root.s(6)

            Repeater {
                model: root.contributions

                delegate: DetailRow {
                    required property var modelData

                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    stackBelowWidth: 0
                    icon: modelData.icon
                    title: I18n.t("guide.plugins.contrib." + modelData.key, modelData.key)
                    description: root.info ? root.info.contributions[modelData.key].join(", ") : ""
                }
            }
        }

        DetailRow {
            visible: root.info !== null
            icon: "󰀄"
            title: root.info ? root.info.authors.join(", ") : ""
            description: root.origin

            IconButton {
                visible: root.website !== ""
                size: root.s(32)
                cornerRadius: ThemeBackend.borderRadius
                buttonIcon: "󰖟"
                iconFontSize: root.s(15)
                accentColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                onClicked: Qt.openUrlExternally(root.website)
            }
        }

        Flow {
            Layout.fillWidth: true
            layoutDirection: I18n.layoutDirection
            spacing: root.s(6)

            DetailButton {
                visible: !root.revoked
                buttonText: I18n.t("guide.plugins.reload", "Reload")
                onClicked: PluginManager.reload(root.pluginId)
            }

            DetailButton {
                buttonText: I18n.t("guide.plugins.open_folder", "Open folder")
                onClicked: PluginManager.openFolder(root.pluginId)
            }

            DetailButton {
                buttonText: I18n.t("guide.plugins.open_log", "Open log")
                onClicked: PluginManager.openLog(root.pluginId)
            }

            DetailButton {
                visible: root.removable
                buttonText: root.armed === "remove" ? I18n.t("guide.plugins.confirm_click", "Click again to confirm") : I18n.t("guide.plugins.remove", "Remove")
                accentColor: root.armed === "remove" ? ThemeBackend.red : ThemeBackend.surface1
                textColor: root.armed === "remove" ? ThemeBackend.crust : ThemeBackend.red
                onClicked: {
                    if (root.armed === "remove") root.removePlugin(false);
                    else root.arm("remove");
                }
            }

            DetailButton {
                visible: root.removable
                buttonText: root.armed === "purge" ? I18n.t("guide.plugins.confirm_click", "Click again to confirm") : I18n.t("guide.plugins.remove_data", "Remove with data")
                accentColor: root.armed === "purge" ? ThemeBackend.red : ThemeBackend.surface1
                textColor: root.armed === "purge" ? ThemeBackend.crust : ThemeBackend.red
                onClicked: {
                    if (root.armed === "purge") root.removePlugin(true);
                    else root.arm("purge");
                }
            }
        }
    }
}
