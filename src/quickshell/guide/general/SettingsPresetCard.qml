import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import "../../"
import "../../reusables"
import "../display"

Rectangle {
    id: presetCard
    required property var tab
    required property real tileWidth
    required property var modelData
    required property int index
    readonly property var rootObj: tab.rootObj

    property color accentColor: ThemeBackend.surface0
    property real popScale: 1.0
    property real flashOpacity: 0.0

    readonly property var settings: modelData.settings || {}
    readonly property var themeSettings: settings.theme || {}
    readonly property var presetPalette: modelData.palette || themeSettings.colors || {}

    function paletteColor(key, fallback) {
        return presetPalette[key] ? presetPalette[key] : fallback;
    }

    readonly property string createdText: {
        if (!modelData.created) return "";
        return new Date(modelData.created).toLocaleDateString(Qt.locale(I18n.qtLocaleName), Locale.ShortFormat);
    }

    width: presetCard.tileWidth
    height: previewBox.height + rootObj.s(52)
    radius: ThemeBackend.borderRadius
    clip: true

    color: presetGlass.active ? "transparent" : (presetMouse.pressed ? Qt.darker(presetCard.accentColor, 1.28) : (presetHover.hovered ? Qt.darker(presetCard.accentColor, 1.14) : presetCard.accentColor))
    Behavior on color { ColorAnimation { duration: 150 } }

    GlassFill {
        id: presetGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: presetCard.accentColor
        tintAmount: presetMouse.pressed ? 0.55 : (presetHover.hovered ? 0.42 : 0.3)
        press: presetMouse.pressed ? 1 : (presetHover.hovered ? 0.25 : 0)
        pulse: Math.min(1, presetCard.flashOpacity * 2.5)
        Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        Behavior on tintAmount { NumberAnimation { duration: 150 } }
    }

    scale: (presetMouse.pressed ? 0.993 : (presetHover.hovered ? 1.007 : 1.0)) * presetCard.popScale
    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

    HoverHandler {
        id: presetHover
    }

    Rectangle {
        anchors.fill: parent
        radius: ThemeBackend.borderRadius
        color: "#ffffff"
        opacity: presetCard.flashOpacity
        visible: !presetGlass.active
        PropertyAnimation on opacity { id: flashAnim; to: 0; duration: 400; easing.type: Easing.OutExpo }
    }

    SequentialAnimation {
        id: popAnim
        NumberAnimation { target: presetCard; property: "popScale"; to: 1.015; duration: 100; easing.type: Easing.OutQuad }
        NumberAnimation { target: presetCard; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
    }

    MouseArea {
        id: presetMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            popAnim.start();
            presetCard.flashOpacity = 0.15;
            flashAnim.start();
            if (typeof Sounds !== "undefined") {
                Sounds.playSfx("reusables/clickbutton/click.wav");
            }
            presetCard.tab.requestApply(presetCard.modelData);
        }
    }

    PresetPreview {
        id: previewBox
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        tab: presetCard.tab
        preset: presetCard.modelData
        roundBottom: false
        baseColor: presetCard.accentColor
    }

    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.top: previewBox.bottom

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: rootObj.s(10)
            anchors.rightMargin: rootObj.s(8)
            spacing: rootObj.s(6)

            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: false
                Layout.minimumWidth: rootObj.s(24)
                Layout.preferredWidth: Math.ceil(Math.max(nameTextMetrics.advanceWidth, createdLabelMetrics.advanceWidth)) + 2
                spacing: 0

                TextMetrics {
                    id: nameTextMetrics
                    font: nameText.font
                    text: nameText.text
                }

                TextMetrics {
                    id: createdLabelMetrics
                    font: createdLabel.font
                    text: createdLabel.text
                }

                Text {
                    id: nameText
                    text: presetCard.modelData.isSystem ? I18n.t("guide.general.presets.system." + presetCard.modelData.id, presetCard.modelData.name || presetCard.modelData.id) : (presetCard.modelData.name || presetCard.modelData.id || "")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(12)
                    font.bold: true
                    color: ThemeBackend.text
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    id: createdLabel
                    visible: text !== ""
                    text: presetCard.createdText
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(10)
                    color: ThemeBackend.subtext0
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            Row {
                Layout.alignment: Qt.AlignVCenter
                spacing: rootObj.s(4)

                Repeater {
                    model: ["text", "blue", "mauve", "peach", "green", "red"]
                    delegate: Rectangle {
                        required property string modelData
                        width: rootObj.s(8)
                        height: rootObj.s(8)
                        radius: rootObj.s(4)
                        color: presetCard.paletteColor(modelData, ThemeBackend[modelData])
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredWidth: 0
            }

            ClickButton {
                Layout.alignment: Qt.AlignVCenter
                implicitHeight: rootObj.s(26)
                buttonText: I18n.t("guide.general.presets.export.button", "Export")
                buttonIcon: "󰈇"
                accentColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                horizontalPadding: rootObj.s(10)
                iconFontSize: rootObj.s(12)
                textFontSize: rootObj.s(11)
                onTriggered: presetCard.tab.exportPreset(presetCard.modelData)
            }

            ClickButton {
                visible: !presetCard.modelData.isSystem
                Layout.alignment: Qt.AlignVCenter
                implicitHeight: rootObj.s(26)
                buttonText: I18n.t("guide.general.presets.share.button", "Share")
                buttonIcon: "\uDB81\uDC97"
                accentColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                horizontalPadding: rootObj.s(10)
                iconFontSize: rootObj.s(12)
                textFontSize: rootObj.s(11)
                onTriggered: presetCard.tab.sharePreset(presetCard.modelData)
            }

            DeleteButton {
                visible: !presetCard.modelData.isSystem
                size: rootObj.s(26)
                accentColor: ThemeBackend.surface1
                cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                iconFontSize: rootObj.s(13)
                Layout.alignment: Qt.AlignVCenter
                onClicked: presetCard.tab.deletePreset(presetCard.modelData)
            }
        }
    }
}
