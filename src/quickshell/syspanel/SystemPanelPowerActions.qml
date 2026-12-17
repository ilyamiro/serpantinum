import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"
import "../reusables"

RowLayout {
    id: powerRow
    required property var panel

    Layout.fillWidth: true
    Layout.preferredHeight: panel.s(73)
    Layout.maximumHeight: panel.s(73)
    spacing: panel.s(6)

    Repeater {
        model: ListModel {
            ListElement { cmd: "lock"; icon: ""; weight: 1.0; hold: 550; script: "scripts/lock.sh"; danger: false }
            ListElement { cmd: "sleep"; icon: "ᶻ 𝗓 𝗓"; weight: 1.0; hold: 1100; script: "scripts/system/suspend.sh"; danger: false }
            ListElement { cmd: "hibernate"; icon: "󰤄"; weight: 1.5; hold: 825; script: "scripts/system/hibernate.sh"; danger: true }
            ListElement { cmd: "reboot"; icon: "󰑓"; weight: 2.5; hold: 1375; script: "scripts/system/reboot.sh"; danger: false }
            ListElement { cmd: "poweroff"; icon: ""; weight: 3.5; hold: 2000; script: "scripts/system/poweroff.sh"; danger: true }
        }

        delegate: Rectangle {
            id: actionCapsule
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: panel.boxRadius
            clip: !ThemeBackend.liquidGlass

            property bool isHibernate: cmd === "hibernate"
            property bool isDisabled: isHibernate && !panel.canHibernate
            property bool isDanger: danger
            property bool showError: false
            property int chargingSoundHandle: -1

            opacity: panel.introActions
            transform: [
                Translate {
                    id: shakeTranslate
                    x: 0
                    onXChanged: if (ThemeBackend.liquidGlass && capsuleBlur.active) capsuleBlur.pokeTrack()
                },
                Translate {
                    x: (panel.isLeftAnchored ? -panel.rowSlideDistance : panel.rowSlideDistance) * (1.0 - panel.introActions)
                    onXChanged: if (ThemeBackend.liquidGlass && capsuleBlur.active) capsuleBlur.pokeTrack()
                }
            ]

            readonly property color glassHoverTint: ThemeBackend.isLightTheme ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(1, 1, 1, 0.08)
            readonly property color glassPressedTint: ThemeBackend.isLightTheme ? Qt.rgba(0, 0, 0, 0.11) : Qt.rgba(1, 1, 1, 0.16)

            color: (ThemeBackend.liquidGlass && capsuleBlur.active)
                ? ((actionMa.pressed && !isDisabled) ? glassPressedTint : ((actionMa.containsMouse && !isDisabled) ? glassHoverTint : "transparent"))
                : ThemeBackend.faded((actionMa.containsMouse && !isDisabled) ? ThemeBackend.surface1 : Qt.darker(ThemeBackend.surface0, 1.04))

            WallpaperBlur {
                id: capsuleBlur
                z: -1
                anchors.fill: parent
                radius: parent.radius
                standalone: true
                surfaceEnabled: ThemeBackend.liquidGlass && panel.visible
            }
            Behavior on color {
                enabled: panel.visible
                ColorAnimation { duration: 250 }
            }

            scale: (actionMa.pressed && !isDisabled) ? (0.98 - (0.01 * weight)) : ((actionMa.containsMouse && !isDisabled) ? 1.02 : 1.0)
            Behavior on scale {
                enabled: panel.visible
                NumberAnimation { duration: 400; easing.type: Easing.OutQuart }
            }

            property real fillLevel: 0.0
            property bool triggered: false
            property real flashOpacity: 0.0
            property real wavePhase: 0.0
            readonly property real waveAmp: fillLevel < 0.99 ? (panel.s(10) * Math.sin(fillLevel * Math.PI)) : 0
            readonly property color waveColor: danger ? ThemeBackend.red : ThemeBackend.blue

            NumberAnimation on wavePhase {
                running: panel.visible && actionCapsule.fillLevel > 0.0 && actionCapsule.fillLevel < 1.0
                loops: Animation.Infinite
                from: 0; to: Math.PI * 2; duration: 800
            }

            Connections {
                target: panel
                function onVisibleChanged() {
                    if (actionCapsule.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                        Sounds.stopSfx(actionCapsule.chargingSoundHandle);
                        actionCapsule.chargingSoundHandle = -1;
                    }
                    actionCapsule.fillLevel = 0.0;
                    actionCapsule.triggered = false;
                    actionCapsule.flashOpacity = 0.0;
                    fillAnim.stop();
                    drainAnim.stop();
                }
            }

            SequentialAnimation {
                id: shakeAnim
                NumberAnimation { target: shakeTranslate; property: "x"; to: -panel.s(3); duration: 50 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: panel.s(3); duration: 50 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: -panel.s(3); duration: 50 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: panel.s(3); duration: 50 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: 0; duration: 50 }
                onStarted: actionCapsule.showError = true
                onStopped: actionCapsule.showError = false
            }

            function triggerError() {
                shakeAnim.stop();
                shakeAnim.start();
            }

            Loader {
                anchors.fill: parent
                active: panel.visible && actionCapsule.fillLevel > 0.001 && !ThemeBackend.liquidGlass
                sourceComponent: Component {
                    FluidWave {
                        anchors.fill: parent
                        radius: actionCapsule.radius
                        fillLevel: actionCapsule.fillLevel
                        waveAmp: actionCapsule.waveAmp
                        phase: actionCapsule.wavePhase
                        vertical: 1.0
                        color1: actionCapsule.waveColor
                        color2: actionCapsule.waveColor
                    }
                }
            }

            Loader {
                anchors.centerIn: parent
                width: parent.height
                height: parent.width
                active: panel.visible && ThemeBackend.liquidGlass && actionCapsule.fillLevel > 0.001
                sourceComponent: Component {
                    LiquidFill {
                        anchors.fill: parent
                        rotation: -90
                        radius: actionCapsule.radius
                        fillLevel: actionCapsule.fillLevel
                        waveAmp: actionCapsule.waveAmp
                        phase: actionCapsule.wavePhase
                        color1: Qt.lighter(actionCapsule.waveColor, 1.1)
                        color2: actionCapsule.waveColor
                        bodyAlpha: 0.4
                        property real lift: (actionCapsule.fillLevel > 0.001 && actionCapsule.fillLevel < 0.999) ? 1.0 : 0.0
                        Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                        scale: 1.0 + 0.07 * lift
                    }
                }
            }

            Loader {
                anchors.fill: parent
                active: Festive.decorations && panel.visible
                sourceComponent: Component {
                    SystemPanelPowerChristmasDecor {
                        panel: powerRow.panel
                        cornerRadius: actionCapsule.radius
                        hovered: actionMa.containsMouse
                        disabled: actionCapsule.isDisabled
                        danger: actionCapsule.isDanger
                        fillLevel: actionCapsule.fillLevel
                        glassActive: ThemeBackend.liquidGlass
                    }
                }
            }

            Rectangle {
                anchors.fill: parent; radius: actionCapsule.radius; color: "#ffffff"
                opacity: actionCapsule.flashOpacity
                visible: actionCapsule.flashOpacity > 0.001
            }

            NumberAnimation {
                id: cardFlashAnim
                target: actionCapsule
                property: "flashOpacity"
                to: 0
                duration: 500
                easing.type: Easing.OutExpo
            }

            Rectangle {
                anchors.fill: parent
                color: ThemeBackend.red
                opacity: actionCapsule.showError ? 0.15 : 0.0
                radius: actionCapsule.radius
                Behavior on opacity {
                    enabled: panel.visible
                    NumberAnimation { duration: 250 }
                }
                z: 4
            }

            Text {
                anchors.centerIn: parent
                font.family: ThemeBackend.iconFont
                font.pixelSize: panel.s(19)
                color: isDisabled ? ThemeBackend.surface2 : (actionMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0)
                text: icon
                Behavior on color {
                    enabled: panel.visible
                    ColorAnimation { duration: 150 }
                }
            }

            Loader {
                anchors.fill: parent
                active: panel.visible && actionCapsule.fillLevel > 0.001
                sourceComponent: Component {
                    WaveClip {
                        anchors.fill: parent
                        radius: actionCapsule.radius
                        fillLevel: actionCapsule.fillLevel
                        waveAmp: actionCapsule.waveAmp
                        phase: actionCapsule.wavePhase
                        vertical: true

                        Text {
                            anchors.centerIn: parent
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: panel.s(19)
                            color: ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.crust
                            text: icon
                        }
                    }
                }
            }

            MouseArea {
                id: actionMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: isDisabled ? Qt.ForbiddenCursor : (actionCapsule.triggered ? Qt.ArrowCursor : Qt.PointingHandCursor)

                onPressed: {
                    if (isDisabled) {
                        actionCapsule.triggerError();
                        Quickshell.execDetached([
                            "serpantinum-core", "notify",
                            "--app", I18n.t("syspanel.actions.system_name"),
                            "--urgency", "normal",
                            "--icon", "dialog-warning",
                            "--",
                            I18n.t("syspanel.actions.hibernate_error_title"),
                            I18n.t("syspanel.actions.hibernate_error_body")
                        ]);
                    } else if (!actionCapsule.triggered) {
                        if (actionCapsule.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                            Sounds.stopSfx(actionCapsule.chargingSoundHandle);
                            actionCapsule.chargingSoundHandle = -1;
                        }
                        if (typeof Sounds !== "undefined") {
                            actionCapsule.chargingSoundHandle = Sounds.playUntilStopped("reusables/fillbutton/charge_loop.wav", 0.6, false);
                        }
                        drainAnim.stop();
                        fillAnim.start();
                    }
                }
                onReleased: {
                    if (!isDisabled && !actionCapsule.triggered && actionCapsule.fillLevel < 1.0) {
                        if (actionCapsule.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                            Sounds.stopSfx(actionCapsule.chargingSoundHandle);
                            actionCapsule.chargingSoundHandle = -1;
                        }
                        fillAnim.stop();
                        drainAnim.start();
                    }
                }
                onCanceled: {
                    if (!isDisabled && !actionCapsule.triggered) {
                        if (actionCapsule.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                            Sounds.stopSfx(actionCapsule.chargingSoundHandle);
                            actionCapsule.chargingSoundHandle = -1;
                        }
                        fillAnim.stop();
                        drainAnim.start();
                    }
                }
            }

            NumberAnimation {
                id: fillAnim; target: actionCapsule; property: "fillLevel"; to: 1.0
                duration: hold * (1.0 - actionCapsule.fillLevel); easing.type: Easing.InSine
                onFinished: {
                    actionCapsule.triggered = true;
                    actionCapsule.flashOpacity = 0.6;
                    if (actionCapsule.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                        Sounds.stopSfx(actionCapsule.chargingSoundHandle);
                        actionCapsule.chargingSoundHandle = -1;
                    }
                    if (typeof Sounds !== "undefined") {
                        Sounds.playSfx("reusables/fillbutton/button.wav");
                    }
                    cardFlashAnim.start();
                    drainAnim.start();
                    ShellRouter.close("system");
                    exitTimer.start();
                }
            }

            NumberAnimation {
                id: drainAnim; target: actionCapsule; property: "fillLevel"; to: 0.0
                duration: 1500 * actionCapsule.fillLevel; easing.type: Easing.OutQuad
            }

            Timer {
                id: exitTimer; interval: 500
                onTriggered: {
                    if (actionCapsule.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                        Sounds.stopSfx(actionCapsule.chargingSoundHandle);
                        actionCapsule.chargingSoundHandle = -1;
                    }
                    Quickshell.execDetached(["bash", Caching.serpantinumDir + "/" + script]);

                    actionCapsule.fillLevel = 0.0;
                    actionCapsule.triggered = false;
                }
            }
        }
    }
}
