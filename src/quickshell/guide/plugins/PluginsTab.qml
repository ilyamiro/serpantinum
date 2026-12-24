pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../"
import "../../"
import "../../reusables"

GuideTab {
    id: pluginsTabRoot
    subTabIndex: 0

    readonly property var pluginList: PluginManager.plugins
    readonly property bool busy: PluginManager.busy
    readonly property string managerError: PluginManager.lastError
    readonly property bool safeMode: PluginManager.safeMode
    readonly property bool globallyDisabled: PluginManager.globallyDisabled

    property string actionError: ""
    property string dismissedManagerError: ""
    property string filterQuery: ""
    property bool updatesChecked: false
    property string expandedId: ""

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
    readonly property int updateCount: updatableIds.length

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

    function plainDescription(info) {
        let desc = info.description || "";
        return (desc !== "" && desc.charAt(0) !== "@") ? desc : info.id;
    }

    function trustBadge(info) {
        if (info.source === "bundled") return { label: I18n.t("guide.plugins.source.bundled", "Bundled"), tint: ThemeBackend.subtext0 };
        if (info.source === "nix") return { label: I18n.t("guide.plugins.source.nix", "Nix"), tint: ThemeBackend.subtext0 };
        if (info.source === "link") return { label: I18n.t("guide.plugins.badge.local", "Local"), tint: ThemeBackend.subtext0 };
        if (info.approved) return { label: I18n.t("guide.plugins.badge.checked", "Checked"), tint: ThemeBackend.subtext0 };
        return { label: I18n.t("guide.plugins.badge.unchecked", "Unchecked"), tint: ThemeBackend.peach };
    }

    function hasUpdate(info) {
        let update = PluginManager.updates[info.id];
        return update !== undefined && update.approved === true && update.latest !== info.commit
            && (info.source === "github" || info.source === "url");
    }

    function checkUpdates() {
        actionError = "";
        PluginManager.checkUpdates(function(ok, error) {
            updatesChecked = ok;
            if (!ok && error) actionError = error;
        });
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
        actionError = "";
        PluginManager.update(id, function(ok, error) {
            if (!ok && error) actionError = error;
        });
    }

    function runUpdates(ids) {
        if (ids.length === 0) return;
        PluginManager.update(ids[0], function(ok, error) {
            if (!ok && error) actionError = actionError === "" ? error : actionError + "\n" + error;
            runUpdates(ids.slice(1));
        });
    }

    function updateAll() {
        actionError = "";
        runUpdates(plainUpdates);
    }

    function dismissError() {
        actionError = "";
        dismissedManagerError = managerError;
    }

    component HeaderFact: Text {
        visible: text !== ""
        color: ThemeBackend.subtext0
        font.family: ThemeBackend.fontFamily
        font.pixelSize: rootObj.s(11)
    }

    onVisibleChanged: {
        if (visible) checkUpdates();
    }
    Component.onCompleted: {
        if (visible) checkUpdates();
    }

    Flickable {
        anchors.fill: parent
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(8)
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
                    description: pluginsTabRoot.updatesChecked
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
                        visible: pluginsTabRoot.plainUpdates.length > 0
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
                        implicitHeight: rootObj.s(32)
                        horizontalPadding: rootObj.s(14)
                        enabled: !pluginsTabRoot.busy && pluginsTabRoot.pluginList.length > 0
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

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.margins: rootObj.s(12)
                    Layout.topMargin: 0
                    visible: pluginsTabRoot.pluginList.length === 0 || pluginsTabRoot.pluginList.length >= 4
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

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: rootObj.s(16)
                        Layout.bottomMargin: rootObj.s(16)
                        spacing: rootObj.s(8)
                        visible: pluginsTabRoot.pluginList.length === 0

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
                            buttonIcon: "󰀻"
                            iconFontSize: rootObj.s(14)
                            textFontSize: rootObj.s(12)
                            accentColor: ThemeBackend.surface1
                            textColor: ThemeBackend.text
                            cornerRadius: ThemeBackend.borderRadius
                            onClicked: pluginsTabRoot.rootObj.gotoTab("plugins", "plugins_browse")
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.topMargin: rootObj.s(12)
                        Layout.bottomMargin: rootObj.s(12)
                        visible: pluginsTabRoot.pluginList.length > 0 && pluginsTabRoot.filteredPlugins.length === 0
                        horizontalAlignment: Text.AlignHCenter
                        text: I18n.t("guide.plugins.browse.no_results", "No plugins match your search")
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(12)
                    }
                }
            }

            Repeater {
                model: ScriptModel {
                    values: pluginsTabRoot.filteredPlugins.map(info => info.id)
                }

                delegate: SettingsBlob {
                    id: pluginCard
                    required property string modelData
                    readonly property string pluginId: modelData
                    readonly property var info: pluginsTabRoot.infoById[pluginId] || ({})
                    readonly property bool revoked: Boolean(info.revokedReason)
                    readonly property var trust: pluginsTabRoot.trustBadge(info)
                    readonly property bool expanded: pluginsTabRoot.expandedId === pluginId
                    readonly property bool pendingUpdate: pluginsTabRoot.hasUpdate(info)
                    readonly property int problemCount: info.problems ? info.problems.length : 0
                    readonly property bool inactive: !info.enabled || revoked || pluginsTabRoot.globallyDisabled

                    function flip() {
                        pluginsTabRoot.expandedId = expanded ? "" : pluginId;
                    }

                    SettingsGroup {
                        id: pluginGroup
                        rootObj: pluginsTabRoot.rootObj
                        searchable: false
                        expanded: pluginCard.expanded

                        customLeftContent: Component {
                            Item {
                                implicitHeight: pluginHeader.implicitHeight

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: pluginCard.flip()
                                }

                                RowLayout {
                                    id: pluginHeader
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    layoutDirection: I18n.layoutDirection
                                    spacing: rootObj.s(14)

                                    PluginPreview {
                                        id: thumbnail
                                        Layout.preferredWidth: rootObj.s(80)
                                        Layout.preferredHeight: rootObj.s(50)
                                        visible: ready
                                        radius: Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                                        source: pluginCard.info.preview || ""
                                        muted: pluginCard.inactive
                                    }

                                    PluginIconBox {
                                        visible: !thumbnail.ready
                                        rootObj: pluginsTabRoot.rootObj
                                        icon: pluginCard.info.icon || ""
                                        pluginDir: pluginCard.info.dir || ""
                                        muted: true
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: rootObj.s(3)

                                        RowLayout {
                                            id: titleLine
                                            Layout.fillWidth: true
                                            layoutDirection: I18n.layoutDirection
                                            spacing: rootObj.s(8)

                                            Text {
                                                Layout.maximumWidth: Math.max(0, titleLine.width - facts.width - titleLine.spacing)
                                                text: pluginsTabRoot.displayName(pluginCard.info)
                                                textFormat: Text.PlainText
                                                color: pluginCard.inactive ? ThemeBackend.subtext0 : ThemeBackend.text
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: rootObj.s(13)
                                                elide: Text.ElideRight
                                            }

                                            Row {
                                                id: facts
                                                layoutDirection: I18n.layoutDirection
                                                spacing: rootObj.s(8)

                                                HeaderFact { text: pluginCard.info.version ? "v" + pluginCard.info.version : "" }
                                                HeaderFact { text: pluginCard.trust.label; color: pluginCard.trust.tint }
                                                HeaderFact {
                                                    text: pluginCard.revoked ? I18n.t("guide.plugins.badge.revoked", "Revoked") : ""
                                                    color: ThemeBackend.red
                                                }
                                                HeaderFact {
                                                    text: pluginCard.problemCount > 0 ? I18n.t("guide.plugins.problems_count", { count: pluginCard.problemCount }) : ""
                                                    color: ThemeBackend.red
                                                }
                                            }

                                            Item { Layout.fillWidth: true }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: pluginCard.revoked
                                                ? I18n.t("guide.plugins.revoked_notice", "Not loaded, this plugin was revoked") + ": " + pluginCard.info.revokedReason
                                                : pluginsTabRoot.plainDescription(pluginCard.info)
                                            textFormat: Text.PlainText
                                            color: pluginCard.revoked ? ThemeBackend.red : ThemeBackend.subtext0
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: rootObj.s(11)
                                            horizontalAlignment: I18n.textAlignment
                                            elide: Text.ElideRight
                                            wrapMode: Text.Wrap
                                            maximumLineCount: pluginCard.expanded || pluginCard.revoked ? 99 : 1
                                        }
                                    }
                                }
                            }
                        }

                        ClickButton {
                            visible: pluginCard.pendingUpdate && !pluginCard.revoked
                            implicitHeight: rootObj.s(32)
                            horizontalPadding: rootObj.s(12)
                            enabled: !pluginsTabRoot.busy
                            opacity: enabled ? 1.0 : 0.5
                            buttonText: I18n.t("guide.plugins.update.button", "Update")
                            textFontSize: rootObj.s(12)
                            accentColor: ThemeBackend.mauve
                            textColor: ThemeBackend.crust
                            cornerRadius: ThemeBackend.borderRadius
                            onClicked: pluginsTabRoot.runUpdate(pluginCard.pluginId)
                        }

                        ClickButton {
                            visible: pluginCard.revoked && pluginCard.info.source !== "bundled" && pluginCard.info.source !== "nix"
                            implicitHeight: rootObj.s(32)
                            horizontalPadding: rootObj.s(12)
                            enabled: !pluginsTabRoot.busy
                            opacity: enabled ? 1.0 : 0.5
                            buttonText: I18n.t("guide.plugins.remove", "Remove")
                            textFontSize: rootObj.s(12)
                            accentColor: ThemeBackend.red
                            textColor: ThemeBackend.crust
                            cornerRadius: ThemeBackend.borderRadius
                            onClicked: PluginManager.remove(pluginCard.pluginId, false, function() {})
                        }

                        Toggle {
                            visible: !pluginCard.revoked
                            Binding on checked { value: pluginCard.info.enabled === true }
                            accentColor: ThemeBackend.mauve
                            baseColor: ThemeBackend.surface1
                            handleColor: ThemeBackend.crust
                            handleOffColor: ThemeBackend.text
                            onToggled: function(val) { PluginManager.setEnabled(pluginCard.pluginId, val); }
                        }

                        FlipIcon {
                            size: rootObj.s(32)
                            cornerRadius: ThemeBackend.borderRadius
                            accentColor: ThemeBackend.surface0
                            iconColor: ThemeBackend.subtext0
                            autoToggle: false
                            flipped: pluginCard.expanded
                            onClicked: pluginCard.flip()
                        }

                        subSettings: Loader {
                            Layout.fillWidth: true
                            Layout.rightMargin: rootObj.s(12)
                            Layout.bottomMargin: rootObj.s(8)
                            active: pluginGroup.expandProgress > 0.001
                            sourceComponent: PluginDetails {
                                rootObj: pluginsTabRoot.rootObj
                                pluginId: pluginCard.pluginId
                            }
                        }
                    }
                }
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
