pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import "../"
import "../../"
import "../../reusables"
import "../../plugins/Permissions.js" as Permissions

GuideTab {
    id: browserRoot
    subTabIndex: 1

    readonly property var registry: PluginManager.registry || []
    readonly property bool loading: PluginManager.registryLoading
    readonly property string loadError: PluginManager.registryError
    readonly property bool stale: PluginManager.registryStale
    readonly property bool busy: PluginManager.busy
    readonly property var sensitivePermissions: ["exec", "power", "shell-settings"]

    property string query: ""
    property string activeTag: ""

    readonly property var allTags: {
        let seen = {};
        let tags = [];
        for (let i = 0; i < registry.length; i++) {
            let list = registry[i].tags || [];
            for (let j = 0; j < list.length; j++) {
                if (!seen[list[j]]) {
                    seen[list[j]] = true;
                    tags.push(list[j]);
                }
            }
        }
        return tags.sort();
    }

    readonly property var filtered: {
        let q = query.trim().toLowerCase();
        return registry.filter(function(entry) {
            if (activeTag !== "" && (entry.tags || []).indexOf(activeTag) < 0) return false;
            if (q === "") return true;
            let haystack = [entry.name || "", entry.id || "", entry.description || ""].concat(entry.tags || [], entry.authors || []);
            return haystack.join("\n").toLowerCase().indexOf(q) >= 0;
        });
    }

    function refresh(force) {
        PluginManager.refreshRegistry(force, function() {});
    }

    function permissionLabel(id) {
        return I18n.t("plugins.permissions." + id + ".label", id);
    }

    function permissionIcon(id) {
        let p = Permissions.find(id);
        return p ? p.icon : "󰋗";
    }

    function isSensitive(id) {
        return sensitivePermissions.indexOf(id) >= 0;
    }

    function actionState(entry) {
        if (!entry.installed) return "install";
        let source = entry.installed.source;
        if ((source === "github" || source === "url") && entry.commit !== entry.installed.commit) return "update";
        return "installed";
    }

    onVisibleChanged: {
        if (visible) refresh(false);
    }
    Component.onCompleted: {
        if (visible) refresh(false);
    }

    component Chip: Rectangle {
        id: chip
        property string label: ""
        property bool active: false
        signal clicked()

        implicitWidth: chipText.implicitWidth + browserRoot.rootObj.s(20)
        implicitHeight: browserRoot.rootObj.s(26)
        radius: height / 2
        color: active ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.surface1, chipMouse.containsMouse ? 0.85 : 0.5)

        Behavior on color { ColorAnimation { duration: 150 } }

        Text {
            id: chipText
            anchors.centerIn: parent
            text: chip.label
            color: chip.active ? ThemeBackend.crust : ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: browserRoot.rootObj.s(11)
            font.weight: chip.active ? Font.Bold : Font.Normal
        }

        MouseArea {
            id: chipMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                Sounds.playSfx("reusables/iconbutton/click.wav");
                chip.clicked();
            }
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(8)
        contentWidth: width
        contentHeight: browserCol.implicitHeight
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
            id: browserCol
            width: parent.width
            spacing: rootObj.s(8)

            SettingsBlob {
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.margins: rootObj.s(12)
                    spacing: rootObj.s(10)

                    RowLayout {
                        layoutDirection: I18n.layoutDirection
                        Layout.fillWidth: true
                        spacing: rootObj.s(8)

                        Input {
                            Layout.fillWidth: true
                            implicitHeight: rootObj.s(34)
                            text: browserRoot.query
                            leadingIcon: "󰍉"
                            showClearButton: true
                            placeholderText: I18n.t("guide.plugins.browse.search", "Search plugins")
                            baseColor: ThemeBackend.surface0
                            accentColor: ThemeBackend.mauve
                            textColor: ThemeBackend.text
                            subTextColor: ThemeBackend.subtext0
                            borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius
                            fontPixelSize: rootObj.s(12)
                            onTextEdited: function(newText) { browserRoot.query = newText; }
                            onCleared: browserRoot.query = ""
                        }

                        ClickButton {
                            implicitHeight: rootObj.s(34)
                            horizontalPadding: rootObj.s(14)
                            enabled: !browserRoot.loading
                            opacity: enabled ? 1.0 : 0.5
                            buttonText: I18n.t("guide.plugins.browse.refresh", "Refresh")
                            buttonIcon: "󰑓"
                            iconFontSize: rootObj.s(15)
                            textFontSize: rootObj.s(12)
                            accentColor: ThemeBackend.surface1
                            textColor: ThemeBackend.text
                            cornerRadius: ThemeBackend.borderRadius
                            onClicked: browserRoot.refresh(true)
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: rootObj.s(6)
                        visible: browserRoot.allTags.length > 0

                        Chip {
                            label: I18n.t("guide.plugins.browse.all_tags", "All")
                            active: browserRoot.activeTag === ""
                            onClicked: browserRoot.activeTag = ""
                        }

                        Repeater {
                            model: browserRoot.allTags

                            delegate: Chip {
                                required property string modelData
                                label: modelData
                                active: browserRoot.activeTag === modelData
                                onClicked: browserRoot.activeTag = active ? "" : modelData
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: notice
                readonly property color tint: browserRoot.loadError !== "" && !browserRoot.stale ? ThemeBackend.red : ThemeBackend.peach

                Layout.fillWidth: true
                visible: !browserRoot.loading && (browserRoot.loadError !== "" || browserRoot.stale)
                implicitHeight: noticeRow.implicitHeight + rootObj.s(20)
                radius: ThemeBackend.borderRadius
                color: Qt.alpha(tint, 0.14)
                border.width: 1
                border.color: Qt.alpha(tint, 0.35)

                RowLayout {
                    id: noticeRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: rootObj.s(14)
                    anchors.rightMargin: rootObj.s(14)
                    layoutDirection: I18n.layoutDirection
                    spacing: rootObj.s(8)

                    Text {
                        text: "󰀦"
                        color: notice.tint
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: rootObj.s(14)
                    }

                    Text {
                        Layout.fillWidth: true
                        text: {
                            let lines = [];
                            if (browserRoot.stale) lines.push(I18n.t("guide.plugins.browse.stale", "Could not refresh, showing the last saved list"));
                            if (browserRoot.loadError !== "") lines.push(browserRoot.loadError);
                            return lines.join("\n");
                        }
                        textFormat: Text.PlainText
                        color: notice.tint
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(11)
                        horizontalAlignment: I18n.textAlignment
                        wrapMode: Text.Wrap
                    }
                }
            }

            SettingsBlob {
                visible: browserRoot.loading && browserRoot.registry.length === 0

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: rootObj.s(28)
                    Layout.bottomMargin: rootObj.s(28)
                    Layout.leftMargin: rootObj.s(16)
                    Layout.rightMargin: rootObj.s(16)
                    spacing: rootObj.s(10)

                    LoaderIcon {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: rootObj.s(40)
                        implicitHeight: rootObj.s(40)
                        accentColor: ThemeBackend.mauve
                        running: browserRoot.loading && browserRoot.registry.length === 0
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: I18n.t("guide.plugins.browse.loading", "Loading the registry")
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(12)
                    }
                }
            }

            SettingsBlob {
                visible: !browserRoot.loading && browserRoot.filtered.length === 0

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: rootObj.s(28)
                    Layout.bottomMargin: rootObj.s(28)
                    Layout.leftMargin: rootObj.s(20)
                    Layout.rightMargin: rootObj.s(20)
                    spacing: rootObj.s(8)

                    PluginIconBox {
                        Layout.alignment: Qt.AlignHCenter
                        rootObj: browserRoot.rootObj
                        icon: browserRoot.registry.length === 0 ? "󰀻" : "󰍉"
                        boxSize: 44
                        glyphSize: 22
                        muted: true
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: browserRoot.registry.length === 0
                            ? I18n.t("guide.plugins.browse.empty", "No plugins in the registry yet")
                            : I18n.t("guide.plugins.browse.no_results", "No plugins match your search")
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(13)
                        font.bold: true
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: browserRoot.registry.length === 0
                            ? I18n.t("guide.plugins.browse.empty_marketplace_hint", "Check your connection and try refreshing")
                            : I18n.t("guide.plugins.browse.no_results_hint", "Try another search term or clear the active filter")
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(11)
                        wrapMode: Text.WordWrap
                    }

                    ClickButton {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: rootObj.s(4)
                        visible: browserRoot.registry.length > 0
                        implicitHeight: rootObj.s(32)
                        horizontalPadding: rootObj.s(14)
                        buttonText: I18n.t("guide.plugins.browse.clear_filters", "Clear filters")
                        buttonIcon: "󰅖"
                        iconFontSize: rootObj.s(14)
                        textFontSize: rootObj.s(12)
                        accentColor: ThemeBackend.surface1
                        textColor: ThemeBackend.text
                        cornerRadius: ThemeBackend.borderRadius
                        onClicked: {
                            browserRoot.query = "";
                            browserRoot.activeTag = "";
                        }
                    }
                }
            }

            Grid {
                id: cardsGrid
                Layout.fillWidth: true
                visible: browserRoot.filtered.length > 0
                columns: browserCol.width >= rootObj.s(560) ? 2 : 1
                rowSpacing: rootObj.s(8)
                columnSpacing: rootObj.s(8)

                readonly property real cardWidth: Math.max(0, (browserCol.width - columnSpacing * (columns - 1)) / columns)

                Repeater {
                    model: browserRoot.filtered

                    delegate: Rectangle {
                        id: card
                        required property var modelData
                        readonly property string actionKind: browserRoot.actionState(modelData)

                        width: cardsGrid.cardWidth
                        implicitHeight: cardCol.implicitHeight
                        radius: ThemeBackend.borderRadius
                        clip: true
                        color: cardGlass.active ? "transparent" : (cardHover.hovered ? Qt.alpha(ThemeBackend.surface0, 0.55) : Qt.alpha(ThemeBackend.surface0, 0.4))
                        border.width: 1
                        border.color: cardHover.hovered ? Qt.alpha(ThemeBackend.surface2, 0.45) : Qt.alpha(ThemeBackend.surface1, 0.3)

                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        HoverHandler {
                            id: cardHover
                        }

                        GlassFill {
                            id: cardGlass
                            anchors.fill: parent
                            radius: parent.radius
                            tintColor: ThemeBackend.surface0
                            tintAmount: cardHover.hovered ? 0.34 : 0.25
                            Behavior on tintAmount { NumberAnimation { duration: 150 } }
                        }

                        ColumnLayout {
                            id: cardCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            spacing: 0

                            Rectangle {
                                id: shotBox
                                Layout.fillWidth: true
                                Layout.preferredHeight: visible ? browserRoot.rootObj.s(128) : 0
                                visible: shotImg.status === Image.Ready
                                color: Qt.alpha(ThemeBackend.mantle, 0.6)

                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskSource: shotMask
                                }

                                Item {
                                    id: shotMask
                                    anchors.fill: parent
                                    visible: false
                                    layer.enabled: true

                                    Rectangle {
                                        width: parent.width
                                        height: parent.height + ThemeBackend.borderRadius * 2
                                        radius: ThemeBackend.borderRadius
                                        color: "white"
                                    }
                                }

                                Image {
                                    id: shotImg
                                    anchors.fill: parent
                                    source: card.modelData.screenshot || ""
                                    asynchronous: true
                                    fillMode: Image.PreserveAspectCrop
                                    smooth: true
                                    mipmap: true
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.margins: browserRoot.rootObj.s(12)
                                spacing: browserRoot.rootObj.s(8)

                                RowLayout {
                                    layoutDirection: I18n.layoutDirection
                                    Layout.fillWidth: true
                                    spacing: browserRoot.rootObj.s(10)

                                    PluginIconBox {
                                        rootObj: browserRoot.rootObj
                                        icon: card.modelData.icon || ""
                                        boxSize: 36
                                        glyphSize: 18
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: browserRoot.rootObj.s(2)

                                        RowLayout {
                                            id: cardTitleRow
                                            layoutDirection: I18n.layoutDirection
                                            Layout.fillWidth: true
                                            spacing: browserRoot.rootObj.s(6)

                                            Text {
                                                text: card.modelData.name || card.modelData.id
                                                color: ThemeBackend.text
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: browserRoot.rootObj.s(13)
                                                font.bold: true
                                                elide: Text.ElideRight
                                                Layout.maximumWidth: Math.max(0, cardTitleRow.width - (cardVerPill.visible ? cardVerPill.implicitWidth + cardTitleRow.spacing : 0))
                                            }

                                            Rectangle {
                                                id: cardVerPill
                                                visible: Boolean(card.modelData.version)
                                                implicitWidth: cardVerText.implicitWidth + browserRoot.rootObj.s(8)
                                                implicitHeight: browserRoot.rootObj.s(18)
                                                radius: browserRoot.rootObj.s(5)
                                                color: Qt.alpha(ThemeBackend.surface1, 0.7)

                                                Text {
                                                    id: cardVerText
                                                    anchors.centerIn: parent
                                                    text: "v" + (card.modelData.version || "")
                                                    color: ThemeBackend.subtext1
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: browserRoot.rootObj.s(10)
                                                }
                                            }

                                            Item { Layout.fillWidth: true }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            visible: text !== ""
                                            text: (card.modelData.authors || []).join(", ")
                                            color: ThemeBackend.subtext0
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: browserRoot.rootObj.s(11)
                                            horizontalAlignment: I18n.textAlignment
                                            elide: Text.ElideRight
                                        }
                                    }

                                    IconButton {
                                        visible: Boolean(card.modelData.homepage)
                                        size: browserRoot.rootObj.s(28)
                                        cornerRadius: Math.min(ThemeBackend.borderRadius, browserRoot.rootObj.s(8))
                                        buttonIcon: "󰖟"
                                        iconFontSize: browserRoot.rootObj.s(14)
                                        accentColor: ThemeBackend.surface1
                                        textColor: ThemeBackend.text
                                        Layout.alignment: Qt.AlignVCenter
                                        onClicked: Qt.openUrlExternally(card.modelData.homepage)
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: text !== ""
                                    text: card.modelData.description || ""
                                    color: ThemeBackend.subtext0
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: browserRoot.rootObj.s(12)
                                    horizontalAlignment: I18n.textAlignment
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }

                                Flow {
                                    Layout.fillWidth: true
                                    spacing: browserRoot.rootObj.s(5)
                                    visible: (card.modelData.tags || []).length > 0

                                    Repeater {
                                        model: card.modelData.tags || []

                                        delegate: Rectangle {
                                            id: tagPill
                                            required property string modelData
                                            implicitWidth: tagText.implicitWidth + browserRoot.rootObj.s(12)
                                            implicitHeight: browserRoot.rootObj.s(20)
                                            radius: browserRoot.rootObj.s(5)
                                            color: browserRoot.activeTag === modelData
                                                ? Qt.alpha(ThemeBackend.mauve, 0.25)
                                                : Qt.alpha(ThemeBackend.mauve, tagMa.containsMouse ? 0.18 : 0.1)

                                            Text {
                                                id: tagText
                                                anchors.centerIn: parent
                                                text: "#" + tagPill.modelData
                                                color: ThemeBackend.mauve
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: browserRoot.rootObj.s(10)
                                            }

                                            MouseArea {
                                                id: tagMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: browserRoot.activeTag = browserRoot.activeTag === tagPill.modelData ? "" : tagPill.modelData
                                            }
                                        }
                                    }
                                }

                                Flow {
                                    Layout.fillWidth: true
                                    spacing: browserRoot.rootObj.s(5)
                                    visible: (card.modelData.permissions || []).length > 0

                                    Repeater {
                                        model: card.modelData.permissions || []

                                        delegate: Rectangle {
                                            id: badge
                                            required property string modelData
                                            readonly property bool sensitive: browserRoot.isSensitive(modelData)

                                            implicitWidth: badgeRow.implicitWidth + browserRoot.rootObj.s(12)
                                            implicitHeight: browserRoot.rootObj.s(20)
                                            radius: height / 2
                                            color: sensitive ? Qt.alpha(ThemeBackend.peach, 0.14) : Qt.alpha(ThemeBackend.surface1, 0.6)

                                            RowLayout {
                                                id: badgeRow
                                                layoutDirection: I18n.layoutDirection
                                                anchors.centerIn: parent
                                                spacing: browserRoot.rootObj.s(4)

                                                Text {
                                                    text: browserRoot.permissionIcon(badge.modelData)
                                                    color: badge.sensitive ? ThemeBackend.peach : ThemeBackend.subtext0
                                                    font.family: ThemeBackend.iconFont
                                                    font.pixelSize: browserRoot.rootObj.s(10)
                                                }

                                                Text {
                                                    text: browserRoot.permissionLabel(badge.modelData)
                                                    color: badge.sensitive ? ThemeBackend.peach : ThemeBackend.subtext0
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: browserRoot.rootObj.s(10)
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 1
                                    color: Qt.alpha(ThemeBackend.surface1, 0.35)
                                }

                                RowLayout {
                                    layoutDirection: I18n.layoutDirection
                                    Layout.fillWidth: true
                                    spacing: browserRoot.rootObj.s(8)

                                    Text {
                                        Layout.fillWidth: true
                                        text: card.modelData.repo || ""
                                        color: ThemeBackend.subtext0
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: browserRoot.rootObj.s(10)
                                        horizontalAlignment: I18n.textAlignment
                                        elide: Text.ElideMiddle
                                    }

                                    Rectangle {
                                        visible: card.actionKind === "installed"
                                        implicitWidth: installedRow.implicitWidth + browserRoot.rootObj.s(16)
                                        implicitHeight: browserRoot.rootObj.s(30)
                                        radius: Math.min(ThemeBackend.borderRadius, browserRoot.rootObj.s(8))
                                        color: Qt.alpha(ThemeBackend.green, 0.14)

                                        RowLayout {
                                            id: installedRow
                                            layoutDirection: I18n.layoutDirection
                                            anchors.centerIn: parent
                                            spacing: browserRoot.rootObj.s(5)

                                            Text {
                                                text: "󰄬"
                                                color: ThemeBackend.green
                                                font.family: ThemeBackend.iconFont
                                                font.pixelSize: browserRoot.rootObj.s(13)
                                            }

                                            Text {
                                                text: I18n.t("guide.plugins.browse.installed", "Installed")
                                                color: ThemeBackend.green
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: browserRoot.rootObj.s(11)
                                                font.weight: Font.Medium
                                            }
                                        }
                                    }

                                    ClickButton {
                                        visible: card.actionKind !== "installed"
                                        implicitHeight: browserRoot.rootObj.s(30)
                                        horizontalPadding: browserRoot.rootObj.s(14)
                                        enabled: !browserRoot.busy
                                        opacity: enabled ? 1.0 : 0.5
                                        buttonText: card.actionKind === "update"
                                            ? I18n.t("guide.plugins.update.button", "Update")
                                            : I18n.t("guide.plugins.install.button", "Install")
                                        buttonIcon: card.actionKind === "update" ? "󰚰" : "󰇚"
                                        iconFontSize: browserRoot.rootObj.s(14)
                                        textFontSize: browserRoot.rootObj.s(11)
                                        accentColor: ThemeBackend.mauve
                                        textColor: ThemeBackend.crust
                                        cornerRadius: Math.min(ThemeBackend.borderRadius, browserRoot.rootObj.s(8))
                                        onClicked: PluginInstaller.open(card.modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.topMargin: rootObj.s(8)
                Layout.bottomMargin: rootObj.s(8)
                text: I18n.t("guide.plugins.browse.terminal_hint", "Plugins outside the marketplace can be installed from the terminal with serpantinum plugin install owner/repo, at your own risk")
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(11)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
        }
    }
}
