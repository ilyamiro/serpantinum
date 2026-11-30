import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Controls
import "../../"
import "../../reusables"

GuideModal {
    id: confirmPopup

    preferredWidth: s(560)
    padding: 0
    contentSpacing: 0
    cornerRadius: ThemeBackend.clampedBorderRadius
    closePolicy: applying ? Popup.NoAutoClose : (Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent)

    property var preset: null
    property var tab: null
    property int remaining: 0
    property bool applying: false
    property bool pendingSkip: false
    property real reveal: 0.0

    readonly property string presetName: {
        if (!preset) return "";
        if (preset.isSystem) return I18n.t("guide.general.presets.system." + preset.id, preset.name || preset.id);
        return preset.name || preset.id || "";
    }

    signal confirmed(var preset, bool dontShowAgain)

    function openFor(p) {
        preset = p;
        applying = false;
        dontShowCheck.checked = false;
        remaining = 3;
        countdown.restart();
        open();
    }

    function openApplying(p) {
        preset = p;
        countdown.stop();
        remaining = 0;
        startApply(false);
        open();
    }

    function startApply(skip) {
        pendingSkip = skip;
        applying = true;
        applyTimer.restart();
    }

    Timer {
        id: countdown
        interval: 1000
        repeat: true
        onTriggered: {
            confirmPopup.remaining = Math.max(0, confirmPopup.remaining - 1);
            if (confirmPopup.remaining === 0) stop();
        }
    }

    Timer {
        id: applyTimer
        interval: 250
        onTriggered: {
            confirmPopup.confirmed(confirmPopup.preset, confirmPopup.pendingSkip);
            holdTimer.restart();
        }
    }

    Timer {
        id: holdTimer
        interval: 1200
        onTriggered: confirmPopup.close()
    }

    NumberAnimation {
        id: revealAnim
        target: confirmPopup
        property: "reveal"
        from: 0.0
        to: 1.0
        duration: 420
        easing.type: Easing.OutBack
    }

    onOpened: revealAnim.restart()
    onClosed: {
        countdown.stop();
        holdTimer.stop();
        applying = false;
        reveal = 0.0;
    }

    Item {
        id: hero
        Layout.fillWidth: true
        Layout.preferredHeight: heroColumn.implicitHeight + confirmPopup.s(24) * 2

        Rectangle {
            id: heroMask
            anchors.fill: parent
            topLeftRadius: confirmPopup.cornerRadius
            topRightRadius: confirmPopup.cornerRadius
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

            Snake {
                anchors.fill: parent
                running: confirmPopup.visible
                unit: confirmPopup.s(55) / 100
                speed: confirmPopup.applying ? 0.6 : 0.25
                segments: 24
                color: ThemeBackend.mauve
                opacity: 0.22
            }

            Loader {
                anchors.fill: parent
                active: confirmPopup.visible
                opacity: Math.min(1, confirmPopup.reveal)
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
            function s(v) { return confirmPopup.s(v * 1.6); }
        }

        ColumnLayout {
            id: heroColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: confirmPopup.s(24)
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                layoutDirection: I18n.layoutDirection

                Item {
                    Layout.preferredWidth: confirmPopup.s(46)
                    Layout.preferredHeight: confirmPopup.s(46)
                    scale: confirmPopup.reveal

                    ShaderEffect {
                        anchors.centerIn: parent
                        width: parent.width / 0.72
                        height: width
                        property vector2d itemSize: Qt.vector2d(width, height)
                        property color accentColor: ThemeBackend.mauve
                        property vector4d cfg1: Qt.vector4d(10, 0.055, 1, 1)
                        property vector4d cfg2: Qt.vector4d(10, 0.055, 1, 1)
                        property vector4d params: Qt.vector4d(0, 0, 0, 0)
                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/loader_blob.frag.qsb"
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "󰏘"
                        color: ThemeBackend.crust
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: confirmPopup.s(20)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: confirmPopup.s(6)
                    Layout.rightMargin: confirmPopup.s(6)
                    text: confirmPopup.applying ? I18n.t("guide.general.presets.confirm.applying", "Applying preset") : I18n.t("guide.general.presets.confirm.title", "Apply preset?")
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: confirmPopup.s(22)
                    font.bold: true
                    horizontalAlignment: I18n.textAlignment
                    elide: Text.ElideRight
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.topMargin: confirmPopup.s(16)
                visible: text !== ""
                text: confirmPopup.presetName
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: confirmPopup.s(34)
                font.weight: Font.DemiBold
                horizontalAlignment: I18n.textAlignment
                elide: Text.ElideRight
                opacity: Math.min(1, confirmPopup.reveal)
                transform: Translate {
                    y: confirmPopup.s(10) * (1 - Math.min(1, confirmPopup.reveal))
                }
            }
        }
    }

    Item {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: confirmPopup.s(22)
        Layout.preferredWidth: confirmPopup.width - confirmPopup.s(24) * 2
        Layout.preferredHeight: confirmPopup.preset && confirmPopup.preset.community ? Math.round(width * 9 / 16) : settingsPreview.height
        visible: confirmPopup.preset !== null && (confirmPopup.preset.community || confirmPopup.tab !== null)
        opacity: Math.min(1, confirmPopup.reveal)
        scale: 0.92 + 0.08 * Math.min(1, confirmPopup.reveal)

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.35)
            shadowVerticalOffset: confirmPopup.s(3)
            shadowBlur: 0.4
        }

        PresetPreview {
            id: settingsPreview
            width: parent.width
            visible: !(confirmPopup.preset && confirmPopup.preset.community)
            tab: confirmPopup.tab
            preset: visible ? confirmPopup.preset : null
            cornerRadius: ThemeBackend.borderRadius
        }

        Rectangle {
            id: communityMask
            anchors.fill: parent
            radius: ThemeBackend.borderRadius
            visible: false
            layer.enabled: true
        }

        Rectangle {
            anchors.fill: parent
            visible: confirmPopup.preset !== null && !!confirmPopup.preset.community
            color: ThemeBackend.surface0
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: communityMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            BoundedImage {
                anchors.fill: parent
                source: confirmPopup.preset && confirmPopup.preset.community ? CommunityPresets.previewFile(confirmPopup.preset.id) : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: confirmBody.implicitHeight + confirmPopup.s(22) * 2

        ColumnLayout {
            id: confirmBody
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: confirmPopup.s(24)
            anchors.rightMargin: confirmPopup.s(24)
            spacing: confirmPopup.s(18)
            opacity: confirmPopup.applying ? 0.0 : 1.0
            enabled: !confirmPopup.applying
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            Text {
                Layout.fillWidth: true
                text: I18n.t("guide.general.presets.confirm.desc", "Are you sure you want to apply this preset without saving your own settings first? It will override your existing settings, and you won't be able to recover them.")
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: confirmPopup.s(13)
                horizontalAlignment: I18n.textAlignment
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: confirmPopup.s(8)

                Checkbox {
                    id: dontShowCheck
                    size: confirmPopup.s(24)
                    text: I18n.t("guide.general.presets.confirm.dont_show", "Do not show me this again")
                    textFontSize: confirmPopup.s(12)
                    textColor: ThemeBackend.subtext0
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                }

                ClickButton {
                    Layout.alignment: Qt.AlignVCenter
                    implicitHeight: confirmPopup.s(32)
                    buttonText: I18n.t("guide.general.presets.confirm.cancel", "Cancel")
                    accentColor: ThemeBackend.surface0
                    textColor: ThemeBackend.text
                    cornerRadius: ThemeBackend.clampedBorderRadius
                    horizontalPadding: confirmPopup.s(16)
                    textFontSize: confirmPopup.s(12)
                    onTriggered: confirmPopup.close()
                }

                ClickButton {
                    Layout.alignment: Qt.AlignVCenter
                    implicitHeight: confirmPopup.s(32)
                    enabled: confirmPopup.remaining === 0 && !confirmPopup.applying
                    opacity: enabled ? 1.0 : 0.5
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    buttonText: I18n.t("guide.general.presets.confirm.apply", "Apply") + (confirmPopup.remaining > 0 ? " (" + confirmPopup.remaining + ")" : "")
                    buttonIcon: "󰄬"
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.crust
                    cornerRadius: ThemeBackend.clampedBorderRadius
                    horizontalPadding: confirmPopup.s(16)
                    iconFontSize: confirmPopup.s(15)
                    textFontSize: confirmPopup.s(12)
                    onTriggered: confirmPopup.startApply(dontShowCheck.checked)
                }
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: confirmPopup.s(12)
            opacity: confirmPopup.applying ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

            LoaderIcon {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: confirmPopup.s(44)
                Layout.preferredHeight: confirmPopup.s(44)
                accentColor: ThemeBackend.mauve
                running: confirmPopup.applying
                morphSpeed: 1.2
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: I18n.t("guide.general.presets.confirm.applying_desc", "Hang tight, your shell is being restyled")
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: confirmPopup.s(12)
                font.bold: true
            }
        }
    }
}
