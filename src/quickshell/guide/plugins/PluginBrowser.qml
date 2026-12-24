pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../"
import "../../"
import "../../reusables"

GuideTab {
    id: browserRoot
    subTabIndex: 1

    readonly property var registry: PluginManager.registry || []
    readonly property bool loading: PluginManager.registryLoading
    readonly property string loadError: PluginManager.registryError
    readonly property bool stale: PluginManager.registryStale
    readonly property bool busy: PluginManager.busy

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

    component CardText: Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        color: ThemeBackend.subtext0
        font.family: ThemeBackend.fontFamily
        font.pixelSize: rootObj.s(11)
        horizontalAlignment: I18n.textAlignment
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
                        text: I18n.t("guide.plugins.browse.loading", "Loading the marketplace")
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
                            ? I18n.t("guide.plugins.browse.empty", "No plugins in the marketplace yet")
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
                        implicitHeight: cardCol.implicitHeight + browserRoot.rootObj.s(24)
                        radius: ThemeBackend.borderRadius
                        clip: true
                        color: cardGlass.active ? "transparent" : (cardHover.hovered ? Qt.alpha(ThemeBackend.surface0, 0.55) : Qt.alpha(ThemeBackend.surface0, 0.4))

                        Behavior on color { ColorAnimation { duration: 150 } }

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
                            anchors.margins: browserRoot.rootObj.s(12)
                            spacing: browserRoot.rootObj.s(10)

                            PluginPreview {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(width * 0.625)
                                source: card.modelData.preview || ""
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                layoutDirection: I18n.layoutDirection
                                spacing: browserRoot.rootObj.s(8)

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: browserRoot.rootObj.s(2)

                                    CardText {
                                        text: card.modelData.name || card.modelData.id
                                        color: ThemeBackend.text
                                        font.pixelSize: browserRoot.rootObj.s(13)
                                        elide: Text.ElideRight
                                    }

                                    CardText {
                                        text: ["v" + card.modelData.version, (card.modelData.authors || []).join(", ")].filter(part => part !== "").join("  •  ")
                                        elide: Text.ElideRight
                                    }
                                }

                                IconButton {
                                    size: browserRoot.rootObj.s(32)
                                    cornerRadius: ThemeBackend.borderRadius
                                    buttonIcon: "󰖟"
                                    iconFontSize: browserRoot.rootObj.s(15)
                                    accentColor: ThemeBackend.surface1
                                    textColor: ThemeBackend.text
                                    onClicked: Qt.openUrlExternally(card.modelData.homepage || "https://github.com/" + card.modelData.repo)
                                }

                                ClickButton {
                                    readonly property bool installed: card.actionKind === "installed"
                                    implicitHeight: browserRoot.rootObj.s(32)
                                    horizontalPadding: browserRoot.rootObj.s(14)
                                    enabled: !browserRoot.busy && !installed
                                    opacity: enabled ? 1.0 : 0.6
                                    buttonText: installed
                                        ? I18n.t("guide.plugins.browse.installed", "Installed")
                                        : (card.actionKind === "update"
                                            ? I18n.t("guide.plugins.update.button", "Update")
                                            : I18n.t("guide.plugins.install.button", "Install"))
                                    textFontSize: browserRoot.rootObj.s(12)
                                    accentColor: installed ? ThemeBackend.surface1 : ThemeBackend.mauve
                                    textColor: installed ? ThemeBackend.text : ThemeBackend.crust
                                    cornerRadius: ThemeBackend.borderRadius
                                    onClicked: PluginInstaller.open(card.modelData.id)
                                }
                            }

                            CardText {
                                visible: text !== ""
                                text: card.modelData.description || ""
                                wrapMode: Text.Wrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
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
