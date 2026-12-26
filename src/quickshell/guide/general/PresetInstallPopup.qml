import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../../"
import "../../reusables"

ShellOverlayWindow {
    id: popup

    WlrLayershell.namespace: "serpantinum-preset-install"
    overlayOpen: true
    dismissOnOutsideClick: true
    focusTarget: card

    readonly property var detail: CommunityPresets.popupDetail
    readonly property string viewState: CommunityPresets.popupState
    readonly property bool fileMode: CommunityPresets.popupMode === "file"
    readonly property var fileInfo: CommunityPresets.popupFile
    readonly property var fileLayers: popup.fileInfo ? popup.fileInfo.snapshot.layers : []
    readonly property var usedPlugins: popup.fileMode ? (popup.fileInfo ? popup.fileInfo.doc.plugins : []) : (popup.detail ? popup.detail.plugins : [])
    readonly property var missing: CommunityPresets.missingPlugins({ plugins: popup.usedPlugins || [] })
    readonly property bool busy: CommunityPresets.installingId !== ""
    readonly property bool installed: CommunityPresets.isInstalled(CommunityPresets.popupId)
    readonly property bool canAct: popup.viewState === "ready" && !popup.busy && !popup.applying
    readonly property string errorText: CommunityPresets.errorFor(popup.viewState === "loading" || popup.viewState === "ready" ? CommunityPresets.lastError : popup.viewState)

    property real reveal: 0.0
    property bool applyAfterInstall: false
    property bool applying: false
    readonly property bool working: popup.busy || popup.applying
    readonly property bool showProgress: CommunityPresets.installProgress >= 0

    function cancel() {
        if (popup.working) return;
        CommunityPresets.closePopup();
    }

    function applyInstalled() {
        popup.applying = true;
        applyTimer.restart();
    }

    function installDetail(applyAfter) {
        if (!popup.canAct) return;
        if (popup.installed && applyAfter) {
            popup.applyInstalled();
            return;
        }
        popup.applyAfterInstall = applyAfter;
        if (popup.fileMode) CommunityPresets.installLocal(applyAfter);
        else CommunityPresets.install(popup.detail, applyAfter);
    }

    onOutsideClicked: popup.cancel()
    onEscapeDismissed: popup.cancel()

    Connections {
        target: CommunityPresets
        function onInstallFinished(id, ok) {
            if (id !== CommunityPresets.popupId) return;
            if (!ok) {
                popup.applyAfterInstall = false;
                return;
            }
            if (!popup.applyAfterInstall) {
                CommunityPresets.closePopup();
                return;
            }
            popup.applying = true;
            if (CommunityPresets.pendingApplyId === "") holdTimer.restart();
        }
        function onPendingApplyIdChanged() {
            if (popup.applying && CommunityPresets.pendingApplyId === "") holdTimer.restart();
        }
    }

    Timer {
        id: applyTimer
        interval: 250
        onTriggered: {
            let doc = CommunityPresets.installed.find(p => p.id === CommunityPresets.popupId);
            if (doc) CommunityPresets.apply(doc);
            holdTimer.restart();
        }
    }

    Timer {
        id: holdTimer
        interval: 1200
        onTriggered: CommunityPresets.closePopup()
    }

    Component.onCompleted: {
        popup.screen = Compositor.focusedScreen();
        revealAnim.start();
    }

    NumberAnimation {
        id: revealAnim
        target: popup
        property: "reveal"
        to: 1.0
        duration: 320
        easing.type: Easing.OutCubic
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: 0.55 * popup.reveal
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onWheel: (wheel) => wheel.accepted = true
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(popup.s(980), popup.width - popup.s(48))
        height: Math.max(heroColumn.implicitHeight + popup.s(24) * 2, cardLayout.implicitHeight + popup.s(20) * 2)
        color: ThemeBackend.base
        radius: ThemeBackend.clampedBorderRadius
        opacity: popup.reveal
        scale: 0.94 + 0.06 * popup.reveal

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.4)
            shadowVerticalOffset: popup.s(4)
            shadowBlur: 0.5
        }

        MouseArea {
            anchors.fill: parent
        }

        Item {
            id: hero
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: I18n.rtl ? undefined : parent.left
            anchors.right: I18n.rtl ? parent.right : undefined
            width: popup.s(234)

            Rectangle {
                id: heroMask
                anchors.fill: parent
                topLeftRadius: I18n.rtl ? 0 : card.radius
                bottomLeftRadius: I18n.rtl ? 0 : card.radius
                topRightRadius: I18n.rtl ? card.radius : 0
                bottomRightRadius: I18n.rtl ? card.radius : 0
                visible: false
                layer.enabled: true
            }

            Item {
                anchors.fill: parent
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: heroMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }

                Rectangle {
                    anchors.fill: parent
                    color: Qt.alpha(ThemeBackend.mauve, 0.16)
                }

                Loader {
                    anchors.fill: parent
                    opacity: popup.reveal
                    Component.onCompleted: setSource(Qt.resolvedUrl("../../notifications/styles/MaterialDecor.qml"), { card: decorCard })
                }
            }

            HoverHandler {
                id: heroHover
            }

            QtObject {
                id: decorCard
                property color accentColor: ThemeBackend.mauve
                property real contentTopPad: 0
                property bool showIcon: false
                property bool decorActive: true
                property bool isHovered: heroHover.hovered
                function s(v) { return popup.s(v * 1.8); }
            }

            ColumnLayout {
                id: heroColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: popup.s(24)
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    layoutDirection: I18n.layoutDirection

                    Item {
                        Layout.preferredWidth: popup.s(46)
                        Layout.preferredHeight: popup.s(46)
                        scale: popup.reveal

                        ShaderEffect {
                            anchors.centerIn: parent
                            width: parent.width / 0.72
                            height: width

                            property vector2d itemSize: Qt.vector2d(width, height)
                            property color accentColor: ThemeBackend.mauve
                            property vector4d cfg1: Qt.vector4d(9, 0.12, 1.0, 1.0)
                            property vector4d cfg2: cfg1
                            property vector4d params: Qt.vector4d(1.0, 0.0, 0.0, 0.0)

                            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/loader_blob.frag.qsb"
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "󰏘"
                            color: ThemeBackend.crust
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: popup.s(20)
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.topMargin: popup.s(22)
                    text: I18n.t("guide.general.presets.community.install.title", "Install this preset?")
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(12)
                    font.weight: Font.Medium
                    horizontalAlignment: I18n.textAlignment
                    wrapMode: Text.WordWrap
                }

                Text {
                    Layout.fillWidth: true
                    Layout.topMargin: popup.s(4)
                    visible: popup.detail !== null
                    text: popup.detail ? popup.detail.name : ""
                    textFormat: Text.PlainText
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(26)
                    font.weight: Font.DemiBold
                    lineHeight: 1.1
                    horizontalAlignment: I18n.textAlignment
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    opacity: popup.reveal
                    transform: Translate {
                        y: popup.s(10) * (1 - popup.reveal)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.topMargin: popup.s(6)
                    visible: popup.fileMode && popup.detail !== null
                    text: I18n.t("guide.general.presets.community.from_file", "From a file")
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(13)
                    horizontalAlignment: I18n.textAlignment
                    wrapMode: Text.WordWrap
                    opacity: popup.reveal
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: popup.s(22)
                    Layout.preferredHeight: 1
                    visible: !popup.fileMode && popup.detail !== null
                    color: Qt.alpha(ThemeBackend.text, 0.1)
                    opacity: popup.reveal
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: popup.s(20)
                    visible: !popup.fileMode && popup.detail !== null
                    layoutDirection: I18n.layoutDirection
                    spacing: popup.s(10)
                    opacity: popup.reveal

                    Item {
                        Layout.preferredWidth: popup.s(32)
                        Layout.preferredHeight: popup.s(32)

                        Rectangle {
                            id: avatarMask
                            anchors.fill: parent
                            radius: width / 2
                            visible: false
                            layer.enabled: true
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: Qt.alpha(ThemeBackend.mauve, 0.25)

                            Text {
                                anchors.centerIn: parent
                                visible: avatarImage.status !== Image.Ready
                                text: "󰀄"
                                color: ThemeBackend.mauve
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: popup.s(16)
                            }
                        }

                        Image {
                            id: avatarImage
                            anchors.fill: parent
                            source: popup.detail && popup.detail.author ? CommunityPresets.safeAvatar(popup.detail.author.avatar) : ""
                            sourceSize.width: 96
                            sourceSize.height: 96
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            visible: false
                        }

                        MultiEffect {
                            anchors.fill: parent
                            source: avatarImage
                            visible: avatarImage.status === Image.Ready
                            maskEnabled: true
                            maskSource: avatarMask
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1.0
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: "transparent"
                            border.width: popup.s(2)
                            border.color: Qt.alpha(ThemeBackend.mauve, 0.6)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: popup.detail && popup.detail.author ? popup.detail.author.login : ""
                        color: ThemeBackend.subtext1
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(14)
                        font.weight: Font.Medium
                        horizontalAlignment: I18n.textAlignment
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    Layout.alignment: I18n.rtl ? Qt.AlignRight : Qt.AlignLeft
                    Layout.topMargin: popup.s(14)
                    visible: !popup.fileMode && popup.detail !== null
                    implicitWidth: downloadsRow.implicitWidth + popup.s(20)
                    implicitHeight: popup.s(26)
                    radius: height / 2
                    color: Qt.alpha(ThemeBackend.mauve, 0.18)
                    opacity: popup.reveal

                    RowLayout {
                        id: downloadsRow
                        anchors.centerIn: parent
                        layoutDirection: I18n.layoutDirection
                        spacing: popup.s(6)

                        Text {
                            text: "󰇚"
                            color: ThemeBackend.mauve
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: popup.s(13)
                        }

                        Text {
                            text: popup.detail ? I18n.t("guide.general.presets.community.downloads", { count: popup.detail.downloads || 0 }) : ""
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: popup.s(12)
                        }
                    }
                }
            }
        }

        ColumnLayout {
            id: cardLayout
            anchors.top: parent.top
            anchors.left: I18n.rtl ? parent.left : hero.right
            anchors.right: I18n.rtl ? hero.left : parent.right
            anchors.margins: popup.s(20)
            spacing: popup.s(20)

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: popup.fileInfo ? Math.round(width * popup.fileInfo.snapshot.height / popup.fileInfo.snapshot.width) : Math.round(width * 10 / 16)
                scale: 0.96 + 0.04 * popup.reveal

                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: Qt.rgba(0, 0, 0, 0.35)
                    shadowVerticalOffset: popup.s(3)
                    shadowBlur: 0.4
                }

                Rectangle {
                    id: previewMask
                    anchors.fill: parent
                    radius: ThemeBackend.borderRadius
                    visible: false
                    layer.enabled: true
                }

                Rectangle {
                    anchors.fill: parent
                    color: ThemeBackend.mantle
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: previewMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                    }

                    Image {
                        anchors.fill: parent
                        visible: !popup.fileMode
                        source: (!popup.fileMode && popup.detail) ? CommunityPresets.safeImage(popup.detail.previewUrl) : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                    }

                    Image {
                        anchors.fill: parent
                        visible: popup.fileMode
                        source: (popup.fileMode && popup.fileInfo && popup.fileInfo.wallpaper !== "") ? Caching.fileUrl(popup.fileInfo.dir + "/" + popup.fileInfo.wallpaper) : ""
                        sourceSize.width: 1200
                        sourceSize.height: 1200
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                    }

                    Item {
                        visible: popup.fileMode && popup.fileInfo !== null
                        width: popup.fileInfo ? popup.fileInfo.snapshot.width : 1
                        height: popup.fileInfo ? popup.fileInfo.snapshot.height : 1
                        transformOrigin: Item.TopLeft
                        scale: parent.width / width

                        Repeater {
                            model: popup.fileLayers
                            delegate: Image {
                                required property var modelData
                                x: modelData.x
                                y: modelData.y
                                width: modelData.w
                                height: modelData.h
                                source: Caching.fileUrl(popup.fileInfo.dir + "/" + modelData.file)
                                fillMode: Image.Stretch
                                asynchronous: true
                                cache: false
                                smooth: true
                                mipmap: true
                            }
                        }
                    }

                    LoaderIcon {
                        anchors.centerIn: parent
                        width: popup.s(40)
                        height: popup.s(40)
                        accentColor: ThemeBackend.mauve
                        running: popup.viewState === "loading"
                        morphSpeed: 1.2
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: bodyColumn.implicitHeight

                ColumnLayout {
                    id: bodyColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: popup.s(16)
                    opacity: popup.working ? 0.0 : 1.0
                    enabled: !popup.working
                    Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                    Text {
                        Layout.fillWidth: true
                        visible: popup.errorText !== ""
                        text: popup.errorText
                        color: ThemeBackend.red
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(12)
                        horizontalAlignment: I18n.textAlignment
                        wrapMode: Text.WordWrap
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: popup.missing.length > 0
                        text: I18n.t("guide.general.presets.missing_plugins.before", { names: popup.missing.map(p => p.name).join(", ") })
                        textFormat: Text.PlainText
                        color: ThemeBackend.peach
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(13)
                        horizontalAlignment: I18n.textAlignment
                        wrapMode: Text.WordWrap
                    }

                    Flow {
                        Layout.fillWidth: true
                        visible: missingButtons.count > 0
                        layoutDirection: I18n.layoutDirection
                        spacing: popup.s(8)

                        Repeater {
                            id: missingButtons
                            model: popup.missing.filter(p => !PluginManager.pluginInfo(p.id))
                            delegate: ClickButton {
                                required property var modelData
                                implicitHeight: popup.s(34)
                                buttonText: modelData.name
                                buttonIcon: "󰇚"
                                accentColor: ThemeBackend.surface1
                                textColor: ThemeBackend.text
                                cornerRadius: ThemeBackend.clampedBorderRadius
                                horizontalPadding: popup.s(16)
                                iconFontSize: popup.s(15)
                                textFontSize: popup.s(12)
                                onTriggered: {
                                    let id = modelData.id;
                                    CommunityPresets.closePopup();
                                    PluginInstaller.open(id);
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        layoutDirection: I18n.rtl ? Qt.RightToLeft : Qt.LeftToRight
                        spacing: popup.s(8)

                        ClickButton {
                            implicitHeight: popup.s(34)
                            buttonText: I18n.t("guide.general.presets.confirm.cancel", "Cancel")
                            accentColor: ThemeBackend.surface0
                            textColor: ThemeBackend.text
                            cornerRadius: ThemeBackend.clampedBorderRadius
                            horizontalPadding: popup.s(16)
                            textFontSize: popup.s(12)
                            onTriggered: popup.cancel()
                        }

                        Item { Layout.fillWidth: true }

                        ClickButton {
                            visible: !popup.installed
                            implicitHeight: popup.s(34)
                            enabled: popup.canAct
                            opacity: enabled ? 1.0 : 0.5
                            buttonText: I18n.t("guide.general.presets.community.install.button", "Install")
                            buttonIcon: "󰇚"
                            accentColor: ThemeBackend.surface1
                            textColor: ThemeBackend.text
                            cornerRadius: ThemeBackend.clampedBorderRadius
                            horizontalPadding: popup.s(16)
                            iconFontSize: popup.s(15)
                            textFontSize: popup.s(12)
                            onTriggered: popup.installDetail(false)
                        }

                        ClickButton {
                            implicitHeight: popup.s(34)
                            enabled: popup.canAct
                            opacity: enabled ? 1.0 : 0.5
                            buttonText: popup.installed ? I18n.t("guide.general.presets.confirm.apply", "Apply") : I18n.t("guide.general.presets.community.install.apply", "Install and apply")
                            buttonIcon: "󰄬"
                            accentColor: ThemeBackend.mauve
                            textColor: ThemeBackend.crust
                            cornerRadius: ThemeBackend.clampedBorderRadius
                            horizontalPadding: popup.s(16)
                            iconFontSize: popup.s(15)
                            textFontSize: popup.s(12)
                            onTriggered: popup.installDetail(true)
                        }
                    }
                }

                RowLayout {
                    anchors.centerIn: parent
                    width: popup.showProgress ? parent.width : implicitWidth
                    layoutDirection: I18n.layoutDirection
                    spacing: popup.s(12)
                    opacity: popup.working ? 1.0 : 0.0
                    visible: opacity > 0.01
                    Behavior on width { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                    LoaderIcon {
                        Layout.preferredWidth: popup.s(36)
                        Layout.preferredHeight: popup.s(36)
                        accentColor: ThemeBackend.mauve
                        running: popup.working
                        morphSpeed: 1.2
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: popup.s(6)

                        RowLayout {
                            Layout.fillWidth: true
                            layoutDirection: I18n.layoutDirection
                            spacing: popup.s(12)

                            Text {
                                Layout.fillWidth: true
                                text: popup.applying ? I18n.t("guide.general.presets.community.install.applying", "Applying preset") : I18n.t("guide.general.presets.community.installing", "Installing")
                                color: ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: popup.s(14)
                                font.bold: true
                                horizontalAlignment: I18n.textAlignment
                            }

                            Text {
                                visible: popup.showProgress
                                text: Math.round(CommunityPresets.installProgress * 100) + "%"
                                color: ThemeBackend.subtext0
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: popup.s(12)
                                font.features: { "tnum": 1 }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: popup.s(8)
                            visible: popup.showProgress
                            radius: height / 2
                            color: ThemeBackend.surface0

                            Rectangle {
                                anchors.left: I18n.rtl ? undefined : parent.left
                                anchors.right: I18n.rtl ? parent.right : undefined
                                height: parent.height
                                width: Math.max(height, parent.width * fraction)
                                radius: parent.radius
                                color: ThemeBackend.mauve

                                property real fraction: Math.max(0, CommunityPresets.installProgress)
                                Behavior on fraction { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }
            }
        }
    }
}
