import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../reusables"
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent
    clip: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 220
    property real minHeight: 130
    property real maxWidth: 500
    property real maxHeight: 300
    property real minAspect: 1.2
    property real maxAspect: 2.8
    property bool isRound: false
    readonly property bool christmasRunning: Festive.decorations && root.visible

    Rectangle {
        id: cardBg
        anchors.fill: parent
        color: (ThemeBackend.liquidGlass && widgetBgBlur.active) ? "transparent" : Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)
        radius: ThemeBackend.clampedBorderRadius
        clip: true

        WallpaperBlur {
            id: widgetBgBlur
            z: -1
            opacity: root.surfaceOpacity
            anchors.fill: parent
            radius: parent.radius
        }

        Loader {
            active: Festive.decorations
            opacity: root.surfaceOpacity
            anchors.fill: parent
            z: 0
            sourceComponent: Rectangle {
                radius: cardBg.radius
                enabled: false
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.07) }
                    GradientStop { position: 1.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.06) }
                }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Scaler.s(10)
            spacing: Scaler.s(8)

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Scaler.s(10)

                Item {
                    Layout.preferredWidth: Scaler.s(70)
                    Layout.preferredHeight: Scaler.s(70)

                    ImageBox {
                        id: avatarBox
                        anchors.fill: parent
                        size: Scaler.s(70)
                        cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(12)) : Scaler.s(12)
                        imageRadius: cornerRadius
                        source: SystemInfo.avatarPath !== "" ? "file://" + SystemInfo.avatarPath : ""
                        backgroundColor: SystemInfo.avatarPath === "" ? ThemeBackend.surface1 : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: ""
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: Scaler.s(30)
                            color: ThemeBackend.text
                            visible: SystemInfo.avatarPath === ""
                        }
                    }

                    Loader {
                        active: Festive.decorations
                        anchors.fill: parent
                        z: 10
                        sourceComponent: Item {
                            enabled: false
                            SantaHat {
                                u: Math.max(0.7, Math.min(parent.width, parent.height) / 64)
                                swaying: root.christmasRunning
                                baseRotation: I18n.rtl ? 16 : -16
                                felt: Festive.red
                                x: I18n.rtl ? parent.width - width * 0.82 - parent.width * 0.12 : -width * 0.18 + parent.width * 0.12
                                y: -height * 0.45
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: Scaler.s(6)

                    ClickButton {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Scaler.s(32)
                        cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(8)) : Scaler.s(8)
                        horizontalPadding: Scaler.s(10)
                        contentAlignment: Qt.AlignLeft
                        buttonIcon: ""
                        iconFontSize: Scaler.s(15)
                        buttonText: SystemInfo.username !== "" ? SystemInfo.username : "User"
                        textFontSize: Scaler.s(12)
                        accentColor: ThemeBackend.surface1
                        bgOpacity: ThemeBackend.elementOpacity
                        textColor: ThemeBackend.text
                        onClicked: ShellRouter.toggle("settings")
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Scaler.s(32)

                        Loader {
                            active: Festive.decorations
                            anchors.fill: parent
                            z: -1
                            sourceComponent: WidgetControlGlow {
                                glowColor: Festive.gold
                                activeGlow: false
                                running: root.christmasRunning
                            }
                        }

                        ClickButton {
                            anchors.fill: parent
                            cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(8)) : Scaler.s(8)
                            horizontalPadding: Scaler.s(10)
                            contentAlignment: Qt.AlignLeft
                            buttonIcon: ""
                            iconFontSize: Scaler.s(15)
                            buttonText: "Lock"
                            textFontSize: Scaler.s(12)
                            accentColor: Festive.decorations ? Qt.tint(ThemeBackend.surface1, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.22)) : ThemeBackend.surface1
                            bgOpacity: ThemeBackend.elementOpacity
                            textColor: Festive.decorations ? Festive.gold : ThemeBackend.mauve

                            onClicked: {
                                Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/lock.sh"]);
                            }
                        }

                        Loader {
                            active: Festive.decorations
                            anchors.fill: parent
                            z: 10
                            sourceComponent: WidgetControlOver {
                                detailKind: "holly"
                                mirrored: I18n.rtl
                                seed: 617
                                running: root.christmasRunning
                                accentColor: Festive.red
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Scaler.s(36)
                spacing: Scaler.s(6)

                Repeater {
                    model: [
                        { cmd: "sleep", icon: "󰒲", weight: 1.0 },
                        { cmd: "reboot", icon: "󰑓", weight: 2.0 },
                        { cmd: "poweroff", icon: "", weight: 3.0 }
                    ]

                    delegate: FillButton {
                        id: actionCapsule
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        vertical: true
                        horizontalPadding: 0
                        cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(8)) : Scaler.s(8)
                        buttonIcon: modelData.icon
                        buttonText: ""
                        iconFontSize: Scaler.s(16)
                        accentColor: Festive.decorations
                            ? (modelData.cmd === "sleep" ? Festive.blue : (modelData.cmd === "reboot" ? Festive.gold : Festive.red))
                            : (modelData.cmd === "sleep" ? ThemeBackend.blue : (modelData.cmd === "reboot" ? ThemeBackend.peach : ThemeBackend.red))
                        baseColor: ThemeBackend.surface1
                        hoverColor: ThemeBackend.surface2 !== undefined ? ThemeBackend.surface2 : Qt.lighter(ThemeBackend.surface1, 1.12)
                        bgOpacity: ThemeBackend.elementOpacity
                        textColor: ThemeBackend.text
                        restTextColor: ThemeBackend.subtext0
                        filledTextColor: ThemeBackend.crust
                        fillDuration: modelData.cmd === "poweroff" ? 2000 : (modelData.cmd === "sleep" ? 1100 : Math.round(550 * modelData.weight))
                        autoResetTimeout: 450

                        onTriggered: exitTimer.restart()

                        Timer {
                            id: exitTimer
                            interval: 450
                            repeat: false
                            onTriggered: {
                                let cmd = actionCapsule.modelData.cmd;
                                let scriptPath = Caching.serpantinumDir + "/scripts/system/" + (cmd === "sleep" ? "suspend.sh" : cmd + ".sh");
                                Quickshell.execDetached(["bash", scriptPath]);
                            }
                        }
                    }
                }
            }
        }

        Loader {
            active: Festive.decorations
            anchors.fill: parent
            z: 20
            sourceComponent: UserChristmasDecor {
                running: root.christmasRunning
                cardRadius: cardBg.radius
            }
        }
    }
}
