pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

ColumnLayout {
    id: root

    property var rootObj: null
    property string pluginId: ""
    property string armed: ""
    property bool permissionsOpen: false

    readonly property var info: PluginManager.plugins.find(plugin => plugin.id === root.pluginId) || null
    readonly property var context: (info && info.loaded) ? PluginManager.contextFor(pluginId) : null
    readonly property var permissions: info ? info.permissions : []
    readonly property bool removable: info !== null && info.source !== "bundled" && info.source !== "nix"
    readonly property bool unchecked: info !== null && !info.approved && (info.source === "github" || info.source === "url")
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

    readonly property string contributions: {
        if (!info) return "";
        return ["barModules", "widgets", "windows", "popups", "launcher", "quickActions", "menuItems", "ipc"]
            .filter(key => info.contributions[key].length > 0)
            .map(key => I18n.t("guide.plugins.contrib." + key, key) + ": " + info.contributions[key].join(", "))
            .join("\n");
    }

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

    spacing: s(6)

    Timer {
        id: armTimer
        interval: 3000
        onTriggered: root.armed = ""
    }

    component DetailRow: SettingsRow {
        rootObj: root.rootObj
        searchable: false
        wrapText: true
    }

    component DetailGroup: SettingsGroup {
        rootObj: root.rootObj
        searchable: false
        iconAccentColor: "transparent"
        iconTextColor: ThemeBackend.subtext0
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

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: root.s(260)
        visible: preview.ready
        radius: ThemeBackend.borderRadius
        color: ThemeBackend.mantle

        PluginPreview {
            id: preview
            anchors.centerIn: parent
            height: parent.height - root.s(24)
            width: Math.min(parent.width - root.s(24), height * aspect)
            source: root.info ? root.info.preview : ""
        }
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

    DetailGroup {
        visible: root.info !== null && (root.info.settingsUrl !== "" || root.formSettings)
        icon: "󰒓"
        title: I18n.t("guide.plugins.settings", "Plugin settings")
        description: root.context === null ? I18n.t("guide.plugins.settings_unavailable", "Enable the plugin to see its settings") : ""
        expanded: root.context !== null

        subSettings: [
            PluginSettingsForm {
                Layout.fillWidth: true
                visible: root.formSettings && root.context !== null
                rootObj: root.rootObj
                context: root.context
                schema: root.formSettings ? root.info.settingsSchema : []
            },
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
        ]
    }

    DetailGroup {
        visible: root.permissions.length > 0
        icon: "󰒃"
        title: I18n.t("guide.plugins.permissions", "Permissions")
        description: root.permissions.filter(permission => permission.granted).length + "/" + root.permissions.length
        expanded: root.permissionsOpen

        FlipIcon {
            size: root.s(32)
            cornerRadius: ThemeBackend.borderRadius
            accentColor: ThemeBackend.surface0
            iconColor: ThemeBackend.subtext0
            autoToggle: false
            flipped: root.permissionsOpen
            onClicked: root.permissionsOpen = !root.permissionsOpen
        }

        subSettings: Repeater {
            model: root.permissions

            delegate: DetailRow {
                id: permissionRow
                required property var modelData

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
        visible: root.contributions !== ""
        icon: "󰏗"
        title: I18n.t("guide.plugins.contributions", "Contributes")
        description: root.contributions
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
        Layout.topMargin: root.s(4)
        layoutDirection: I18n.layoutDirection
        spacing: root.s(6)

        DetailButton {
            visible: root.info !== null && !root.info.revokedReason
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
