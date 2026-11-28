import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../"
import "../reusables"

ShellOverlayWindow {
    id: popup

    WlrLayershell.namespace: "serpantinum-whatsnew"
    overlayOpen: true
    escapeEnabled: false
    dismissOnOutsideClick: false
    focusTarget: card

    readonly property bool hasPrevious: WhatsNew.previousVersion !== ""

    property real reveal: 0.0
    property bool closing: false

    property real oldReveal: 0.0
    property real arrowReveal: 0.0
    property real newReveal: 0.0

    function close() {
        if (popup.closing) return;
        popup.closing = true;
        introAnim.stop();
        revealAnim.to = 0.0;
        revealAnim.restart();
    }

    NumberAnimation {
        id: revealAnim
        target: popup
        property: "reveal"
        to: 1.0
        duration: 320
        easing.type: Easing.OutCubic
        onFinished: {
            if (popup.closing) WhatsNew.dismiss();
        }
    }

    SequentialAnimation {
        id: introAnim
        PauseAnimation { duration: 200 }
        NumberAnimation { target: popup; property: "oldReveal"; to: 1.0; duration: popup.hasPrevious ? 260 : 0; easing.type: Easing.OutCubic }
        NumberAnimation { target: popup; property: "arrowReveal"; to: 1.0; duration: popup.hasPrevious ? 320 : 0; easing.type: Easing.OutCubic }
        NumberAnimation { target: popup; property: "newReveal"; to: 1.0; duration: 360; easing.type: Easing.OutBack }
    }

    Component.onCompleted: {
        popup.screen = Compositor.focusedScreen();
        revealAnim.start();
        introAnim.start();
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: 0.55 * popup.reveal
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onWheel: (wheel) => wheel.accepted = true
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: popup.s(680)
        height: cardLayout.implicitHeight + popup.s(28) * 2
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

        ColumnLayout {
            id: cardLayout
            anchors.fill: parent
            anchors.margins: popup.s(28)
            spacing: popup.s(18)

            Text {
                Layout.fillWidth: true
                text: I18n.t("whatsnew.title", "What's new")
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: popup.s(26)
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
            }

            Item {
                id: versionRow
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: -popup.s(10)
                implicitWidth: versionItems.implicitWidth
                implicitHeight: Math.max(oldText.y + oldText.height, arrowBox.y + arrowBox.height, newText.y + newText.height)

                function inkCenter(textItem, metrics) {
                    return textItem.baselineOffset + metrics.tightBoundingRect.y + metrics.tightBoundingRect.height / 2;
                }

                readonly property real centerLine: Math.max(
                    popup.hasPrevious ? inkCenter(oldText, oldMetrics) : 0,
                    popup.hasPrevious ? inkCenter(arrow, arrowMetrics) : 0,
                    inkCenter(newText, newMetrics))

                TextMetrics { id: oldMetrics; font: oldText.font; text: oldText.text }
                TextMetrics { id: arrowMetrics; font: arrow.font; text: arrow.text }
                TextMetrics { id: newMetrics; font: newText.font; text: newText.text }

                Row {
                    id: versionItems
                    layoutDirection: I18n.layoutDirection
                    spacing: popup.s(8)

                    Text {
                        id: oldText
                        visible: popup.hasPrevious
                        y: versionRow.centerLine - versionRow.inkCenter(oldText, oldMetrics)
                        text: "v" + WhatsNew.previousVersion
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(11)
                        opacity: popup.oldReveal
                    }

                    Item {
                        id: arrowBox
                        visible: popup.hasPrevious
                        y: versionRow.centerLine - versionRow.inkCenter(arrow, arrowMetrics)
                        width: arrow.implicitWidth
                        height: arrow.implicitHeight
                        clip: true

                        Text {
                            id: arrow
                            text: I18n.rtl ? "󰁍" : "󰁔"
                            color: ThemeBackend.mauve
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: popup.s(13)
                            x: (I18n.rtl ? 1 : -1) * width * (1 - popup.arrowReveal)
                            opacity: popup.arrowReveal
                        }
                    }

                    Text {
                        id: newText
                        y: versionRow.centerLine - versionRow.inkCenter(newText, newMetrics)
                        text: "v" + WhatsNew.currentVersion
                        color: ThemeBackend.mauve
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(19)
                        font.bold: true
                        opacity: Math.min(1, popup.newReveal)
                        scale: 0.7 + 0.3 * popup.newReveal
                    }
                }
            }

            Item {
                Layout.preferredHeight: popup.s(4)
            }

            Loader {
                id: notesLoader
                Layout.fillWidth: true
                Layout.preferredHeight: item ? item.implicitHeight : 0
                source: "ReleaseNotes.qml"
            }

            ClickButton {
                Layout.alignment: I18n.rtl ? Qt.AlignLeft : Qt.AlignRight
                implicitHeight: popup.s(38)
                horizontalPadding: popup.s(28)
                cornerRadius: ThemeBackend.clampedBorderRadius
                buttonText: I18n.t("whatsnew.exit", "Exit")
                textFontSize: popup.s(14)
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                enabled: !popup.closing
                onClicked: popup.close()
            }
        }
    }
}
