pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../"
import "../../"
import "../../reusables"
import "../../plugins/Permissions.js" as Permissions

ColumnLayout {
    id: flow

    property var rootObj: null
    property string source: ""
    property var inspected: null
    property var revokedMap: ({})
    property string error: ""

    signal installed(string id)

    readonly property bool managerReady: typeof PluginManager !== "undefined"
    readonly property bool busy: managerReady && PluginManager.busy

    readonly property var inspectedPermissions: {
        let manifest = inspected ? inspected.manifest : null;
        return manifest && Array.isArray(manifest.permissions) ? manifest.permissions : [];
    }

    readonly property string inspectedTitle: {
        if (!inspected) return "";
        let manifest = inspected.manifest || {};
        let name = manifest.name || "";
        return ((name === "" || name.charAt(0) === "@") ? inspected.id : name) + "  " + (manifest.version || "");
    }

    readonly property string inspectedDescription: {
        let description = inspected ? ((inspected.manifest || {}).description || "") : "";
        return description.charAt(0) === "@" ? "" : description;
    }

    function s(val) {
        return rootObj ? rootObj.s(val) : Math.round(Scaler.s(val));
    }

    function permissionLabel(id) {
        let p = Permissions.find(id);
        return p ? I18n.t(p.labelKey, p.label) : id;
    }

    function permissionDesc(id) {
        let p = Permissions.find(id);
        return p ? I18n.t(p.descKey, p.desc) : I18n.t("guide.plugins.unknown_permission", "Unknown permission");
    }

    function permissionIcon(id) {
        let p = Permissions.find(id);
        return p ? p.icon : "󰋗";
    }

    function revokedIds() {
        let ids = [];
        for (let i = 0; i < inspectedPermissions.length; i++) {
            if (revokedMap[inspectedPermissions[i]]) ids.push(inspectedPermissions[i]);
        }
        return ids;
    }

    function setRevoked(id, revoked) {
        let map = Object.assign({}, revokedMap);
        map[id] = revoked;
        revokedMap = map;
    }

    function start(src) {
        let value = String(src || "").trim();
        if (value === "" || !managerReady) return;
        source = value;
        error = "";
        inspected = null;
        PluginManager.inspect(value, function(result, message) {
            if (!result) {
                flow.error = message || I18n.t("guide.plugins.install.failed", "Could not read the plugin");
                return;
            }
            let validation = result.validation;
            if (validation && validation.ok === false) {
                flow.error = (validation.errors || []).map(function(e) { return e.message; }).join("\n");
                return;
            }
            flow.revokedMap = ({});
            flow.inspected = result;
        });
    }

    function cancel() {
        inspected = null;
        error = "";
        revokedMap = ({});
    }

    function confirm() {
        if (!inspected || !managerReady) return;
        let base = source;
        let at = base.lastIndexOf("@");
        if (at > 0 && base.indexOf("/", at) < 0) base = base.substring(0, at);
        let id = inspected.id;
        PluginManager.install(base + "@" + inspected.commit, revokedIds(), function(ok, message) {
            if (!ok) {
                flow.error = message || I18n.t("guide.plugins.install.failed", "Could not read the plugin");
                return;
            }
            flow.cancel();
            flow.installed(id);
        });
    }

    Layout.fillWidth: true
    spacing: s(6)
    visible: inspected !== null || error !== ""

    Text {
        Layout.fillWidth: true
        Layout.leftMargin: flow.s(14)
        Layout.rightMargin: flow.s(14)
        visible: flow.error !== ""
        text: flow.error
        color: ThemeBackend.red
        font.family: ThemeBackend.fontFamily
        font.pixelSize: flow.s(12)
        wrapMode: Text.WordWrap
    }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: flow.s(14)
            Layout.rightMargin: flow.s(14)
            Layout.bottomMargin: flow.s(12)
            spacing: flow.s(8)
            visible: flow.inspected !== null

            Text {
                Layout.fillWidth: true
                text: flow.inspectedTitle
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: flow.s(14)
                font.bold: true
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: flow.inspectedDescription
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: flow.s(12)
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.fillWidth: true
                text: flow.inspected ? (I18n.t("guide.plugins.commit", "Commit") + ": " + String(flow.inspected.commit || "").substring(0, 7)) : ""
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: flow.s(11)
            }

            Text {
                Layout.fillWidth: true
                text: flow.inspectedPermissions.length > 0
                    ? I18n.t("guide.plugins.install.permissions", "This plugin asks for access to")
                    : I18n.t("guide.plugins.install.no_permissions", "This plugin asks for no permissions")
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: flow.s(12)
                font.bold: true
            }

            Repeater {
                model: flow.inspectedPermissions

                delegate: RowLayout {
                    id: permRow
                    required property string modelData
                    Layout.fillWidth: true
                    spacing: flow.s(10)

                    Text {
                        text: flow.permissionIcon(permRow.modelData)
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: flow.s(16)
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: flow.permissionLabel(permRow.modelData)
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: flow.s(12)
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: flow.permissionDesc(permRow.modelData)
                            color: ThemeBackend.subtext0
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: flow.s(11)
                            wrapMode: Text.WordWrap
                        }
                    }

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: !flow.revokedMap[permRow.modelData]
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(val) { flow.setRevoked(permRow.modelData, !val); }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: flow.s(8)

                Item { Layout.fillWidth: true }

                ClickButton {
                    implicitHeight: flow.s(32)
                    horizontalPadding: flow.s(14)
                    buttonText: I18n.t("guide.plugins.install.cancel", "Cancel")
                    textFontSize: flow.s(12)
                    accentColor: ThemeBackend.surface1
                    textColor: ThemeBackend.text
                    cornerRadius: ThemeBackend.borderRadius
                    onClicked: flow.cancel()
                }

                ClickButton {
                    implicitHeight: flow.s(32)
                    horizontalPadding: flow.s(14)
                    enabled: !flow.busy
                    opacity: enabled ? 1.0 : 0.5
                    buttonText: I18n.t("guide.plugins.install.confirm", "Confirm")
                    buttonIcon: "󰄬"
                    iconFontSize: flow.s(15)
                    textFontSize: flow.s(12)
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.crust
                    cornerRadius: ThemeBackend.borderRadius
                    onClicked: flow.confirm()
                }
            }
        }
}
