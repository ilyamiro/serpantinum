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

    readonly property int updateCount: pluginList.filter(function(info) { return pluginsTabRoot.hasUpdate(info); }).length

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
        if (info.source === "bundled") return { icon: "󰏗", label: I18n.t("guide.plugins.source.bundled", "Bundled"), tint: ThemeBackend.subtext0 };
        if (info.source === "nix") return { icon: "󱄅", label: I18n.t("guide.plugins.source.nix", "Nix"), tint: ThemeBackend.blue };
        if (info.source === "link") return { icon: "󰉋", label: I18n.t("guide.plugins.badge.local", "Local"), tint: ThemeBackend.subtext0 };
        if (info.approved) return { icon: "󰄬", label: I18n.t("guide.plugins.badge.checked", "Checked"), tint: ThemeBackend.green };
        return { icon: "󰀦", label: I18n.t("guide.plugins.badge.unchecked", "Unchecked"), tint: ThemeBackend.peach };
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

    function runUpdate(id) {
        actionError = "";
        PluginManager.update(id, function(ok, error) {
            if (!ok && error) actionError = error;
        });
    }

    function dismissError() {
        actionError = "";
        dismissedManagerError = managerError;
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
                border.width: 1
                border.color: Qt.alpha(ThemeBackend.red, 0.35)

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
                border.width: 1
                border.color: Qt.alpha(ThemeBackend.peach, 0.32)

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
                        visible: pluginsTabRoot.updateCount > 0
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
                        onClicked: pluginsTabRoot.runUpdate("")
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

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Qt.alpha(ThemeBackend.surface1, 0.3)
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.margins: rootObj.s(12)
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

                    Repeater {
                        model: ScriptModel {
                            values: pluginsTabRoot.filteredPlugins.map(info => info.id)
                        }

                        delegate: Rectangle {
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

                            Layout.fillWidth: true
                            implicitHeight: cardCol.implicitHeight
                            radius: ThemeBackend.borderRadius
                            clip: true
                            color: cardGlass.active
                                ? "transparent"
                                : (expanded
                                    ? Qt.alpha(ThemeBackend.surface1, 0.36)
                                    : (headerMa.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.34) : Qt.alpha(ThemeBackend.surface1, 0.22)))
                            border.width: 1
                            border.color: problemCount > 0 || revoked
                                ? Qt.alpha(ThemeBackend.red, 0.5)
                                : (expanded ? Qt.alpha(ThemeBackend.mauve, 0.4) : Qt.alpha(ThemeBackend.surface2, 0.25))

                            Behavior on color { ColorAnimation { duration: 150 } }
                            Behavior on border.color { ColorAnimation { duration: 150 } }

                            GlassFill {
                                id: cardGlass
                                anchors.fill: parent
                                radius: parent.radius
                                tintColor: pluginCard.expanded ? ThemeBackend.surface1 : ThemeBackend.surface0
                                tintAmount: pluginCard.expanded ? 0.3 : (headerMa.containsMouse ? 0.32 : 0.22)
                                Behavior on tintAmount { NumberAnimation { duration: 150 } }
                            }

                            ColumnLayout {
                                id: cardCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                spacing: 0

                                Item {
                                    Layout.fillWidth: true
                                    implicitHeight: headerRow.implicitHeight + rootObj.s(20)

                                    MouseArea {
                                        id: headerMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: pluginsTabRoot.expandedId = pluginCard.expanded ? "" : pluginCard.pluginId
                                    }

                                    RowLayout {
                                        id: headerRow
                                        layoutDirection: I18n.layoutDirection
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.leftMargin: rootObj.s(12)
                                        anchors.rightMargin: rootObj.s(10)
                                        spacing: rootObj.s(12)

                                        PluginIconBox {
                                            rootObj: pluginsTabRoot.rootObj
                                            icon: pluginCard.info.icon || ""
                                            pluginDir: pluginCard.info.dir || ""
                                            boxSize: 36
                                            glyphSize: 18
                                            muted: pluginCard.inactive
                                            Layout.alignment: Qt.AlignVCenter
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            Layout.alignment: Qt.AlignVCenter
                                            spacing: rootObj.s(3)

                                            RowLayout {
                                                id: titleLine
                                                layoutDirection: I18n.layoutDirection
                                                Layout.fillWidth: true
                                                spacing: rootObj.s(6)

                                                Text {
                                                    text: pluginsTabRoot.displayName(pluginCard.info)
                                                    color: pluginCard.inactive ? ThemeBackend.subtext0 : ThemeBackend.text
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: rootObj.s(13)
                                                    font.bold: true
                                                    elide: Text.ElideRight
                                                    Layout.maximumWidth: Math.max(0, titleLine.width - badgesRow.implicitWidth - titleLine.spacing)
                                                }

                                                Row {
                                                    id: badgesRow
                                                    layoutDirection: I18n.layoutDirection
                                                    spacing: rootObj.s(5)

                                                    Rectangle {
                                                        visible: Boolean(pluginCard.info.version)
                                                        implicitWidth: versionPillText.implicitWidth + rootObj.s(10)
                                                        implicitHeight: rootObj.s(18)
                                                        radius: rootObj.s(5)
                                                        color: Qt.alpha(ThemeBackend.surface0, 0.7)

                                                        Text {
                                                            id: versionPillText
                                                            anchors.centerIn: parent
                                                            text: "v" + (pluginCard.info.version || "")
                                                            color: ThemeBackend.subtext1
                                                            font.family: ThemeBackend.fontFamily
                                                            font.pixelSize: rootObj.s(10)
                                                        }
                                                    }

                                                    Rectangle {
                                                        implicitWidth: srcPillRow.implicitWidth + rootObj.s(10)
                                                        implicitHeight: rootObj.s(18)
                                                        radius: rootObj.s(5)
                                                        color: Qt.alpha(ThemeBackend.surface0, 0.7)

                                                        RowLayout {
                                                            id: srcPillRow
                                                            layoutDirection: I18n.layoutDirection
                                                            anchors.centerIn: parent
                                                            spacing: rootObj.s(4)

                                                            Text {
                                                                text: pluginCard.trust.icon
                                                                color: pluginCard.trust.tint
                                                                font.family: ThemeBackend.iconFont
                                                                font.pixelSize: rootObj.s(10)
                                                            }

                                                            Text {
                                                                text: pluginCard.trust.label
                                                                color: pluginCard.trust.tint
                                                                font.family: ThemeBackend.fontFamily
                                                                font.pixelSize: rootObj.s(10)
                                                            }
                                                        }
                                                    }

                                                    Rectangle {
                                                        visible: pluginCard.revoked
                                                        implicitWidth: revokedText.implicitWidth + rootObj.s(10)
                                                        implicitHeight: rootObj.s(18)
                                                        radius: rootObj.s(5)
                                                        color: Qt.alpha(ThemeBackend.red, 0.16)

                                                        Text {
                                                            id: revokedText
                                                            anchors.centerIn: parent
                                                            text: I18n.t("guide.plugins.badge.revoked", "Revoked")
                                                            color: ThemeBackend.red
                                                            font.family: ThemeBackend.fontFamily
                                                            font.pixelSize: rootObj.s(10)
                                                            font.weight: Font.Medium
                                                        }
                                                    }

                                                    Rectangle {
                                                        visible: pluginCard.problemCount > 0
                                                        implicitWidth: probRow.implicitWidth + rootObj.s(10)
                                                        implicitHeight: rootObj.s(18)
                                                        radius: rootObj.s(5)
                                                        color: Qt.alpha(ThemeBackend.red, 0.16)

                                                        RowLayout {
                                                            id: probRow
                                                            layoutDirection: I18n.layoutDirection
                                                            anchors.centerIn: parent
                                                            spacing: rootObj.s(4)

                                                            Text {
                                                                text: "󰀦"
                                                                color: ThemeBackend.red
                                                                font.family: ThemeBackend.iconFont
                                                                font.pixelSize: rootObj.s(10)
                                                            }

                                                            Text {
                                                                text: I18n.t("guide.plugins.problems_count", { count: pluginCard.problemCount })
                                                                color: ThemeBackend.red
                                                                font.family: ThemeBackend.fontFamily
                                                                font.pixelSize: rootObj.s(10)
                                                                font.weight: Font.Medium
                                                            }
                                                        }
                                                    }
                                                }

                                                Item { Layout.fillWidth: true }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: pluginsTabRoot.plainDescription(pluginCard.info)
                                                color: ThemeBackend.subtext0
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: rootObj.s(11)
                                                horizontalAlignment: I18n.textAlignment
                                                elide: Text.ElideRight
                                            }
                                        }

                                        ClickButton {
                                            Layout.alignment: Qt.AlignVCenter
                                            visible: pluginCard.pendingUpdate
                                            implicitHeight: rootObj.s(28)
                                            horizontalPadding: rootObj.s(10)
                                            enabled: !pluginsTabRoot.busy
                                            opacity: enabled ? 1.0 : 0.5
                                            buttonText: I18n.t("guide.plugins.update.button", "Update")
                                            buttonIcon: "󰚰"
                                            iconFontSize: rootObj.s(13)
                                            textFontSize: rootObj.s(11)
                                            accentColor: ThemeBackend.mauve
                                            textColor: ThemeBackend.crust
                                            cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                                            onClicked: pluginsTabRoot.runUpdate(pluginCard.pluginId)
                                        }

                                        Toggle {
                                            Layout.alignment: Qt.AlignVCenter
                                            Binding on checked { value: pluginCard.info.enabled === true }
                                            accentColor: ThemeBackend.mauve
                                            baseColor: ThemeBackend.surface1
                                            handleColor: ThemeBackend.crust
                                            handleOffColor: ThemeBackend.text
                                            onToggled: function(val) { PluginManager.setEnabled(pluginCard.pluginId, val); }
                                        }

                                        FlipIcon {
                                            Layout.alignment: Qt.AlignVCenter
                                            size: rootObj.s(28)
                                            cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                                            accentColor: ThemeBackend.surface0
                                            iconColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                                            autoToggle: false
                                            flipped: pluginCard.expanded
                                            onClicked: pluginsTabRoot.expandedId = pluginCard.expanded ? "" : pluginCard.pluginId
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: rootObj.s(12)
                                    Layout.rightMargin: rootObj.s(10)
                                    Layout.bottomMargin: rootObj.s(10)
                                    visible: pluginCard.revoked
                                    layoutDirection: I18n.layoutDirection
                                    spacing: rootObj.s(10)

                                    Text {
                                        Layout.fillWidth: true
                                        text: I18n.t("guide.plugins.revoked_notice", "Not loaded, this plugin was revoked") + ": " + (pluginCard.info.revokedReason || "")
                                        textFormat: Text.PlainText
                                        color: ThemeBackend.red
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: rootObj.s(11)
                                        horizontalAlignment: I18n.textAlignment
                                        wrapMode: Text.Wrap
                                    }

                                    ClickButton {
                                        visible: pluginCard.info.source !== "bundled" && pluginCard.info.source !== "nix"
                                        implicitHeight: rootObj.s(28)
                                        horizontalPadding: rootObj.s(10)
                                        enabled: !pluginsTabRoot.busy
                                        opacity: enabled ? 1.0 : 0.5
                                        buttonText: I18n.t("guide.plugins.remove", "Remove")
                                        buttonIcon: "󰆴"
                                        iconFontSize: rootObj.s(13)
                                        textFontSize: rootObj.s(11)
                                        accentColor: ThemeBackend.red
                                        textColor: ThemeBackend.crust
                                        cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                                        onClicked: PluginManager.remove(pluginCard.pluginId, false, function() {})
                                    }
                                }

                                Item {
                                    id: drawerWrapper
                                    Layout.fillWidth: true
                                    clip: true
                                    property real openProgress: pluginCard.expanded ? 1.0 : 0.0
                                    Behavior on openProgress { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                    visible: openProgress > 0.001
                                    opacity: openProgress
                                    implicitHeight: (detailsLoader.item ? detailsLoader.item.implicitHeight : 0) * openProgress

                                    Loader {
                                        id: detailsLoader
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        active: pluginCard.expanded || drawerWrapper.openProgress > 0.001
                                        sourceComponent: PluginDetails {
                                            width: detailsLoader.width
                                            rootObj: pluginsTabRoot.rootObj
                                            pluginId: pluginCard.pluginId
                                            hasUpdate: pluginCard.pendingUpdate
                                            onUpdateRequested: function(id) { pluginsTabRoot.runUpdate(id); }
                                        }
                                    }
                                }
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
