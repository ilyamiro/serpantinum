pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../"
import "../../"
import "../../reusables"
import "../../plugins/Permissions.js" as Permissions

GuideTab {
    id: pluginsTabRoot

    readonly property var pluginList: PluginManager.plugins
    readonly property bool busy: PluginManager.busy
    readonly property string managerError: PluginManager.lastError
    readonly property bool safeMode: PluginManager.safeMode
    readonly property bool globallyDisabled: PluginManager.globallyDisabled

    property string actionError: ""
    property string dismissedManagerError: ""
    property string filterQuery: ""
    property bool updatesChecked: false
    property string pickedId: ""
    property bool deselected: false
    readonly property string selectedId: {
        if (deselected) return "";
        let ids = filteredPlugins.map(info => info.id);
        return ids.indexOf(pickedId) >= 0 ? pickedId : (ids[0] || "");
    }

    readonly property string visibleError: {
        if (actionError !== "") return actionError;
        if (managerError !== "" && managerError !== dismissedManagerError) return managerError;
        return "";
    }

    readonly property var infoById: {
        let map = {};
        for (let i = 0; i < pluginList.length; i++) map[pluginList[i].id] = pluginList[i];
        return map;
    }

    readonly property var updatableIds: pluginList.filter(function(info) { return pluginsTabRoot.hasUpdate(info); }).map(info => info.id)
    readonly property var plainUpdates: updatableIds.filter(function(id) { return !pluginsTabRoot.gainsPermissions(id); })
    readonly property var askingUpdates: updatableIds.filter(function(id) { return pluginsTabRoot.gainsPermissions(id); })
    readonly property int updateCount: updatableIds.length
    property bool confirmingAll: false

    readonly property var filteredPlugins: {
        let q = filterQuery.trim().toLowerCase();
        if (q === "") return pluginList;
        return pluginList.filter(function(info) {
            let hay = [info.id || "", info.name || "", info.description || "", info.repo || ""].concat(info.authors || []);
            return hay.join("\n").toLowerCase().indexOf(q) >= 0;
        });
    }

    function displayName(info) {
        let name = info.name || "";
        return (name === "" || name.charAt(0) === "@") ? info.id : name;
    }

    function statusText(info) {
        let status = I18n.t("guide.plugins.badge.unchecked", "Unchecked");
        if (info.revokedReason) status = I18n.t("guide.plugins.badge.revoked", "Revoked");
        else if (info.problems && info.problems.length > 0) status = I18n.t("guide.plugins.problems_count", { count: info.problems.length });
        else if (hasUpdate(info)) status = I18n.t("guide.plugins.update.button", "Update");
        else if (info.source === "bundled") status = I18n.t("guide.plugins.source.bundled", "Bundled");
        else if (info.source === "nix") status = I18n.t("guide.plugins.source.nix", "Nix");
        else if (info.source === "link") status = I18n.t("guide.plugins.badge.local", "Local");
        else if (info.approved) status = I18n.t("guide.plugins.badge.checked", "Checked");
        return (info.version ? "v" + info.version + "  •  " : "") + status;
    }

    function statusColor(info) {
        if (info.revokedReason || (info.problems && info.problems.length > 0)) return ThemeBackend.red;
        if (hasUpdate(info)) return ThemeBackend.mauve;
        return !info.approved && (info.source === "github" || info.source === "url") ? ThemeBackend.peach : ThemeBackend.subtext0;
    }

    function hasUpdate(info) {
        let update = PluginManager.updates[info.id];
        return update !== undefined && update.approved === true && (update.latest !== info.commit || !info.approved)
            && (info.source === "github" || info.source === "url");
    }

    function checkUpdates(refresh) {
        actionError = "";
        PluginManager.checkUpdates(function(ok, error) {
            updatesChecked = ok;
            if (!ok && error) actionError = error;
        }, refresh);
    }

    function gainsPermissions(id) {
        let update = PluginManager.updates[id];
        return update !== undefined && Boolean(update.newPermissions) && update.newPermissions.length > 0;
    }

    function runUpdate(id) {
        if (gainsPermissions(id)) {
            PluginInstaller.open(id);
            return;
        }
        runUpdates([id]);
    }

    function runUpdates(ids) {
        actionError = "";
        confirmingAll = false;
        PluginManager.update(ids, function(ok, error) {
            if (!ok && error) actionError = error;
        });
    }

    function updateAll() {
        if (askingUpdates.length > 0) confirmingAll = true;
        else runUpdates(updatableIds);
    }

    function newPermissionsText(id) {
        let names = PluginManager.updates[id].newPermissions.map(function(permission) {
            let known = Permissions.find(permission);
            return known ? I18n.t(known.labelKey, known.label) : permission;
        });
        return displayName(infoById[id]) + ": " + names.join(", ");
    }

    function openMarketplace() {
        Qt.openUrlExternally(CommunityPresets.siteBase + "/marketplace");
    }

    function pick(id) {
        let hide = selectedId === id;
        pickedId = id;
        deselected = hide;
    }

    function dismissError() {
        actionError = "";
        dismissedManagerError = managerError;
    }

    function refresh() {
        if (!visible) return;
        checkUpdates(false);
        if (pluginList.some(info => info.programs.some(p => !p.installed))) PluginManager.discover();
    }

    primaryFlickable: pluginsFlick
    onSelectedIdChanged: pluginsFlick.contentY = 0
    onVisibleChanged: refresh()
    Component.onCompleted: refresh()

    RowLayout {
        anchors.fill: parent
        anchors.margins: rootObj.s(8)
        layoutDirection: I18n.layoutDirection
        spacing: rootObj.s(8)

        ColumnLayout {
            Layout.fillWidth: false
            Layout.fillHeight: true
            Layout.preferredWidth: rootObj.s(rootObj.compact ? 180 : 232)
            visible: pluginsTabRoot.pluginList.length > 0
            spacing: rootObj.s(8)

            Input {
                Layout.fillWidth: true
                implicitHeight: rootObj.s(32)
                visible: pluginsTabRoot.pluginList.length >= 4
                text: pluginsTabRoot.filterQuery
                leadingIcon: "󰍉"
                showClearButton: true
                placeholderText: I18n.t("guide.plugins.installed.filter", "Filter installed plugins")
                baseColor: ThemeBackend.surface0
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.text
                subTextColor: ThemeBackend.subtext0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.5)
                cornerRadius: ThemeBackend.borderRadius
                fontPixelSize: rootObj.s(11)
                onTextEdited: function(newText) { pluginsTabRoot.filterQuery = newText; }
                onCleared: pluginsTabRoot.filterQuery = ""
            }

            Text {
                Layout.fillWidth: true
                Layout.topMargin: rootObj.s(12)
                Layout.bottomMargin: rootObj.s(12)
                visible: pluginsTabRoot.pluginList.length > 0 && pluginsTabRoot.filteredPlugins.length === 0
                horizontalAlignment: Text.AlignHCenter
                text: I18n.t("guide.plugins.installed.no_results", "No plugins match your search")
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(12)
                wrapMode: Text.WordWrap
            }

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: listCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {
                    active: parent.moving || parent.movingVertically
                    width: rootObj.s(4)
                    policy: ScrollBar.AsNeeded
                    contentItem: Rectangle {
                        implicitWidth: rootObj.s(4)
                        radius: rootObj.s(2)
                        color: ThemeBackend.surface2
                    }
                }

                ColumnLayout {
                    id: listCol
                    width: parent.width
                    spacing: rootObj.s(8)

                    Repeater {
                        model: ScriptModel {
                            values: pluginsTabRoot.filteredPlugins.map(info => info.id)
                        }

                        delegate: PluginTile {
                            required property string modelData
                            readonly property var info: pluginsTabRoot.infoById[modelData] || ({ "id": modelData })

                            rootObj: pluginsTabRoot.rootObj
                            title: pluginsTabRoot.displayName(info)
                            subtitle: pluginsTabRoot.statusText(info)
                            subtitleColor: pluginsTabRoot.statusColor(info)
                            preview: info.preview || ""
                            icon: info.icon || ""
                            pluginDir: info.dir || ""
                            muted: !info.enabled || Boolean(info.revokedReason) || pluginsTabRoot.globallyDisabled
                            selectable: true
                            selected: pluginsTabRoot.selectedId === modelData
                            onPicked: pluginsTabRoot.pick(modelData)
                        }
                    }
                }
            }
        }

        Flickable {
            id: pluginsFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: pluginsCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: ScrollBar {
                active: parent.moving || parent.movingVertically
                width: rootObj.s(4)
                policy: ScrollBar.AsNeeded
                contentItem: Rectangle {
                    implicitWidth: rootObj.s(4)
                    radius: rootObj.s(2)
                    color: ThemeBackend.surface2
                }
            }

            ColumnLayout {
                id: pluginsCol
                width: parent.width
                spacing: rootObj.s(8)

                Rectangle {
                    Layout.fillWidth: true
                    visible: pluginsTabRoot.visibleError !== ""
                    implicitHeight: errorRow.implicitHeight + rootObj.s(20)
                    radius: ThemeBackend.borderRadius
                    color: Qt.alpha(ThemeBackend.red, 0.14)

                    RowLayout {
                        id: errorRow
                        layoutDirection: I18n.layoutDirection
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: rootObj.s(14)
                        anchors.rightMargin: rootObj.s(10)
                        spacing: rootObj.s(10)

                        Text {
                            text: "󰀦"
                            color: ThemeBackend.red
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: rootObj.s(16)
                            Layout.alignment: Qt.AlignVCenter
                        }

                        Text {
                            Layout.fillWidth: true
                            text: pluginsTabRoot.visibleError
                            color: ThemeBackend.red
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(12)
                            horizontalAlignment: I18n.textAlignment
                            wrapMode: Text.WordWrap
                        }

                        CloseButton {
                            size: rootObj.s(26)
                            cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(6))
                            iconFontSize: rootObj.s(11)
                            onClicked: pluginsTabRoot.dismissError()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    visible: pluginsTabRoot.globallyDisabled
                    implicitHeight: pausedRow.implicitHeight + rootObj.s(20)
                    radius: ThemeBackend.borderRadius
                    color: Qt.alpha(ThemeBackend.peach, 0.12)

                    RowLayout {
                        id: pausedRow
                        layoutDirection: I18n.layoutDirection
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: rootObj.s(14)
                        anchors.rightMargin: rootObj.s(12)
                        spacing: rootObj.s(10)

                        Text {
                            text: "󰒲"
                            color: ThemeBackend.peach
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: rootObj.s(16)
                        }

                        Text {
                            Layout.fillWidth: true
                            text: pluginsTabRoot.safeMode
                                ? I18n.t("guide.plugins.safe.env_notice", "Safe mode is active via SERPANTINUM_NO_PLUGINS=1")
                                : PluginManager.afterCrash
                                    ? I18n.t("guide.plugins.safe.crash_notice", "The shell crashed twice in a row, so plugins are off until you turn them on or restart the shell")
                                    : I18n.t("guide.plugins.safe.paused_notice", "All plugins are paused")
                            color: ThemeBackend.peach
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(12)
                            font.weight: Font.Medium
                            horizontalAlignment: I18n.textAlignment
                            wrapMode: Text.WordWrap
                        }

                        ClickButton {
                            visible: !pluginsTabRoot.safeMode
                            implicitHeight: rootObj.s(28)
                            horizontalPadding: rootObj.s(12)
                            buttonText: I18n.t("guide.plugins.safe.reenable", "Re-enable")
                            textFontSize: rootObj.s(11)
                            accentColor: ThemeBackend.peach
                            textColor: ThemeBackend.crust
                            cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                            onClicked: PluginManager.setGloballyDisabled(false)
                        }
                    }
                }

                SettingsBlob {
                    SettingsRow {
                        rootObj: pluginsTabRoot.rootObj
                        settingId: "plugins_installed"
                        searchKeywords: "installed plugins list updates check manage"
                        icon: "󰏔"
                        title: I18n.t("guide.plugins.installed.title", "Installed plugins")
                        description: pluginsTabRoot.updatesChecked && pluginsTabRoot.pluginList.length > 0
                            ? (pluginsTabRoot.updateCount > 0
                                ? I18n.t("guide.plugins.update.available", { count: pluginsTabRoot.updateCount })
                                : I18n.t("guide.plugins.update.none", "All plugins are up to date"))
                            : I18n.t("guide.plugins.installed.count", { count: pluginsTabRoot.pluginList.length })

                        titleBadge: Component {
                            Rectangle {
                                implicitWidth: countText.implicitWidth + rootObj.s(10)
                                implicitHeight: rootObj.s(18)
                                radius: rootObj.s(9)
                                color: Qt.alpha(ThemeBackend.surface1, 0.7)

                                Text {
                                    id: countText
                                    anchors.centerIn: parent
                                    text: String(pluginsTabRoot.pluginList.length)
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: rootObj.s(10)
                                    font.weight: Font.Medium
                                    color: ThemeBackend.subtext1
                                }
                            }
                        }

                        ClickButton {
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            visible: pluginsTabRoot.updateCount > 0 && !pluginsTabRoot.confirmingAll
                            implicitHeight: rootObj.s(32)
                            horizontalPadding: rootObj.s(12)
                            enabled: !pluginsTabRoot.busy
                            opacity: enabled ? 1.0 : 0.5
                            buttonText: I18n.t("guide.plugins.update.all", "Update all")
                            buttonIcon: "󰚰"
                            iconFontSize: rootObj.s(14)
                            textFontSize: rootObj.s(12)
                            accentColor: ThemeBackend.mauve
                            textColor: ThemeBackend.crust
                            cornerRadius: ThemeBackend.borderRadius
                            onClicked: pluginsTabRoot.updateAll()
                        }

                        ClickButton {
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            visible: pluginsTabRoot.pluginList.length > 0
                            implicitHeight: rootObj.s(32)
                            horizontalPadding: rootObj.s(12)
                            buttonText: I18n.t("guide.plugins.installed.browse", "Browse plugins")
                            buttonIcon: "󰖟"
                            iconFontSize: rootObj.s(14)
                            textFontSize: rootObj.s(12)
                            accentColor: ThemeBackend.surface1
                            textColor: ThemeBackend.text
                            cornerRadius: ThemeBackend.borderRadius
                            onClicked: pluginsTabRoot.openMarketplace()
                        }

                        ClickButton {
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            visible: pluginsTabRoot.pluginList.length > 0 && pluginsTabRoot.updateCount === 0
                            implicitHeight: rootObj.s(32)
                            horizontalPadding: rootObj.s(12)
                            enabled: !pluginsTabRoot.busy
                            opacity: enabled ? 1.0 : 0.5
                            buttonText: I18n.t("guide.plugins.update.check", "Check for updates")
                            buttonIcon: "󰚰"
                            iconFontSize: rootObj.s(15)
                            textFontSize: rootObj.s(12)
                            accentColor: ThemeBackend.surface1
                            textColor: ThemeBackend.text
                            cornerRadius: ThemeBackend.borderRadius
                            onClicked: pluginsTabRoot.checkUpdates(true)
                        }
                    }

                    SettingsRow {
                        rootObj: pluginsTabRoot.rootObj
                        searchable: false
                        wrapText: true
                        visible: pluginsTabRoot.confirmingAll && pluginsTabRoot.askingUpdates.length > 0
                        icon: "󰒃"
                        iconTextColor: ThemeBackend.peach
                        title: I18n.t("guide.plugins.update.new_permissions", "Some updates ask for new permissions")
                        description: pluginsTabRoot.askingUpdates.map(function(id) { return pluginsTabRoot.newPermissionsText(id); }).join("\n")

                        ClickButton {
                            visible: pluginsTabRoot.plainUpdates.length > 0
                            implicitHeight: rootObj.s(32)
                            horizontalPadding: rootObj.s(12)
                            enabled: !pluginsTabRoot.busy
                            opacity: enabled ? 1.0 : 0.5
                            buttonText: I18n.t("guide.plugins.update.others", "Update the others")
                            textFontSize: rootObj.s(12)
                            accentColor: ThemeBackend.surface1
                            textColor: ThemeBackend.text
                            cornerRadius: ThemeBackend.borderRadius
                            onClicked: pluginsTabRoot.runUpdates(pluginsTabRoot.plainUpdates)
                        }

                        ClickButton {
                            implicitHeight: rootObj.s(32)
                            horizontalPadding: rootObj.s(12)
                            enabled: !pluginsTabRoot.busy
                            opacity: enabled ? 1.0 : 0.5
                            buttonText: I18n.t("guide.plugins.update.all", "Update all")
                            textFontSize: rootObj.s(12)
                            accentColor: ThemeBackend.mauve
                            textColor: ThemeBackend.crust
                            cornerRadius: ThemeBackend.borderRadius
                            onClicked: pluginsTabRoot.runUpdates(pluginsTabRoot.updatableIds)
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.margins: rootObj.s(12)
                        Layout.topMargin: 0
                        visible: pluginsTabRoot.pluginList.length === 0
                        spacing: rootObj.s(8)

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: rootObj.s(16)
                            Layout.bottomMargin: rootObj.s(16)
                            spacing: rootObj.s(8)

                            PluginIconBox {
                                Layout.alignment: Qt.AlignHCenter
                                rootObj: pluginsTabRoot.rootObj
                                icon: "󰏗"
                                boxSize: 44
                                glyphSize: 22
                                muted: true
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: I18n.t("guide.plugins.installed.empty", "No plugins installed yet")
                                color: ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: rootObj.s(13)
                                font.bold: true
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: I18n.t("guide.plugins.installed.empty_marketplace", "Find plugins in the marketplace")
                                color: ThemeBackend.subtext0
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: rootObj.s(11)
                                wrapMode: Text.WordWrap
                            }

                            ClickButton {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.topMargin: rootObj.s(4)
                                implicitHeight: rootObj.s(32)
                                horizontalPadding: rootObj.s(14)
                                buttonText: I18n.t("guide.plugins.installed.browse", "Browse plugins")
                                buttonIcon: "󰖟"
                                iconFontSize: rootObj.s(14)
                                textFontSize: rootObj.s(12)
                                accentColor: ThemeBackend.surface1
                                textColor: ThemeBackend.text
                                cornerRadius: ThemeBackend.borderRadius
                                onClicked: pluginsTabRoot.openMarketplace()
                            }
                        }
                    }
                }

                PluginDetails {
                    property real reveal: pluginsTabRoot.deselected ? 0 : 1
                    Behavior on reveal { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                    Layout.fillWidth: true
                    Layout.preferredHeight: implicitHeight * reveal
                    Layout.bottomMargin: -pluginsCol.spacing * (1 - reveal)
                    visible: reveal > 0 && pluginId !== ""
                    clip: reveal < 1
                    rootObj: pluginsTabRoot.rootObj
                    pluginId: pluginsTabRoot.deselected ? pluginsTabRoot.pickedId : pluginsTabRoot.selectedId
                    hasUpdate: info !== null && pluginsTabRoot.hasUpdate(info)
                    onUpdateRequested: pluginsTabRoot.runUpdate(pluginId)
                }

                SettingsBlob {
                    SettingsRow {
                        rootObj: pluginsTabRoot.rootObj
                        settingId: "plugins_disable_all"
                        searchKeywords: "disable all plugins safe mode pause troubleshoot"
                        icon: "󰒲"
                        iconAccentColor: pluginsTabRoot.globallyDisabled ? Qt.alpha(ThemeBackend.peach, 0.16) : "transparent"
                        iconTextColor: pluginsTabRoot.globallyDisabled ? ThemeBackend.peach : ThemeBackend.subtext0
                        title: I18n.t("guide.plugins.safe.title", "Disable all plugins")
                        description: I18n.t("guide.plugins.safe.desc", "Load no plugins, useful when the shell misbehaves")

                        Toggle {
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            enabled: !pluginsTabRoot.safeMode
                            Binding on checked { value: pluginsTabRoot.globallyDisabled }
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
}
