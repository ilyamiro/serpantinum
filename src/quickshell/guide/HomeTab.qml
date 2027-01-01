import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import "../"
import "../reusables"
import "plugins"

GuideTab {
    id: homeTab

    readonly property string version: Updater.localVersion !== "..." ? Updater.localVersion : rootObj.dotsVersion
    readonly property bool showUpdate: ["available", "downloading", "ready", "needs_system", "error"].includes(Updater.state)
        || (Updater.state === "external" && Updater.updateAvailable)
    readonly property var shortcuts: ["bar", "display_widgets", "theme:theme_apps", "notifications", "lock_idle", "general_weather", "launcher", "dock"]

    property real logoFillLevel: 1.15

    function activateTab() {
        SystemInfo.fetch();
        logoFillAnim.restart();
    }

    onVisibleChanged: {
        if (visible) activateTab();
    }

    Component.onCompleted: {
        if (visible) activateTab();
    }

    NumberAnimation {
        id: logoFillAnim
        target: homeTab
        property: "logoFillLevel"
        from: 0.0
        to: 1.15
        duration: 6500
        easing.type: Easing.OutCubic
    }

    component Card: Rectangle {
        default property alias content: cardBody.data
        property real padding: homeTab.rootObj.s(16)

        Layout.fillWidth: true
        implicitHeight: cardBody.implicitHeight + padding * 2
        radius: ThemeBackend.borderRadius
        color: cardGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

        GlassFill {
            id: cardGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.surface0
            tintAmount: 0.26
        }

        ColumnLayout {
            id: cardBody
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: parent.padding
            spacing: 0
        }
    }

    GuideScrollView {
        rootObj: homeTab.rootObj

        Card {
            RowLayout {
                Layout.fillWidth: true
                layoutDirection: I18n.layoutDirection
                spacing: rootObj.s(18)

                Item {
                    id: logoContainer
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: rootObj.s(104)
                    Layout.preferredHeight: rootObj.s(104)

                    Item {
                        id: paddedMaskSource
                        anchors.fill: parent
                        visible: false
                        layer.enabled: true
                        layer.smooth: true

                        Image {
                            anchors.centerIn: parent
                            width: rootObj.s(92)
                            height: rootObj.s(92)
                            source: "file://" + Caching.serpantinumDir + "/assets/logo.svg"
                            sourceSize: Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio))
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            antialiasing: true
                        }
                    }

                    Item {
                        id: logoColorBlock
                        anchors.fill: parent
                        visible: false
                        layer.enabled: true
                        layer.smooth: true

                        Rectangle { anchors.fill: parent; color: ThemeBackend.text }

                        ShaderEffect {
                            id: logoWaveCanvas
                            anchors.fill: parent

                            property real wavePhase: 0.0
                            NumberAnimation on wavePhase {
                                running: homeTab.visible && homeTab.logoFillLevel < 1.14
                                loops: Animation.Infinite
                                from: 0; to: Math.PI * 2; duration: 4500
                            }

                            property vector2d itemSize: Qt.vector2d(width, height)
                            property real fillLevel: homeTab.logoFillLevel
                            property color baseColor: ThemeBackend.mauve
                            property vector4d params: Qt.vector4d(rootObj.s(6), 0.0, 0.0, 0.0)

                            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/fluid/logo_water_wave.frag.qsb"
                        }
                    }

                    MultiEffect {
                        source: logoColorBlock
                        anchors.fill: parent
                        maskEnabled: true
                        maskSource: paddedMaskSource
                        autoPaddingEnabled: false
                        shadowEnabled: true
                        shadowColor: ThemeBackend.mauve
                        shadowBlur: 1.0
                        shadowOpacity: 0.45
                        shadowVerticalOffset: 0
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: rootObj.s(4)

                    Text {
                        Layout.fillWidth: true
                        text: I18n.t("guide.about.title")
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Black
                        font.pixelSize: rootObj.s(28)
                        color: ThemeBackend.text
                        horizontalAlignment: I18n.textAlignment
                    }

                    Text {
                        Layout.fillWidth: true
                        text: I18n.t("guide.about.version_by", { version: homeTab.version, author: "@ilyamiro" })
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(13)
                        color: ThemeBackend.subtext0
                        horizontalAlignment: I18n.textAlignment
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: Updater.state === "idle" || Updater.state === "checking"
                        Layout.fillWidth: true
                        Layout.topMargin: rootObj.s(4)
                        text: Updater.state === "checking" ? I18n.t("guide.home.checking", "Checking for updates") : I18n.t("guide.home.up_to_date", "No updates waiting")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(12)
                        color: ThemeBackend.green
                        horizontalAlignment: I18n.textAlignment
                        elide: Text.ElideRight
                    }
                }

                ClickButton {
                    Layout.alignment: Qt.AlignVCenter
                    implicitHeight: rootObj.s(34)
                    horizontalPadding: rootObj.s(14)
                    cornerRadius: ThemeBackend.borderRadius
                    buttonText: "GitHub"
                    textFontSize: rootObj.s(12)
                    buttonIcon: "󰊤"
                    iconFontSize: rootObj.s(16)
                    accentColor: ThemeBackend.surface0
                    textColor: ThemeBackend.text
                    onTriggered: AppMatcher.execDetached(["xdg-open", "https://github.com/ilyamiro/serpantinum"])
                }
            }
        }

        Loader {
            active: Updater.state === "rolled_back"
            visible: active
            Layout.fillWidth: true
            sourceComponent: Rectangle {
                implicitHeight: rollbackRow.implicitHeight + rootObj.s(20)
                radius: ThemeBackend.borderRadius
                color: Qt.alpha(ThemeBackend.peach, 0.14)

                RowLayout {
                    id: rollbackRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: rootObj.s(14)
                    anchors.rightMargin: rootObj.s(10)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: rootObj.s(12)

                    Rectangle {
                        Layout.preferredWidth: rootObj.s(32)
                        Layout.preferredHeight: rootObj.s(32)
                        Layout.alignment: Qt.AlignVCenter
                        radius: ThemeBackend.borderRadius
                        color: Qt.alpha(ThemeBackend.peach, 0.2)

                        Text {
                            anchors.centerIn: parent
                            text: "󰀦"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: rootObj.s(16)
                            color: ThemeBackend.peach
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: I18n.t("updater.about.rolled_back", { version: Updater.rolledBackFrom, old: Updater.rolledBackTo }) || ("Version " + Updater.rolledBackFrom + " didn't start, so Serpantinum went back to " + Updater.rolledBackTo + ".")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(12)
                        color: ThemeBackend.text
                    }

                    ClickButton {
                        Layout.preferredHeight: rootObj.s(32)
                        horizontalPadding: rootObj.s(10)
                        cornerRadius: ThemeBackend.borderRadius
                        buttonText: I18n.t("updater.about.show_log") || "Show log"
                        textFontSize: rootObj.s(12)
                        accentColor: ThemeBackend.surface0
                        textColor: ThemeBackend.text
                        onTriggered: Updater.openLog()
                    }

                    ClickButton {
                        Layout.preferredHeight: rootObj.s(32)
                        horizontalPadding: rootObj.s(10)
                        cornerRadius: ThemeBackend.borderRadius
                        buttonText: I18n.t("updater.about.dismiss") || "Dismiss"
                        textFontSize: rootObj.s(12)
                        accentColor: ThemeBackend.surface0
                        textColor: ThemeBackend.subtext0
                        onTriggered: Updater.dismissRollback()
                    }
                }
            }
        }

        Loader {
            active: homeTab.showUpdate
            visible: active
            Layout.fillWidth: true
            sourceComponent: Card {
                ColumnLayout {
                    spacing: rootObj.s(10)

                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: {
                            if (Updater.state === "downloading") return I18n.t("updater.about.downloading") || "Downloading update…";
                            if (Updater.state === "ready") return I18n.t("updater.about.ready", { version: Updater.remoteVersion }) || ("Version " + Updater.remoteVersion + " is ready");
                            if (Updater.state === "needs_system") return I18n.t("updater.about.needs_system_title") || "Update needs your password";
                            if (Updater.state === "error") return I18n.t("updater.about.failed_title") || "Update failed";
                            return I18n.t("updater.about.available", { version: Updater.remoteVersion }) || ("Version " + Updater.remoteVersion + " is available");
                        }
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        font.pixelSize: rootObj.s(16)
                        color: Updater.state === "error" ? ThemeBackend.red : (Updater.state === "needs_system" ? ThemeBackend.peach : ThemeBackend.mauve)
                    }

                    Text {
                        visible: Updater.state === "available"
                            || Updater.state === "needs_system"
                            || Updater.state === "error"
                            || Updater.state === "external"
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: {
                            if (Updater.state === "available") {
                                return I18n.t("updater.about.available_cli") || "Run serpantinum update in a terminal to install it.";
                            }
                            if (Updater.state === "needs_system") {
                                let reasonText = Updater.reasons.map(Updater.formatReason).join(", ");
                                let base = I18n.t("updater.about.needs_system_desc", { version: Updater.remoteVersion }) || ("Version " + Updater.remoteVersion + " needs administrator permission to finish installing.");
                                return reasonText ? (base + " (" + reasonText + ")") : base;
                            }
                            if (Updater.state === "error") {
                                return Updater.errorMessage || Updater.errorCode || I18n.t("updater.about.failed_generic") || "Could not complete the update.";
                            }
                            if (Updater.kind === "nix") {
                                return I18n.t("updater.about.external_nix", { version: Updater.remoteVersion }) || ("Version " + Updater.remoteVersion + " is available. Update your flake input to install it.");
                            }
                            return I18n.t("updater.about.external_package", { version: Updater.remoteVersion }) || ("Version " + Updater.remoteVersion + " is available. Update it through your package manager.");
                        }
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(12)
                        color: ThemeBackend.subtext0
                    }

                    ColumnLayout {
                        visible: Updater.state === "downloading"
                        Layout.fillWidth: true
                        spacing: rootObj.s(6)

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: rootObj.s(8)
                            radius: rootObj.s(4)
                            color: ThemeBackend.surface0

                            Rectangle {
                                height: parent.height
                                width: Math.max(radius * 2, parent.width * Math.max(0.0, Math.min(1.0, Updater.progress)))
                                radius: parent.radius
                                color: ThemeBackend.mauve

                                Behavior on width {
                                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                                }
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignRight
                            text: Math.round(Updater.progress * 100) + "%"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(12)
                            color: ThemeBackend.subtext0
                        }
                    }

                    RowLayout {
                        visible: Updater.state !== "error"
                        Layout.fillWidth: true
                        layoutDirection: I18n.layoutDirection
                        spacing: rootObj.s(8)

                        ClickButton {
                            visible: Updater.remoteVersion !== ""
                            Layout.fillWidth: true
                            Layout.preferredHeight: rootObj.s(36)
                            horizontalPadding: rootObj.s(14)
                            cornerRadius: ThemeBackend.borderRadius
                            buttonText: I18n.t("updater.about.changelog") || "Changelog"
                            textFontSize: rootObj.s(12)
                            buttonIcon: "󰈙"
                            iconFontSize: rootObj.s(16)
                            accentColor: ThemeBackend.surface0
                            textColor: ThemeBackend.text

                            onTriggered: {
                                let url = Updater.remoteVersion
                                    ? ("https://github.com/ilyamiro/serpantinum/releases/tag/v" + Updater.remoteVersion)
                                    : "https://github.com/ilyamiro/serpantinum/blob/master/CHANGELOG.md";
                                AppMatcher.execDetached(["xdg-open", url]);
                            }
                        }

                        FillButton {
                            visible: Updater.state === "ready"
                            Layout.fillWidth: true
                            Layout.preferredHeight: rootObj.s(38)
                            buttonText: I18n.t("updater.about.restart_now") || "Restart now"
                            buttonIcon: "󰜉"
                            accentColor: ThemeBackend.green
                            baseColor: ThemeBackend.surface0
                            hoverColor: Qt.alpha(ThemeBackend.green, 0.15)
                            textColor: ThemeBackend.green
                            filledTextColor: ThemeBackend.crust
                            cornerRadius: ThemeBackend.borderRadius
                            textFontSize: rootObj.s(12)
                            iconFontSize: rootObj.s(16)
                            fillDuration: 900

                            onTriggered: {
                                Updater.restartToUpdate();
                                rootObj.dismissHost();
                            }
                        }

                        FillButton {
                            visible: Updater.state === "needs_system"
                            Layout.fillWidth: true
                            Layout.preferredHeight: rootObj.s(38)
                            buttonText: I18n.t("updater.about.update") || "Update"
                            buttonIcon: "󰚰"
                            accentColor: ThemeBackend.peach
                            baseColor: ThemeBackend.surface0
                            hoverColor: Qt.alpha(ThemeBackend.peach, 0.15)
                            textColor: ThemeBackend.peach
                            filledTextColor: ThemeBackend.crust
                            cornerRadius: ThemeBackend.borderRadius
                            textFontSize: rootObj.s(12)
                            iconFontSize: rootObj.s(16)
                            fillDuration: 900

                            onTriggered: {
                                Updater.openTerminalUpdate();
                                rootObj.dismissHost();
                            }
                        }
                    }

                    Text {
                        visible: Updater.terminalMissing && (Updater.state === "needs_system" || Updater.state === "error")
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: I18n.t("updater.terminal.not_found") || "No terminal app was found. Open a terminal and run serpantinum update."
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(12)
                        color: ThemeBackend.red
                    }

                    RowLayout {
                        visible: Updater.state === "error"
                        Layout.fillWidth: true
                        spacing: rootObj.s(8)

                        ClickButton {
                            visible: Updater.errorCode === "broken_links"
                            Layout.fillWidth: true
                            Layout.preferredHeight: rootObj.s(36)
                            horizontalPadding: rootObj.s(12)
                            cornerRadius: ThemeBackend.borderRadius
                            buttonText: I18n.t("updater.about.repair") || "Repair"
                            textFontSize: rootObj.s(12)
                            buttonIcon: "󰖷"
                            iconFontSize: rootObj.s(16)
                            accentColor: ThemeBackend.peach
                            textColor: ThemeBackend.crust
                            onTriggered: {
                                Updater.openTerminalUpdate();
                                rootObj.dismissHost();
                            }
                        }

                        ClickButton {
                            visible: Updater.errorCode !== "needs_installer" && Updater.errorCode !== "broken_links"
                            Layout.fillWidth: true
                            Layout.preferredHeight: rootObj.s(36)
                            horizontalPadding: rootObj.s(12)
                            cornerRadius: ThemeBackend.borderRadius
                            buttonText: I18n.t("updater.about.retry") || "Retry"
                            textFontSize: rootObj.s(12)
                            buttonIcon: "󰑓"
                            iconFontSize: rootObj.s(16)
                            accentColor: ThemeBackend.mauve
                            textColor: ThemeBackend.crust
                            onTriggered: Updater.retry()
                        }

                        ClickButton {
                            Layout.fillWidth: true
                            Layout.preferredHeight: rootObj.s(36)
                            horizontalPadding: rootObj.s(12)
                            cornerRadius: ThemeBackend.borderRadius
                            buttonText: I18n.t("updater.about.show_log") || "Show log"
                            textFontSize: rootObj.s(12)
                            buttonIcon: "󰌱"
                            iconFontSize: rootObj.s(16)
                            accentColor: ThemeBackend.surface0
                            textColor: ThemeBackend.text
                            onTriggered: Updater.openLog()
                        }
                    }
                }
            }
        }

        SettingsHeading { text: I18n.t("guide.home.look", "Your desktop") }

        Card {
            padding: rootObj.s(4)

            RowLayout {
                Layout.fillWidth: true
                Layout.rightMargin: I18n.rtl ? 0 : rootObj.s(14)
                Layout.leftMargin: I18n.rtl ? rootObj.s(14) : 0
                layoutDirection: I18n.layoutDirection
                spacing: rootObj.s(12)

                DesktopPreview {
                    Layout.preferredWidth: (height - Scaler.s(24)) * screenWidth / screenHeight + Scaler.s(24)
                    Layout.preferredHeight: rootObj.s(188)
                    plain: true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: rootObj.s(8)

                    Flow {
                        Layout.fillWidth: true
                        Layout.bottomMargin: rootObj.s(6)
                        layoutDirection: I18n.layoutDirection
                        spacing: rootObj.s(6)

                        Repeater {
                            model: ThemeBackend.accentNames

                            Rectangle {
                                required property var modelData
                                width: rootObj.s(22)
                                height: width
                                radius: Math.min(ThemeBackend.borderRadius, width / 2)
                                color: ThemeBackend.accentColor(modelData)
                            }
                        }
                    }

                    Repeater {
                        model: ["theme", "theme_wallpapers", "general_presets"]

                        ClickButton {
                            required property var modelData
                            readonly property var tab: rootObj.tabsModel.find(t => t.key === modelData)
                            Layout.fillWidth: true
                            implicitHeight: rootObj.s(34)
                            horizontalPadding: rootObj.s(14)
                            cornerRadius: ThemeBackend.borderRadius
                            buttonText: rootObj.tabTitle(tab)
                            buttonIcon: tab.icon
                            textFontSize: rootObj.s(12)
                            iconFontSize: rootObj.s(16)
                            accentColor: ThemeBackend.surface0
                            textColor: ThemeBackend.text
                            onTriggered: rootObj.gotoTab(modelData)
                        }
                    }
                }
            }
        }

        SettingsHeading { text: I18n.t("guide.home.shortcuts", "Common settings") }

        GridLayout {
            Layout.fillWidth: true
            layoutDirection: I18n.layoutDirection
            columns: homeTab.rootObj.compact ? 2 : 4
            columnSpacing: rootObj.s(6)
            rowSpacing: rootObj.s(6)
            uniformCellWidths: true

            Repeater {
                model: homeTab.shortcuts

                Rectangle {
                    id: tile
                    required property var modelData
                    readonly property var keys: modelData.split(":")
                    readonly property var tab: {
                        let owner = rootObj.tabsModel.find(t => t.key === keys[0]);
                        return keys[1] ? owner.subtabs.find(s => s.key === keys[1]) : owner;
                    }
                    readonly property string icon: tab.icon || rootObj.tabsModel.find(t => t.key === keys[0]).icon

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: rootObj.s(74)
                    radius: tileMouse.containsMouse ? Math.min(height / 2, ThemeBackend.borderRadius + 0.8 * Math.min(8, ThemeBackend.borderRadius)) : ThemeBackend.borderRadius
                    color: tileGlass.active ? "transparent" : (tileMouse.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.6) : Qt.alpha(ThemeBackend.surface0, 0.4))
                    Behavior on radius { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.42, 1.67, 0.21, 0.9, 1, 1] } }
                    Behavior on color { ColorAnimation { duration: 150 } }

                    GlassFill {
                        id: tileGlass
                        anchors.fill: parent
                        radius: parent.radius
                        tintColor: ThemeBackend.surface0
                        tintAmount: tileMouse.containsMouse ? 0.34 : 0.26
                        press: tileMouse.pressed ? 0.8 : (tileMouse.containsMouse ? 0.2 : 0)
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - rootObj.s(16)
                        spacing: rootObj.s(6)

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: tile.icon
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: rootObj.s(20)
                            color: ThemeBackend.mauve
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: rootObj.tabTitle(tile.tab)
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(12)
                            color: ThemeBackend.text
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: rootObj.gotoTab(tile.keys[0], tile.keys[1] || "")
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: rootObj.s(10)
            implicitHeight: pluginsRow.implicitHeight + rootObj.s(24)
            radius: ThemeBackend.borderRadius
            color: Qt.alpha(ThemeBackend.mauve, 0.08)

            RowLayout {
                id: pluginsRow
                anchors.fill: parent
                anchors.leftMargin: rootObj.s(16)
                anchors.rightMargin: rootObj.s(16)
                spacing: rootObj.s(12)
                layoutDirection: I18n.layoutDirection

                Item {
                    Layout.preferredWidth: rootObj.s(40)
                    Layout.preferredHeight: rootObj.s(40)

                    LoaderIcon {
                        anchors.centerIn: parent
                        width: parent.width / 0.72
                        height: width
                        accentColor: ThemeBackend.mauve
                        running: homeTab.visible
                        morphSpeed: 0.3
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "󰏗"
                        color: ThemeBackend.crust
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: rootObj.s(18)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: rootObj.s(2)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: rootObj.s(8)
                        layoutDirection: I18n.layoutDirection

                        Rectangle {
                            implicitWidth: pluginsNewLabel.implicitWidth + rootObj.s(14)
                            implicitHeight: pluginsNewLabel.implicitHeight + rootObj.s(4)
                            radius: height / 2
                            color: Qt.alpha(ThemeBackend.mauve, 0.22)

                            Text {
                                id: pluginsNewLabel
                                anchors.centerIn: parent
                                text: I18n.t("guide.theme.community_banner.new", "New")
                                color: ThemeBackend.mauve
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: rootObj.s(10)
                                font.weight: Font.DemiBold
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: I18n.t("guide.welcome.plugins.title", "Try community plugins")
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(15)
                            font.bold: true
                            horizontalAlignment: I18n.textAlignment
                            elide: Text.ElideRight
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: I18n.t("guide.welcome.plugins.desc", "Add bar modules, widgets and more made by other people")
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(12)
                        horizontalAlignment: I18n.textAlignment
                        elide: Text.ElideRight
                    }
                }

                ClickButton {
                    implicitHeight: rootObj.s(32)
                    buttonText: I18n.t("guide.theme.community_banner.website", "Visit website")
                    buttonIcon: "󰏌"
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.crust
                    cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                    horizontalPadding: rootObj.s(14)
                    iconFontSize: rootObj.s(13)
                    textFontSize: rootObj.s(12)
                    onTriggered: Qt.openUrlExternally(CommunityPresets.siteBase + "/marketplace")
                }
            }
        }

        SettingsHeading { text: I18n.t("guide.home.system", "This computer") }

        Card {
            GridLayout {
                Layout.fillWidth: true
                layoutDirection: I18n.layoutDirection
                columns: homeTab.rootObj.compact ? 1 : 2
                columnSpacing: rootObj.s(32)
                rowSpacing: rootObj.s(12)
                uniformCellWidths: true

                Repeater {
                    model: {
                        let unknown = I18n.t("guide.about.unknown");
                        let disk = unknown;
                        if (SystemInfo.diskTotalGb >= 1024) disk = SysData.formatGb(SystemInfo.diskUsedGb) + "B / " + SysData.formatGb(SystemInfo.diskTotalGb) + "B";
                        else if (SystemInfo.diskTotalGb > 0) disk = SystemInfo.diskUsedGb + " / " + SystemInfo.diskTotalGb + " GB";
                        return [
                            { icon: "󰌢", label: I18n.t("guide.about.hardware.device_name"), value: SystemInfo.hostname || unknown },
                            { icon: "󰌽", label: I18n.t("guide.about.system.os_name"), value: SystemInfo.osName || I18n.t("guide.about.system.default_os") },
                            { icon: "󰻠", label: I18n.t("guide.about.hardware.processor"), value: SystemInfo.cpuModel ? SystemInfo.cpuModel + (SystemInfo.cpuCores > 0 ? " (" + SystemInfo.cpuCores + ")" : "") : unknown },
                            { icon: "󰒓", label: I18n.t("guide.about.system.kernel_version"), value: SystemInfo.kernelVersion || unknown },
                            { icon: "󰢮", label: I18n.t("guide.about.hardware.graphics"), value: SystemInfo.gpuModel || unknown },
                            { icon: "󰧨", label: I18n.t("guide.about.system.desktop"), value: SystemInfo.desktopEnv || unknown },
                            { icon: "󰍛", label: I18n.t("guide.about.hardware.memory"), value: SystemInfo.totalRamGb > 0 ? SystemInfo.totalRamGb + " GB" : unknown },
                            { icon: "󰆍", label: I18n.t("guide.about.system.shell"), value: SystemInfo.shell || unknown },
                            { icon: "󰋊", label: I18n.t("guide.about.hardware.disk_capacity"), value: disk },
                            { icon: "󰔛", label: I18n.t("guide.about.system.uptime"), value: SystemInfo.uptime || unknown }
                        ];
                    }

                    RowLayout {
                        id: fact
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        layoutDirection: I18n.layoutDirection
                        spacing: rootObj.s(10)

                        Text {
                            Layout.preferredWidth: rootObj.s(20)
                            horizontalAlignment: Text.AlignHCenter
                            text: fact.modelData.icon
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: rootObj.s(16)
                            color: ThemeBackend.subtext0
                        }

                        Text {
                            text: fact.modelData.label
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(12)
                            color: ThemeBackend.subtext0
                        }

                        MarqueeText {
                            Layout.fillWidth: true
                            text: fact.modelData.value
                            font.pixelSize: rootObj.s(12)
                            color: ThemeBackend.text
                            horizontalAlignment: I18n.rtl ? Text.AlignLeft : Text.AlignRight
                            active: homeTab.visible
                            marqueeSpacing: rootObj.s(30)
                        }
                    }
                }
            }
        }

        PluginCards { page: "about"; tab: homeTab }
    }
}
