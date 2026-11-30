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
    readonly property bool busy: CommunityPresets.installingId !== ""
    readonly property bool installed: CommunityPresets.isInstalled(CommunityPresets.popupId)
    readonly property bool canAct: popup.viewState === "ready" && !popup.busy
    readonly property string errorText: CommunityPresets.errorFor(popup.viewState === "loading" || popup.viewState === "ready" ? CommunityPresets.lastError : popup.viewState)

    property real reveal: 0.0

    function cancel() {
        if (popup.busy) return;
        CommunityPresets.closePopup();
    }

    function applyInstalled() {
        let doc = CommunityPresets.installed.find(p => p.id === CommunityPresets.popupId);
        if (doc) CommunityPresets.apply(doc);
        CommunityPresets.closePopup();
    }

    function installDetail(applyAfter) {
        if (!popup.canAct) return;
        if (popup.installed && applyAfter) {
            popup.applyInstalled();
            return;
        }
        if (popup.fileMode) CommunityPresets.installLocal(applyAfter);
        else CommunityPresets.install(popup.detail, applyAfter);
    }

    onOutsideClicked: popup.cancel()
    onEscapeDismissed: popup.cancel()

    Connections {
        target: CommunityPresets
        function onInstallFinished(id, ok) {
            if (ok && id === CommunityPresets.popupId) CommunityPresets.closePopup();
        }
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
        duration: 280
        easing.type: Easing.OutCubic
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: 0.45 * popup.reveal
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onWheel: (wheel) => wheel.accepted = true
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(popup.s(760), popup.width - popup.s(48))
        height: cardLayout.implicitHeight + popup.s(24) * 2
        color: ThemeBackend.base
        radius: ThemeBackend.clampedBorderRadius
        opacity: popup.reveal
        scale: 0.95 + 0.05 * popup.reveal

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

        ColumnLayout {
            id: cardLayout
            anchors.fill: parent
            anchors.margins: popup.s(24)
            spacing: popup.s(14)

            Text {
                Layout.fillWidth: true
                text: I18n.t("guide.general.presets.community.install.title", "Install this preset?")
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: popup.s(18)
                font.bold: true
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: popup.fileInfo ? Math.round(width * popup.fileInfo.snapshot.height / popup.fileInfo.snapshot.width) : Math.round(width * 10 / 16)
                radius: ThemeBackend.borderRadius
                color: ThemeBackend.mantle
                clip: true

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
                    source: (popup.fileMode && popup.fileInfo && popup.fileInfo.wallpaper !== "") ? ("file://" + popup.fileInfo.dir + "/" + popup.fileInfo.wallpaper) : ""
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
                            source: "file://" + popup.fileInfo.dir + "/" + modelData.file
                            fillMode: Image.Stretch
                            asynchronous: true
                            cache: false
                            smooth: true
                            mipmap: true
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: popup.viewState === "loading"
                    text: I18n.t("guide.general.presets.community.loading", "Loading")
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(12)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: popup.detail !== null
                spacing: popup.s(2)

                Text {
                    Layout.fillWidth: true
                    text: popup.detail ? popup.detail.name : ""
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(16)
                    font.bold: true
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: popup.fileMode ? I18n.t("guide.general.presets.community.from_file", "From a file") : (popup.detail ? (I18n.t("guide.general.presets.community.by", { author: popup.detail.author ? popup.detail.author.login : "" }) + "  ·  " + I18n.t("guide.general.presets.community.downloads", { count: popup.detail.downloads || 0 })) : "")
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(12)
                    elide: Text.ElideRight
                }
            }

            Text {
                Layout.fillWidth: true
                text: I18n.t("guide.general.presets.community.install.note", "Only appearance settings are applied: bar, dock, notifications, theme, launcher, widgets and wallpaper. Your other settings stay as they are")
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: popup.s(12)
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.fillWidth: true
                visible: popup.errorText !== ""
                text: popup.errorText
                color: ThemeBackend.red
                font.family: ThemeBackend.fontFamily
                font.pixelSize: popup.s(12)
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: popup.s(8)

                Text {
                    Layout.fillWidth: true
                    text: popup.busy ? I18n.t("guide.general.presets.community.installing", "Installing") : ""
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(12)
                    elide: Text.ElideRight
                }

                ClickButton {
                    implicitHeight: popup.s(34)
                    enabled: !popup.busy
                    opacity: enabled ? 1.0 : 0.5
                    buttonText: I18n.t("guide.general.presets.confirm.cancel", "Cancel")
                    accentColor: ThemeBackend.surface0
                    textColor: ThemeBackend.text
                    cornerRadius: ThemeBackend.borderRadius
                    horizontalPadding: popup.s(14)
                    textFontSize: popup.s(12)
                    onTriggered: popup.cancel()
                }

                ClickButton {
                    visible: !popup.installed
                    implicitHeight: popup.s(34)
                    enabled: popup.canAct
                    opacity: enabled ? 1.0 : 0.5
                    buttonText: I18n.t("guide.general.presets.community.install.button", "Install")
                    buttonIcon: "󰇚"
                    accentColor: ThemeBackend.surface1
                    textColor: ThemeBackend.text
                    cornerRadius: ThemeBackend.borderRadius
                    horizontalPadding: popup.s(14)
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
                    cornerRadius: ThemeBackend.borderRadius
                    horizontalPadding: popup.s(14)
                    iconFontSize: popup.s(15)
                    textFontSize: popup.s(12)
                    onTriggered: popup.installDetail(true)
                }
            }
        }
    }
}
