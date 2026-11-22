pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../"
import "../../"
import "../../reusables"

GuideTab {
    id: browserRoot

    readonly property bool managerReady: typeof PluginManager !== "undefined"
    readonly property var registry: managerReady && PluginManager.registry ? PluginManager.registry : []
    readonly property var sources: managerReady && PluginManager.registrySources ? PluginManager.registrySources : []
    readonly property bool loading: managerReady && Boolean(PluginManager.registryLoading)
    readonly property bool busy: managerReady && PluginManager.busy
    readonly property var extraSources: {
        let raw = (typeof Config !== "undefined" && Config.rawSettings) ? Config.rawSettings.plugins : null;
        return raw && Array.isArray(raw.registries) ? raw.registries : [];
    }

    property string query: ""
    property string activeTag: ""
    property string newSource: ""
    property bool requested: false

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

    readonly property var failedSources: sources.filter(function(src) { return src.ok === false; })

    function refresh(force) {
        if (managerReady) PluginManager.refreshRegistry(force, function() {});
    }

    function requestOnce() {
        if (requested || !visible) return;
        requested = true;
        refresh(false);
    }

    function sourceInfo(source) {
        for (let i = 0; i < sources.length; i++) {
            if (sources[i].source === source) return sources[i];
        }
        return null;
    }

    function sourceDescription(source) {
        let info = sourceInfo(source);
        if (!info) return "";
        if (info.ok === false) return info.error || "";
        return I18n.t("guide.plugins.browse.source_count", { count: info.count });
    }

    function addSource() {
        let value = newSource.trim();
        if (value === "" || !managerReady) return;
        PluginManager.addRegistry(value);
        newSource = "";
    }

    function permissionLabel(id) {
        return I18n.t("plugins.permissions." + id + ".label", id);
    }

    function actionState(entry) {
        if (!entry.installed) return "install";
        let source = entry.installed.source;
        if ((source === "github" || source === "url") && entry.version && entry.version !== entry.installed.version) return "update";
        return "installed";
    }

    onVisibleChanged: requestOnce()
    Component.onCompleted: requestOnce()

    component Chip: Rectangle {
        id: chip
        property string label: ""
        property bool active: false
        signal clicked()

        implicitWidth: chipText.implicitWidth + browserRoot.rootObj.s(20)
        implicitHeight: browserRoot.rootObj.s(26)
        radius: height / 2
        color: active ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.surface1, chipMouse.containsMouse ? 0.8 : 0.5)

        Text {
            id: chipText
            anchors.centerIn: parent
            text: chip.label
            color: chip.active ? ThemeBackend.crust : ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: browserRoot.rootObj.s(11)
        }

        MouseArea {
            id: chipMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(8)
        contentHeight: browserCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: browserCol
            width: parent.width
            spacing: rootObj.s(6)

            RowLayout {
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
                Layout.leftMargin: rootObj.s(2)
                spacing: rootObj.s(6)
                visible: browserRoot.allTags.length > 0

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

            Repeater {
                model: browserRoot.failedSources

                delegate: Text {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.leftMargin: rootObj.s(4)
                    text: modelData.source + ": " + (modelData.error || "")
                    color: ThemeBackend.red
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(11)
                    wrapMode: Text.WordWrap
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.margins: rootObj.s(14)
                visible: browserRoot.loading && browserRoot.registry.length === 0
                text: I18n.t("guide.plugins.browse.loading", "Loading the registry")
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(12)
                horizontalAlignment: Text.AlignHCenter
            }

            Text {
                Layout.fillWidth: true
                Layout.margins: rootObj.s(14)
                visible: !browserRoot.loading && browserRoot.filtered.length === 0
                text: browserRoot.registry.length === 0
                    ? I18n.t("guide.plugins.browse.empty", "No plugins in the registry yet")
                    : I18n.t("guide.plugins.browse.no_results", "No plugins match your search")
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(12)
                horizontalAlignment: Text.AlignHCenter
            }

            Repeater {
                model: browserRoot.filtered

                delegate: Rectangle {
                    id: card
                    required property var modelData
                    readonly property string actionKind: browserRoot.actionState(modelData)
                    readonly property string installTarget: modelData.repo + (modelData.ref ? "@" + modelData.ref : "")

                    Layout.fillWidth: true
                    Layout.preferredHeight: cardCol.implicitHeight + browserRoot.rootObj.s(24)
                    radius: ThemeBackend.borderRadius
                    color: Qt.alpha(ThemeBackend.surface0, 0.4)

                    ColumnLayout {
                        id: cardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: browserRoot.rootObj.s(12)
                        spacing: browserRoot.rootObj.s(8)

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: browserRoot.rootObj.s(10)

                            Text {
                                text: card.modelData.icon || "󰏗"
                                color: ThemeBackend.mauve
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: browserRoot.rootObj.s(24)
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: card.modelData.name + (card.modelData.version ? "  " + card.modelData.version : "")
                                    color: ThemeBackend.text
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: browserRoot.rootObj.s(13)
                                    font.bold: true
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: text !== ""
                                    text: (card.modelData.authors || []).join(", ")
                                    color: ThemeBackend.subtext0
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: browserRoot.rootObj.s(11)
                                    elide: Text.ElideRight
                                }
                            }

                            ClickButton {
                                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                implicitHeight: browserRoot.rootObj.s(32)
                                horizontalPadding: browserRoot.rootObj.s(14)
                                enabled: card.actionKind !== "installed" && !browserRoot.busy
                                opacity: enabled ? 1.0 : 0.5
                                buttonText: card.actionKind === "installed"
                                    ? I18n.t("guide.plugins.browse.installed", "Installed")
                                    : (card.actionKind === "update" ? I18n.t("guide.plugins.update.button", "Update") : I18n.t("guide.plugins.install.button", "Install"))
                                buttonIcon: card.actionKind === "installed" ? "󰄬" : (card.actionKind === "update" ? "󰚰" : "󰇚")
                                iconFontSize: browserRoot.rootObj.s(15)
                                textFontSize: browserRoot.rootObj.s(12)
                                accentColor: card.actionKind === "installed" ? ThemeBackend.surface1 : ThemeBackend.mauve
                                textColor: card.actionKind === "installed" ? ThemeBackend.text : ThemeBackend.crust
                                cornerRadius: ThemeBackend.borderRadius
                                onClicked: {
                                    if (card.actionKind === "update") PluginManager.update(card.modelData.id, function() { browserRoot.refresh(false); });
                                    else installFlow.start(card.installTarget);
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: card.modelData.description || ""
                            color: ThemeBackend.subtext0
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: browserRoot.rootObj.s(12)
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: browserRoot.rootObj.s(6)
                            visible: (card.modelData.tags || []).length > 0

                            Repeater {
                                model: card.modelData.tags || []

                                delegate: Text {
                                    required property string modelData
                                    text: "#" + modelData
                                    color: ThemeBackend.mauve
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: browserRoot.rootObj.s(11)
                                }
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: browserRoot.rootObj.s(6)
                            visible: (card.modelData.permissions || []).length > 0

                            Repeater {
                                model: card.modelData.permissions || []

                                delegate: Rectangle {
                                    id: badge
                                    required property string modelData
                                    implicitWidth: badgeText.implicitWidth + browserRoot.rootObj.s(14)
                                    implicitHeight: browserRoot.rootObj.s(22)
                                    radius: height / 2
                                    color: Qt.alpha(ThemeBackend.surface1, 0.6)

                                    Text {
                                        id: badgeText
                                        anchors.centerIn: parent
                                        text: browserRoot.permissionLabel(badge.modelData)
                                        color: ThemeBackend.subtext0
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: browserRoot.rootObj.s(10)
                                    }
                                }
                            }
                        }

                        Image {
                            Layout.fillWidth: true
                            Layout.preferredHeight: visible ? browserRoot.rootObj.s(150) : 0
                            visible: status === Image.Ready
                            source: card.modelData.screenshot || ""
                            asynchronous: true
                            fillMode: Image.PreserveAspectFit
                            horizontalAlignment: Image.AlignLeft
                        }

                        PluginInstallFlow {
                            id: installFlow
                            rootObj: browserRoot.rootObj
                            onInstalled: browserRoot.refresh(false)
                        }
                    }
                }
            }

            SettingsBlob {
                SettingsRow {
                    rootObj: browserRoot.rootObj
                    icon: "󰒍"
                    searchable: false
                    title: I18n.t("guide.plugins.browse.sources_title", "Registry sources")
                    description: I18n.t("guide.plugins.browse.sources_desc", "Where the plugin list comes from")
                }

                SettingsRow {
                    rootObj: browserRoot.rootObj
                    searchable: false
                    title: I18n.t("guide.plugins.browse.builtin", "Built-in")
                    description: browserRoot.sources.length > 0 ? I18n.t("guide.plugins.browse.source_count", { count: browserRoot.sources[0].count }) : ""
                }

                Repeater {
                    model: browserRoot.extraSources

                    delegate: SettingsRow {
                        required property string modelData
                        rootObj: browserRoot.rootObj
                        searchable: false
                        title: modelData
                        description: browserRoot.sourceDescription(modelData)

                        ClickButton {
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            implicitHeight: browserRoot.rootObj.s(30)
                            horizontalPadding: browserRoot.rootObj.s(12)
                            buttonText: I18n.t("guide.plugins.remove", "Remove")
                            buttonIcon: "󰆴"
                            iconFontSize: browserRoot.rootObj.s(14)
                            textFontSize: browserRoot.rootObj.s(11)
                            accentColor: ThemeBackend.surface1
                            textColor: ThemeBackend.text
                            cornerRadius: ThemeBackend.borderRadius
                            onClicked: PluginManager.removeRegistry(modelData)
                        }
                    }
                }

                SettingsRow {
                    rootObj: browserRoot.rootObj
                    icon: "󰐕"
                    searchable: false
                    title: I18n.t("guide.plugins.browse.add_title", "Add a registry")
                    description: I18n.t("guide.plugins.browse.add_desc", "A path to a JSON file, or a GitHub repository with a registry.json at its root")

                    Input {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(220)
                        implicitHeight: rootObj.s(32)
                        text: browserRoot.newSource
                        placeholderText: I18n.t("guide.plugins.browse.add_placeholder", "owner/repo")
                        baseColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.text
                        subTextColor: ThemeBackend.subtext0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        onTextEdited: function(newText) { browserRoot.newSource = newText; }
                        onAccepted: function(finalText) {
                            browserRoot.newSource = finalText;
                            browserRoot.addSource();
                        }
                    }

                    ClickButton {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitHeight: rootObj.s(32)
                        horizontalPadding: rootObj.s(14)
                        enabled: browserRoot.newSource.trim() !== ""
                        opacity: enabled ? 1.0 : 0.5
                        buttonText: I18n.t("guide.plugins.browse.add_button", "Add")
                        buttonIcon: "󰐕"
                        iconFontSize: rootObj.s(15)
                        textFontSize: rootObj.s(12)
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        onClicked: browserRoot.addSource()
                    }
                }
            }
        }
    }
}
