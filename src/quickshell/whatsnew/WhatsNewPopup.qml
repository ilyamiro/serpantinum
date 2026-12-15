import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../"
import "../reusables"
import "."

ShellOverlayWindow {
    id: popup

    WlrLayershell.namespace: "serpantinum-whatsnew"
    overlayOpen: true
    escapeEnabled: false
    dismissOnOutsideClick: false
    focusTarget: card

    readonly property bool hasPrevious: WhatsNew.previousVersion !== ""
    readonly property bool christmas: WhatsNew.release === "2.6.0"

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

    Timer {
        id: appliedCloseTimer
        interval: 1100
        onTriggered: popup.close()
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
        height: hero.y + hero.height + cardLayout.implicitHeight + popup.s(22) + popup.s(28)
        color: ThemeBackend.liquidGlass ? ThemeBackend.glassContentPane : ThemeBackend.base
        border.width: ThemeBackend.liquidGlass ? 1 : 0
        border.color: ThemeBackend.liquidGlass ? ThemeBackend.glassSubtleBorder : "transparent"
        radius: ThemeBackend.clampedBorderRadius
        opacity: popup.reveal
        scale: 0.94 + 0.06 * popup.reveal

        WallpaperBlur {
            id: whatsNewBlur
            z: -1
            anchors.fill: parent
            radius: parent.radius
            standalone: true
            surfaceEnabled: false
        }

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.4)
            shadowVerticalOffset: popup.s(4)
            shadowBlur: 0.5
        }

        Item {
            id: hero
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: heroColumn.implicitHeight + popup.s(24) * 2 + popup.s(popup.christmas ? 16 : 0)

            Rectangle {
                id: heroMask
                anchors.fill: parent
                topLeftRadius: card.radius
                topRightRadius: card.radius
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
                    color: ThemeBackend.liquidGlass ? "transparent" : Qt.alpha(ThemeBackend.mauve, 0.16)
                }

                Snake {
                    anchors.fill: parent
                    visible: !ThemeBackend.liquidGlass
                    running: !ThemeBackend.liquidGlass
                    unit: popup.s(55) / 100
                    speed: 0.25
                    segments: 32
                    color: ThemeBackend.mauve
                    opacity: 0.22 * popup.reveal
                }

                Loader {
                    anchors.fill: parent
                    active: !ThemeBackend.liquidGlass
                    opacity: popup.newReveal
                    Component.onCompleted: if (active) setSource(Qt.resolvedUrl("../notifications/styles/MaterialDecor.qml"), { card: decorCard })
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    visible: ThemeBackend.liquidGlass
                    color: ThemeBackend.glassSubtleBorder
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
                anchors.topMargin: popup.s(popup.christmas ? 40 : 24)
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    layoutDirection: I18n.layoutDirection

                    Item {
                        Layout.preferredWidth: popup.s(52)
                        Layout.preferredHeight: popup.s(52)
                        scale: popup.newReveal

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
                            text: popup.christmas ? "" : "󰚰"
                            color: ThemeBackend.crust
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: popup.s(22)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.leftMargin: popup.s(6)
                        Layout.rightMargin: popup.s(6)
                        text: popup.christmas ? I18n.t("whatsnew.christmas.title", "Christmas update") : I18n.t("whatsnew.title", "What's new")
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(26)
                        font.bold: true
                        horizontalAlignment: I18n.textAlignment
                        elide: Text.ElideRight
                        opacity: popup.oldReveal
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.topMargin: popup.s(18)
                    text: "v" + WhatsNew.currentVersion
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(44)
                    font.weight: Font.DemiBold
                    horizontalAlignment: I18n.textAlignment
                    opacity: Math.min(1, popup.newReveal)
                    transform: Translate {
                        y: popup.s(10) * (1 - Math.min(1, popup.newReveal))
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: popup.hasPrevious
                    text: "v" + WhatsNew.previousVersion
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(14)
                    font.strikeout: true
                    horizontalAlignment: I18n.textAlignment
                    opacity: 0.35 * popup.arrowReveal
                }
            }
        }

        Loader {
            anchors.fill: parent
            active: popup.christmas
            sourceComponent: Component { ChristmasDecor {} }
        }

        ColumnLayout {
            id: cardLayout
            anchors.top: hero.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: popup.s(28)
            anchors.topMargin: popup.s(22)
            spacing: popup.s(18)

            Loader {
                id: notesLoader
                Layout.fillWidth: true
                Layout.preferredHeight: item ? item.implicitHeight : 0
                active: !popup.christmas
                source: "ReleaseNotes.qml"
            }

            Loader {
                Layout.fillWidth: true
                Layout.preferredHeight: item ? item.implicitHeight : 0
                active: popup.christmas
                sourceComponent: Component {
                    ChristmasUpdate {
                        dryRun: WhatsNew.dryRun
                        onAccepted: appliedCloseTimer.start()
                    }
                }
            }

            ClickButton {
                Layout.alignment: I18n.rtl ? Qt.AlignLeft : Qt.AlignRight
                implicitHeight: popup.s(30)
                horizontalPadding: popup.s(18)
                cornerRadius: ThemeBackend.clampedBorderRadius
                buttonText: popup.christmas ? I18n.t("whatsnew.christmas.no", "No thanks") : I18n.t("whatsnew.exit", "Exit")
                textFontSize: popup.s(12)
                accentColor: popup.christmas ? ThemeBackend.surface0 : ThemeBackend.mauve
                textColor: popup.christmas ? ThemeBackend.subtext0 : (ThemeBackend.liquidGlass ? ThemeBackend.glassContrastText(ThemeBackend.mauve) : ThemeBackend.crust)
                enabled: !popup.closing
                onClicked: popup.close()
            }
        }
    }
}
