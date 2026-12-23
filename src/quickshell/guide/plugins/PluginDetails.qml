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

    signal updateRequested(string pluginId)

    readonly property var info: PluginManager.plugins.find(plugin => plugin.id === root.pluginId) || null
    readonly property var context: (info && info.loaded) ? PluginManager.contextFor(pluginId) : null
    readonly property bool busy: PluginManager.busy
    readonly property bool removable: info !== null && info.source !== "bundled" && info.source !== "nix"
    readonly property bool unchecked: info !== null && !info.approved && (info.source === "github" || info.source === "url")
    readonly property bool revoked: info !== null && Boolean(info.revokedReason)
    readonly property bool formSettings: info !== null && info.settingsSchema !== undefined && info.settingsSchema.length > 0
    readonly property string description: (info && info.description && info.description.charAt(0) !== "@") ? info.description : ""
    readonly property var sensitivePermissions: ["exec", "power", "shell-settings"]

    readonly property int grantedPermissionCount: {
        if (!info || !Array.isArray(info.permissions)) return 0;
        let n = 0;
        for (let i = 0; i < info.permissions.length; i++) {
            if (info.permissions[i].granted) n++;
        }
        return n;
    }

    readonly property var metaChips: {
        let chips = [];
        if (!info) return chips;
        chips.push({ icon: "󰘦", label: info.id, url: "", tint: "neutral" });
        if (Array.isArray(info.authors) && info.authors.length > 0) {
            chips.push({ icon: "󰀄", label: info.authors.join(", "), url: "", tint: "neutral" });
        }
        if (info.repo) {
            let repoUrl = info.repo.indexOf("://") >= 0 ? info.repo : ("https://github.com/" + info.repo);
            chips.push({ icon: "󰊤", label: info.repo, url: repoUrl, tint: "neutral" });
        }
        if (info.commit) {
            chips.push({ icon: "󰜘", label: String(info.commit).substring(0, 7), url: "", tint: "neutral" });
        }
        if (info.homepage) {
            let clean = String(info.homepage).replace(/^https?:\/\//, "").replace(/\/$/, "");
            chips.push({ icon: "󰖟", label: clean, url: info.homepage, tint: "neutral" });
        }
        if (info.source === "nix") {
            chips.push({ icon: "󱄅", label: I18n.t("guide.plugins.managed_nix", "Managed by Nix"), url: "", tint: "blue" });
        } else if (info.source === "link") {
            chips.push({ icon: "󰑓", label: I18n.t("guide.plugins.live_reload", "Live reload"), url: "", tint: "green" });
        }
        return chips;
    }

    readonly property var contributionRows: {
        let rows = [];
        if (!info || !info.contributions) return rows;
        let defs = [
            { key: "barModules", icon: "󰖲" },
            { key: "widgets", icon: "󰕰" },
            { key: "windows", icon: "󰖯" },
            { key: "popups", icon: "󰏌" },
            { key: "launcher", icon: "󰵆" },
            { key: "quickActions", icon: "󱐋" },
            { key: "menuItems", icon: "󰍜" },
            { key: "ipc", icon: "󰘦" }
        ];
        for (let i = 0; i < defs.length; i++) {
            let list = info.contributions[defs[i].key];
            if (Array.isArray(list) && list.length > 0) {
                rows.push({ key: defs[i].key, icon: defs[i].icon, text: list.join(", ") });
            }
        }
        return rows;
    }

    function s(val) {
        return rootObj ? rootObj.s(val) : Math.round(Scaler.s(val));
    }

    function isSensitive(id) {
        return sensitivePermissions.indexOf(id) >= 0;
    }

    function arm(kind) {
        armed = kind;
        armTimer.restart();
    }

    function removePlugin(purge) {
        armed = "";
        PluginManager.remove(pluginId, purge, function() {});
    }

    implicitHeight: detailsCol.implicitHeight + s(24)

    Timer {
        id: armTimer
        interval: 3000
        onTriggered: root.armed = ""
    }

    component SectionLabel: Text {
        Layout.fillWidth: true
        color: ThemeBackend.subtext1
        font.family: ThemeBackend.fontFamily
        font.pixelSize: root.s(11)
        font.bold: true
        horizontalAlignment: I18n.textAlignment
    }

    component DetailButton: ClickButton {
        implicitHeight: root.s(30)
        horizontalPadding: root.s(12)
        enabled: !root.busy
        opacity: enabled ? 1.0 : 0.5
        iconFontSize: root.s(14)
        textFontSize: root.s(11)
        accentColor: ThemeBackend.surface0
        textColor: ThemeBackend.text
        cornerRadius: Math.min(ThemeBackend.borderRadius, root.s(8))
    }

    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.s(12)
        anchors.rightMargin: root.s(12)
        height: 1
        color: Qt.alpha(ThemeBackend.surface2, 0.35)
    }

    ColumnLayout {
        id: detailsCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: root.s(12)
        anchors.rightMargin: root.s(12)
        anchors.topMargin: root.s(12)
        spacing: root.s(10)

        Text {
            Layout.fillWidth: true
            visible: root.description !== ""
            text: root.description
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            horizontalAlignment: I18n.textAlignment
            wrapMode: Text.WordWrap
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.s(6)
            visible: root.metaChips.length > 0

            Repeater {
                model: root.metaChips

                delegate: Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool clickable: modelData.url !== ""

                    implicitWidth: Math.min(chipRow.implicitWidth + root.s(14), detailsCol.width)
                    implicitHeight: root.s(24)
                    radius: root.s(6)
                    color: {
                        if (modelData.tint === "blue") return Qt.alpha(ThemeBackend.blue, 0.14);
                        if (modelData.tint === "green") return Qt.alpha(ThemeBackend.green, 0.14);
                        return (clickable && chipMa.containsMouse)
                            ? Qt.alpha(ThemeBackend.surface2, 0.55)
                            : Qt.alpha(ThemeBackend.surface0, 0.6);
                    }

                    Behavior on color { ColorAnimation { duration: 120 } }

                    RowLayout {
                        id: chipRow
                        layoutDirection: I18n.layoutDirection
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: root.s(7)
                        anchors.rightMargin: root.s(7)
                        spacing: root.s(5)

                        Text {
                            text: chip.modelData.icon
                            color: {
                                if (chip.modelData.tint === "blue") return ThemeBackend.blue;
                                if (chip.modelData.tint === "green") return ThemeBackend.green;
                                return chip.clickable ? ThemeBackend.mauve : ThemeBackend.subtext0;
                            }
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(11)
                        }

                        Text {
                            Layout.fillWidth: true
                            text: chip.modelData.label
                            color: {
                                if (chip.modelData.tint === "blue") return ThemeBackend.blue;
                                if (chip.modelData.tint === "green") return ThemeBackend.green;
                                return chip.clickable ? ThemeBackend.text : ThemeBackend.subtext1;
                            }
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(10)
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: chipMa
                        anchors.fill: parent
                        enabled: chip.clickable
                        hoverEnabled: chip.clickable
                        cursorShape: chip.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: Qt.openUrlExternally(chip.modelData.url)
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            visible: root.info !== null && root.info.problems.length > 0
            implicitHeight: problemsCol.implicitHeight + root.s(20)
            radius: Math.min(ThemeBackend.borderRadius, root.s(10))
            color: Qt.alpha(ThemeBackend.red, 0.12)
            border.width: 1
            border.color: Qt.alpha(ThemeBackend.red, 0.32)

            ColumnLayout {
                id: problemsCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: root.s(12)
                anchors.rightMargin: root.s(12)
                spacing: root.s(4)

                RowLayout {
                    layoutDirection: I18n.layoutDirection
                    Layout.fillWidth: true
                    spacing: root.s(6)

                    Text {
                        text: "󰀦"
                        color: ThemeBackend.red
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(14)
                    }

                    Text {
                        Layout.fillWidth: true
                        text: I18n.t("guide.plugins.problems", "Problems")
                        color: ThemeBackend.red
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11)
                        font.bold: true
                        horizontalAlignment: I18n.textAlignment
                    }
                }

                Repeater {
                    model: root.info ? root.info.problems : []

                    delegate: Text {
                        required property string modelData
                        Layout.fillWidth: true
                        text: "•  " + modelData
                        color: ThemeBackend.red
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11)
                        horizontalAlignment: I18n.textAlignment
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: root.revoked
            text: root.revoked ? I18n.t("guide.plugins.revoked_notice", "Not loaded, this plugin was revoked") + ": " + root.info.revokedReason : ""
            textFormat: Text.PlainText
            color: ThemeBackend.red
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(11)
            horizontalAlignment: I18n.textAlignment
            wrapMode: Text.Wrap
        }

        Text {
            Layout.fillWidth: true
            visible: root.unchecked
            text: I18n.t("guide.plugins.unchecked_notice", "Not checked by Serpantinum. It can only be updated from the terminal") + ": serpantinum plugin update " + root.pluginId
            color: ThemeBackend.peach
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(11)
            horizontalAlignment: I18n.textAlignment
            wrapMode: Text.Wrap
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: root.s(6)
            visible: root.contributionRows.length > 0

            SectionLabel {
                text: I18n.t("guide.plugins.contributions", "Contributes")
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: contribFlow.implicitHeight + root.s(16)
                radius: Math.min(ThemeBackend.borderRadius, root.s(10))
                color: Qt.alpha(ThemeBackend.surface0, 0.5)

                Flow {
                    id: contribFlow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: root.s(8)
                    spacing: root.s(6)

                    Repeater {
                        model: root.contributionRows

                        delegate: Rectangle {
                            id: contribChip
                            required property var modelData

                            implicitWidth: Math.min(contribRow.implicitWidth + root.s(16), contribFlow.width)
                            implicitHeight: root.s(26)
                            radius: root.s(7)
                            color: Qt.alpha(ThemeBackend.surface1, 0.55)

                            RowLayout {
                                id: contribRow
                                layoutDirection: I18n.layoutDirection
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: root.s(8)
                                anchors.rightMargin: root.s(8)
                                spacing: root.s(5)

                                Text {
                                    text: contribChip.modelData.icon
                                    color: ThemeBackend.mauve
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(12)
                                }

                                Text {
                                    text: I18n.t("guide.plugins.contrib." + contribChip.modelData.key, contribChip.modelData.key) + ":"
                                    color: ThemeBackend.subtext0
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(11)
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: contribChip.modelData.text
                                    color: ThemeBackend.text
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(11)
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: root.s(6)
            visible: root.info !== null && root.info.permissions.length > 0

            RowLayout {
                layoutDirection: I18n.layoutDirection
                Layout.fillWidth: true
                spacing: root.s(6)

                SectionLabel {
                    text: I18n.t("guide.plugins.permissions", "Permissions")
                }

                Text {
                    text: root.grantedPermissionCount + "/" + (root.info ? root.info.permissions.length : 0)
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10)
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: permsCol.implicitHeight
                radius: Math.min(ThemeBackend.borderRadius, root.s(10))
                color: Qt.alpha(ThemeBackend.surface0, 0.5)
                clip: true

                ColumnLayout {
                    id: permsCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    spacing: 0

                    Repeater {
                        model: root.info ? root.info.permissions : []

                        delegate: Item {
                            id: permItem
                            required property var modelData
                            required property int index
                            readonly property bool sensitive: root.isSensitive(modelData.id)

                            Layout.fillWidth: true
                            implicitHeight: permRow.implicitHeight + root.s(16)

                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: root.s(10)
                                anchors.rightMargin: root.s(10)
                                height: 1
                                visible: permItem.index > 0
                                color: Qt.alpha(ThemeBackend.surface1, 0.35)
                            }

                            RowLayout {
                                id: permRow
                                layoutDirection: I18n.layoutDirection
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: root.s(10)
                                anchors.rightMargin: root.s(6)
                                spacing: root.s(10)

                                Rectangle {
                                    implicitWidth: root.s(28)
                                    implicitHeight: root.s(28)
                                    radius: root.s(7)
                                    Layout.alignment: Qt.AlignVCenter
                                    color: !permItem.modelData.granted
                                        ? Qt.alpha(ThemeBackend.surface1, 0.5)
                                        : (permItem.sensitive ? Qt.alpha(ThemeBackend.peach, 0.16) : Qt.alpha(ThemeBackend.mauve, 0.14))

                                    Text {
                                        anchors.centerIn: parent
                                        text: permItem.modelData.icon || "󰋗"
                                        color: !permItem.modelData.granted
                                            ? ThemeBackend.subtext0
                                            : (permItem.sensitive ? ThemeBackend.peach : ThemeBackend.mauve)
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: root.s(14)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: root.s(1)

                                    Text {
                                        Layout.fillWidth: true
                                        text: permItem.modelData.known ? permItem.modelData.label : (I18n.t("guide.plugins.unknown_permission", "Unknown permission") + ": " + permItem.modelData.id)
                                        color: permItem.modelData.granted ? ThemeBackend.text : ThemeBackend.subtext0
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(12)
                                        font.weight: Font.Medium
                                        horizontalAlignment: I18n.textAlignment
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: text !== ""
                                        text: permItem.modelData.description || ""
                                        color: ThemeBackend.subtext0
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(10)
                                        horizontalAlignment: I18n.textAlignment
                                        wrapMode: Text.WordWrap
                                    }
                                }

                                Toggle {
                                    Layout.alignment: Qt.AlignVCenter
                                    enabled: permItem.modelData.known
                                    checked: permItem.modelData.granted
                                    accentColor: ThemeBackend.mauve
                                    baseColor: ThemeBackend.surface1
                                    handleColor: ThemeBackend.crust
                                    handleOffColor: ThemeBackend.text
                                    onToggled: function(val) { PluginManager.setPermission(root.pluginId, permItem.modelData.id, val); }
                                }
                            }
                        }
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: root.s(6)
            visible: root.info !== null && (root.info.settingsUrl !== "" || root.formSettings)

            SectionLabel {
                text: I18n.t("guide.plugins.settings", "Plugin settings")
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: (root.context === null ? unavailRow.implicitHeight
                    : (root.formSettings ? settingsForm.implicitHeight : (settingsLoader.item ? settingsLoader.item.implicitHeight : 0))) + root.s(24)
                radius: Math.min(ThemeBackend.borderRadius, root.s(10))
                color: Qt.alpha(ThemeBackend.surface0, 0.5)

                RowLayout {
                    id: unavailRow
                    layoutDirection: I18n.layoutDirection
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: root.s(12)
                    anchors.rightMargin: root.s(12)
                    spacing: root.s(8)
                    visible: root.context === null

                    Text {
                        text: "󰌾"
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(14)
                    }

                    Text {
                        Layout.fillWidth: true
                        text: I18n.t("guide.plugins.settings_unavailable", "Enable the plugin to see its settings")
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11)
                        horizontalAlignment: I18n.textAlignment
                        wrapMode: Text.WordWrap
                    }
                }

                PluginSettingsForm {
                    id: settingsForm
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: root.s(12)
                    visible: root.formSettings && root.context !== null
                    rootObj: root.rootObj
                    context: root.context
                    schema: root.formSettings ? root.info.settingsSchema : []
                }

                Loader {
                    id: settingsLoader
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: root.s(12)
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

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Qt.alpha(ThemeBackend.surface2, 0.28)
        }

        Flow {
            Layout.fillWidth: true
            spacing: root.s(6)

            DetailButton {
                visible: root.hasUpdate
                buttonText: I18n.t("guide.plugins.update.button", "Update")
                buttonIcon: "󰚰"
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                onClicked: root.updateRequested(root.pluginId)
            }

            DetailButton {
                visible: !root.revoked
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
                accentColor: root.armed === "remove" ? ThemeBackend.red : Qt.alpha(ThemeBackend.red, 0.14)
                textColor: root.armed === "remove" ? ThemeBackend.crust : ThemeBackend.red
                onClicked: {
                    if (root.armed === "remove") root.removePlugin(false);
                    else root.arm("remove");
                }
            }

            DetailButton {
                visible: root.removable
                buttonText: root.armed === "purge" ? I18n.t("guide.plugins.confirm_click", "Click again to confirm") : I18n.t("guide.plugins.remove_data", "Remove with data")
                buttonIcon: "󰩹"
                accentColor: root.armed === "purge" ? ThemeBackend.red : Qt.alpha(ThemeBackend.red, 0.14)
                textColor: root.armed === "purge" ? ThemeBackend.crust : ThemeBackend.red
                onClicked: {
                    if (root.armed === "purge") root.removePlugin(true);
                    else root.arm("purge");
                }
            }
        }
    }
}
