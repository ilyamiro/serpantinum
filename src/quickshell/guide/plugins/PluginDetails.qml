pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"

Item {
    id: root

    property var rootObj: null
    property string pluginId: ""
    property bool hasUpdate: false
    property string armed: ""

    readonly property bool managerReady: typeof PluginManager !== "undefined"
    readonly property var info: {
        if (!managerReady) return null;
        let list = PluginManager.plugins;
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === pluginId) return list[i];
        }
        return null;
    }
    readonly property var context: (info && info.loaded) ? PluginManager.contextFor(pluginId) : null
    readonly property bool busy: managerReady && PluginManager.busy
    readonly property bool removable: info !== null && info.source !== "bundled" && info.source !== "nix"
    readonly property bool updatable: info !== null && (info.source === "github" || info.source === "url")
    readonly property string description: (info && info.description && info.description.charAt(0) !== "@") ? info.description : ""

    readonly property var contributionRows: {
        let rows = [];
        if (!info || !info.contributions) return rows;
        let keys = ["barModules", "widgets", "windows", "popups", "launcher", "quickActions", "menuItems", "ipc"];
        for (let i = 0; i < keys.length; i++) {
            let list = info.contributions[keys[i]];
            if (Array.isArray(list) && list.length > 0) {
                rows.push({ key: keys[i], text: list.join(", ") });
            }
        }
        return rows;
    }

    function s(val) {
        return rootObj ? rootObj.s(val) : Math.round(Scaler.s(val));
    }

    function arm(kind) {
        armed = kind;
        armTimer.restart();
    }

    function removePlugin(purge) {
        PluginManager.remove(pluginId, purge, function() {});
    }

    implicitHeight: detailsCol.implicitHeight + s(14) * 2

    Timer {
        id: armTimer
        interval: 3000
        onTriggered: root.armed = ""
    }

    component DetailButton: ClickButton {
        implicitHeight: root.s(30)
        horizontalPadding: root.s(12)
        enabled: !root.busy
        opacity: enabled ? 1.0 : 0.5
        iconFontSize: root.s(14)
        textFontSize: root.s(11)
        accentColor: ThemeBackend.surface1
        textColor: ThemeBackend.text
        cornerRadius: ThemeBackend.borderRadius
    }

    component DetailText: Text {
        Layout.fillWidth: true
        color: ThemeBackend.subtext0
        font.family: ThemeBackend.fontFamily
        font.pixelSize: root.s(11)
        wrapMode: Text.WordWrap
    }

    ColumnLayout {
        id: detailsCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.s(14)
        spacing: root.s(8)

        DetailText {
            visible: root.description !== ""
            text: root.description
            color: ThemeBackend.text
            font.pixelSize: root.s(12)
        }

        DetailText {
            visible: root.info !== null && Boolean(root.info.repo)
            text: I18n.t("guide.plugins.repo", "Repository") + ": " + (root.info && root.info.repo ? root.info.repo : "")
        }

        DetailText {
            visible: root.info !== null && Boolean(root.info.commit)
            text: I18n.t("guide.plugins.commit", "Commit") + ": " + (root.info && root.info.commit ? String(root.info.commit).substring(0, 7) : "")
        }

        DetailText {
            visible: root.info !== null && root.info.problems.length > 0
            text: root.info ? (I18n.t("guide.plugins.problems", "Problems") + ":\n" + root.info.problems.join("\n")) : ""
            color: ThemeBackend.red
        }

        Text {
            Layout.fillWidth: true
            visible: root.contributionRows.length > 0
            text: I18n.t("guide.plugins.contributions", "Contributes")
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            font.bold: true
        }

        Repeater {
            model: root.contributionRows

            delegate: DetailText {
                required property var modelData
                text: I18n.t("guide.plugins.contrib." + modelData.key, modelData.key) + ": " + modelData.text
            }
        }

        DetailText {
            visible: root.info !== null && root.info.source === "nix"
            text: I18n.t("guide.plugins.managed_nix", "Managed by Nix")
        }

        Text {
            Layout.fillWidth: true
            visible: root.info !== null && root.info.permissions.length > 0
            text: I18n.t("guide.plugins.permissions", "Permissions")
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            font.bold: true
        }

        Repeater {
            model: root.info ? root.info.permissions : []

            delegate: RowLayout {
                id: permRow
                required property var modelData
                Layout.fillWidth: true
                spacing: root.s(10)

                Text {
                    text: permRow.modelData.icon || "󰋗"
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(16)
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: permRow.modelData.known ? permRow.modelData.label : (I18n.t("guide.plugins.unknown_permission", "Unknown permission") + ": " + permRow.modelData.id)
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(12)
                        elide: Text.ElideRight
                    }

                    DetailText {
                        visible: text !== ""
                        text: permRow.modelData.description || ""
                    }
                }

                Toggle {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    enabled: permRow.modelData.known
                    checked: permRow.modelData.granted
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface1
                    handleColor: ThemeBackend.crust
                    handleOffColor: ThemeBackend.text
                    onToggled: function(val) { PluginManager.setPermission(root.pluginId, permRow.modelData.id, val); }
                }
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.s(8)

            DetailButton {
                visible: root.updatable && root.hasUpdate
                buttonText: I18n.t("guide.plugins.update.button", "Update")
                buttonIcon: "󰚰"
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                onClicked: PluginManager.update(root.pluginId, function() {})
            }

            DetailButton {
                buttonText: I18n.t("guide.plugins.reload", "Reload")
                buttonIcon: "󰑓"
                onClicked: PluginManager.reload(root.pluginId)
            }

            DetailButton {
                buttonText: I18n.t("guide.plugins.open_folder", "Open folder")
                buttonIcon: "󰉋"
                onClicked: PluginManager.openFolder(root.pluginId)
            }

            DetailButton {
                buttonText: I18n.t("guide.plugins.open_log", "Open log")
                buttonIcon: "󰷐"
                onClicked: PluginManager.openLog(root.pluginId)
            }

            DetailButton {
                visible: root.removable
                buttonText: root.armed === "remove" ? I18n.t("guide.plugins.confirm_click", "Click again to confirm") : I18n.t("guide.plugins.remove", "Remove")
                buttonIcon: "󰆴"
                accentColor: root.armed === "remove" ? ThemeBackend.red : ThemeBackend.surface1
                textColor: root.armed === "remove" ? ThemeBackend.crust : ThemeBackend.text
                onClicked: {
                    if (root.armed === "remove") root.removePlugin(false);
                    else root.arm("remove");
                }
            }

            DetailButton {
                visible: root.removable
                buttonText: root.armed === "purge" ? I18n.t("guide.plugins.confirm_click", "Click again to confirm") : I18n.t("guide.plugins.remove_data", "Remove with data")
                buttonIcon: "󰩹"
                accentColor: root.armed === "purge" ? ThemeBackend.red : ThemeBackend.surface1
                textColor: root.armed === "purge" ? ThemeBackend.crust : ThemeBackend.text
                onClicked: {
                    if (root.armed === "purge") root.removePlugin(true);
                    else root.arm("purge");
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: root.info !== null && root.info.settingsUrl !== ""
            text: I18n.t("guide.plugins.settings", "Plugin settings")
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            font.bold: true
        }

        DetailText {
            visible: root.info !== null && root.info.settingsUrl !== "" && root.context === null
            text: I18n.t("guide.plugins.settings_unavailable", "Enable the plugin to see its settings")
        }

        Loader {
            id: settingsLoader
            Layout.fillWidth: true
            Layout.preferredHeight: item ? item.implicitHeight : 0
            visible: item !== null

            function sync() {
                if (root.info && root.info.settingsUrl !== "" && root.context !== null) {
                    setSource(root.info.settingsUrl, { plugin: root.context });
                } else {
                    source = "";
                }
            }

            onLoaded: item.width = Qt.binding(function() { return settingsLoader.width; })
            Component.onCompleted: sync()

            Connections {
                target: root
                function onContextChanged() { settingsLoader.sync(); }
            }
        }
    }
}
