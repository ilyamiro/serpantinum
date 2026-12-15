import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

GuideTab {
    id: aboutTabRoot

    readonly property bool showUpdatePanel: Updater.state === "available"
        || Updater.state === "downloading"
        || Updater.state === "ready"
        || Updater.state === "needs_system"
        || Updater.state === "error"
        || (Updater.state === "external" && Updater.updateAvailable)

    property real updateTransitionProgress: showUpdatePanel ? 1.0 : 0.0
    Behavior on updateTransitionProgress {
        NumberAnimation {
            duration: 400
            easing.type: Easing.OutQuint
        }
    }

    function activateTab() {
        if (typeof SystemInfo !== "undefined") {
            SystemInfo.fetch();
        }
    }

    onVisibleChanged: {
        if (visible) activateTab();
    }

    Component.onCompleted: {
        if (visible) activateTab();
    }

    GuideScrollView {
        rootObj: aboutTabRoot.rootObj
        edgeMargin: 0
        bottomEdgeMargin: 0
        leftPadding: rootObj.s(24)
        rightPadding: rootObj.s(24)
        topPadding: rootObj.s(16)
        bottomPadding: rootObj.s(32)
        spacing: rootObj.s(24)

            Item {
                id: headerArea
                Layout.fillWidth: true
                Layout.topMargin: rootObj.s(12)
                Layout.bottomMargin: rootObj.s(8)
                implicitHeight: Math.max(brandingContainer.implicitHeight, updatePanelLoader.item ? updatePanelLoader.item.implicitHeight : 0)

                readonly property real brandingW: rootObj.s(220)
                readonly property real panelW: rootObj.s(275)
                readonly property real gapW: rootObj.s(28)

                readonly property real collapsedX: (width - brandingW) / 2
                readonly property real expandedX: (width - (brandingW + gapW + panelW)) / 2

                Item {
                    id: brandingContainer
                    width: headerArea.brandingW
                    implicitHeight: brandingCol.implicitHeight
                    anchors.verticalCenter: parent.verticalCenter
                    x: headerArea.collapsedX + (headerArea.expandedX - headerArea.collapsedX) * aboutTabRoot.updateTransitionProgress

                    ColumnLayout {
                        id: brandingCol
                        anchors.centerIn: parent
                        spacing: rootObj.s(10)

                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            width: rootObj.s(160)
                            height: width

                            Image {
                                id: aboutLogo
                                anchors.fill: parent
                                source: "file://" + (typeof Caching !== "undefined" && Caching.serpantinumDir ? Caching.serpantinumDir : (rootObj && rootObj.appPaths ? rootObj.appPaths.serpantinumDir : "")) + "/assets/logo.svg"
                                sourceSize: Qt.size(Math.ceil(rootObj.s(160) * Screen.devicePixelRatio), Math.ceil(rootObj.s(160) * Screen.devicePixelRatio))
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                antialiasing: true
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: parent
                                source: aboutLogo
                                brightness: 1.0
                                colorization: 1.0
                                colorizationColor: ThemeBackend.mauve
                                autoPaddingEnabled: false
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: rootObj.s(4)

                            Text {
                                text: I18n.t("guide.about.title")
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Bold
                                font.pixelSize: rootObj.s(22)
                                color: ThemeBackend.text
                                Layout.alignment: Qt.AlignHCenter
                            }

                            Text {
                                text: I18n.t("guide.about.version_by", {
                                    version: (Updater.localVersion !== "..." ? Updater.localVersion : (rootObj.dotsVersion !== "Loading..." && rootObj.dotsVersion !== I18n.t("guide.about.loading") ? rootObj.dotsVersion : "2.0.0")),
                                    author: "@ilyamiro"
                                })
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: rootObj.s(13)
                                color: ThemeBackend.subtext0
                                Layout.alignment: Qt.AlignHCenter
                            }
                        }
                    }
                }

                Loader {
                    id: updatePanelLoader
                    active: aboutTabRoot.showUpdatePanel || aboutTabRoot.updateTransitionProgress > 0.001
                    visible: active
                    width: headerArea.panelW
                    anchors.verticalCenter: parent.verticalCenter
                    x: brandingContainer.x + brandingContainer.width + headerArea.gapW
                    sourceComponent: Item {
                        id: updatePanel
                        width: headerArea.panelW
                        implicitHeight: updateCol.implicitHeight
                        visible: opacity > 0.001
                        opacity: aboutTabRoot.updateTransitionProgress
                        transform: Translate { x: rootObj.s(16) * (1.0 - aboutTabRoot.updateTransitionProgress) }

                        ColumnLayout {
                            id: updateCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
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

                            ClickButton {
                                visible: Updater.remoteVersion !== "" && Updater.state !== "error"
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
            }

            Loader {
                active: Updater.state === "rolled_back"
                visible: active
                Layout.fillWidth: true
                Layout.bottomMargin: active ? -rootObj.s(14) : 0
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

            RowLayout {
                Layout.fillWidth: true
                spacing: rootObj.s(16)

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: rootObj.s(6)

                    Repeater {
                        id: hwRepeater
                        model: 5

                        Rectangle {
                            required property int index

                            Layout.fillWidth: true
                            implicitHeight: rowHwLayout.implicitHeight + rootObj.s(20)
                            radius: ThemeBackend.borderRadius
                            color: gf1.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

                            GlassFill {
                                id: gf1
                                anchors.fill: parent
                                radius: parent.radius
                                tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
                                tintAmount: 0.25
                            }

                            RowLayout {
                                id: rowHwLayout
                                anchors.left: parent.left
                                anchors.leftMargin: rootObj.s(14)
                                anchors.right: parent.right
                                anchors.rightMargin: rootObj.s(14)
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: rootObj.s(12)

                                IconButton {
                                    enabled: false
                                    size: rootObj.s(32)
                                    Layout.preferredWidth: rootObj.s(32)
                                    Layout.preferredHeight: rootObj.s(32)
                                    Layout.alignment: Qt.AlignVCenter
                                    cornerRadius: ThemeBackend.borderRadius
                                    buttonIcon: index === 0 ? "󰌢" : (index === 1 ? "󰻠" : (index === 2 ? "󰢮" : (index === 3 ? "󰍛" : "󰋊")))
                                    iconFontSize: rootObj.s(16)
                                    accentColor: ThemeBackend.surface0
                                    textColor: "#ffffff"
                                }

                                MarqueeText {
                                    text: index === 0 ? I18n.t("guide.about.hardware.device_name")
                                        : (index === 1 ? I18n.t("guide.about.hardware.processor")
                                        : (index === 2 ? I18n.t("guide.about.hardware.graphics")
                                        : (index === 3 ? I18n.t("guide.about.hardware.memory")
                                        : I18n.t("guide.about.hardware.disk_capacity"))))
                                    font.pixelSize: rootObj.s(12)
                                    color: ThemeBackend.text
                                    Layout.preferredWidth: rootObj.s(105)
                                    Layout.maximumWidth: rootObj.s(105)
                                    horizontalAlignment: Text.AlignLeft
                                    active: aboutTabRoot.visible && (!rootObj || rootObj.visible)
                                    marqueeSpacing: rootObj.s(30)
                                }

                                MarqueeText {
                                    text: {
                                        if (typeof SystemInfo === "undefined") return I18n.t("guide.about.unknown");
                                        if (index === 0) return SystemInfo.hostname !== "" ? SystemInfo.hostname : I18n.t("guide.about.unknown");
                                        if (index === 1) return SystemInfo.cpuModel !== "" ? SystemInfo.cpuModel + (SystemInfo.cpuCores > 0 ? " (" + SystemInfo.cpuCores + ")" : "") : I18n.t("guide.about.unknown");
                                        if (index === 2) return SystemInfo.gpuModel !== "" ? SystemInfo.gpuModel : I18n.t("guide.about.unknown");
                                        if (index === 3) return SystemInfo.totalRamGb > 0 ? SystemInfo.totalRamGb + " GB" : I18n.t("guide.about.unknown");
                                        if (SystemInfo.diskTotalGb >= 1024) return SysData.formatGb(SystemInfo.diskUsedGb) + "B / " + SysData.formatGb(SystemInfo.diskTotalGb) + "B";
                                        return SystemInfo.diskTotalGb > 0 ? SystemInfo.diskUsedGb + " / " + SystemInfo.diskTotalGb + " GB" : I18n.t("guide.about.unknown");
                                    }
                                    font.pixelSize: rootObj.s(12)
                                    color: ThemeBackend.subtext0
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignRight
                                    active: aboutTabRoot.visible && (!rootObj || rootObj.visible)
                                    marqueeSpacing: rootObj.s(30)
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: rootObj.s(6)

                    Repeater {
                        id: sysRepeater
                        model: 5

                        Rectangle {
                            required property int index

                            Layout.fillWidth: true
                            implicitHeight: rowSysLayout.implicitHeight + rootObj.s(20)
                            radius: ThemeBackend.borderRadius
                            color: gf2.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

                            GlassFill {
                                id: gf2
                                anchors.fill: parent
                                radius: parent.radius
                                tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
                                tintAmount: 0.25
                            }

                            RowLayout {
                                id: rowSysLayout
                                anchors.left: parent.left
                                anchors.leftMargin: rootObj.s(14)
                                anchors.right: parent.right
                                anchors.rightMargin: rootObj.s(14)
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: rootObj.s(12)

                                IconButton {
                                    enabled: false
                                    size: rootObj.s(32)
                                    Layout.preferredWidth: rootObj.s(32)
                                    Layout.preferredHeight: rootObj.s(32)
                                    Layout.alignment: Qt.AlignVCenter
                                    cornerRadius: ThemeBackend.borderRadius
                                    buttonIcon: index === 0 ? "⛁" : (index === 1 ? "󰌽" : (index === 2 ? "󰧨" : (index === 3 ? "󰆍" : "󰔛")))
                                    iconFontSize: rootObj.s(16)
                                    accentColor: ThemeBackend.surface0
                                    textColor: "#ffffff"
                                }

                                MarqueeText {
                                    text: index === 0 ? I18n.t("guide.about.system.os_name")
                                        : (index === 1 ? I18n.t("guide.about.system.kernel_version")
                                        : (index === 2 ? I18n.t("guide.about.system.desktop")
                                        : (index === 3 ? I18n.t("guide.about.system.shell")
                                        : I18n.t("guide.about.system.uptime"))))
                                    font.pixelSize: rootObj.s(12)
                                    color: ThemeBackend.text
                                    Layout.preferredWidth: rootObj.s(105)
                                    Layout.maximumWidth: rootObj.s(105)
                                    horizontalAlignment: Text.AlignLeft
                                    active: aboutTabRoot.visible && (!rootObj || rootObj.visible)
                                    marqueeSpacing: rootObj.s(30)
                                }

                                MarqueeText {
                                    text: {
                                        if (typeof SystemInfo === "undefined") return index === 0 ? I18n.t("guide.about.system.default_os") : I18n.t("guide.about.unknown");
                                        if (index === 0) return SystemInfo.osName !== "" ? SystemInfo.osName : I18n.t("guide.about.system.default_os");
                                        if (index === 1) return SystemInfo.kernelVersion !== "" ? SystemInfo.kernelVersion : I18n.t("guide.about.unknown");
                                        if (index === 2) return SystemInfo.desktopEnv !== "" ? SystemInfo.desktopEnv : I18n.t("guide.about.unknown");
                                        if (index === 3) return SystemInfo.shell !== "" ? SystemInfo.shell : I18n.t("guide.about.unknown");
                                        return SystemInfo.uptime !== "" ? SystemInfo.uptime : I18n.t("guide.about.unknown");
                                    }
                                    font.pixelSize: rootObj.s(12)
                                    color: ThemeBackend.subtext0
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignRight
                                    active: aboutTabRoot.visible && (!rootObj || rootObj.visible)
                                    marqueeSpacing: rootObj.s(30)
                                }
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: rootObj.s(12)

                ClickButton {
                    Layout.preferredWidth: rootObj.s(260)
                    Layout.preferredHeight: rootObj.s(42)
                    horizontalPadding: rootObj.s(14)
                    cornerRadius: ThemeBackend.borderRadius
                    buttonText: I18n.t("guide.about.github_repo")
                    textFontSize: rootObj.s(13)
                    buttonIcon: "󰊤"
                    iconFontSize: rootObj.s(16)
                    accentColor: ThemeBackend.surface0
                    textColor: ThemeBackend.text

                    onTriggered: AppMatcher.execDetached(["xdg-open", "https://github.com/ilyamiro/serpantinum"])
                }
            }
        }
    }
