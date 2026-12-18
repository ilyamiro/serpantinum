import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Window
import QtCore
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking
import "../"
import "../reusables"

Item {
    required property var window
    property alias repeater: coreRepeater
    id: orbitContainer
    anchors.fill: parent
    anchors.bottomMargin: window.s(65)
    z: 1

    Repeater {
        id: coreRepeater
        model: 5

        delegate: Item {
            id: coreContainer

            property var myDevice: window.currentCores[index]

            property bool isPrimary: index === 0
            property bool hasDevice: myDevice !== null
            property bool isReallyActive: window.currentPower && (hasDevice || (isPrimary && window.activeCoreCount === 0))

            property real activeTransition: isReallyActive ? 1.0 : 0.0
            property real coreIntroStart: 0.10 + (window.coreVisualIndices[index] * 0.04)
            property real coreIntroProg: window.easeBack(window.animWin(window.introState, coreIntroStart, coreIntroStart + 0.22))
            property real bumpScale: 1.0

            SequentialAnimation on bumpScale {
                id: coreBumpAnim
                running: false
                NumberAnimation { to: 1.15; duration: 250; easing.type: Easing.OutBack }
                NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.OutQuint }
            }

            Behavior on activeTransition {
                enabled: window.visible && window.introState >= 0.3
                NumberAnimation { duration: 1400; easing.type: Easing.OutExpo }
            }

            property real multiShift: window.activeMode === "eth" ? 0.0 : window.multiTransitionState

            width: window.currentPower ? (window.s(170) - (window.s(25) * multiShift) - (window.s(12) * Math.max(0, window.smoothedActiveCoreCount - 2))) : window.s(140)
            height: width

            property real myBaseAngle: (window.coreVisualIndices[index] / Math.max(1, window.activeCoreCount)) * Math.PI * 2
            property real animatedBaseAngle: myBaseAngle
            Behavior on animatedBaseAngle { enabled: window.visible; NumberAnimation { duration: 1000; easing.type: Easing.InOutExpo } }

            property real coreOrbitAngle: (visible && multiShift > 0.001) ? (window.globalOrbitAngle * 1.5 + animatedBaseAngle) : animatedBaseAngle

            property real myOrbitRadiusX: window.s(150) + (window.activeCoreCount > 2 ? window.s(15) : 0)
            property real myOrbitRadiusY: window.s(90) + (window.activeCoreCount > 2 ? window.s(12) : 0)

            x: (window.activeMode === "eth" || multiShift <= 0.001 || !visible) ? (orbitContainer.width / 2 - width / 2) : ((orbitContainer.width / 2 - width / 2) + (Math.cos(coreOrbitAngle) * myOrbitRadiusX * multiShift * activeTransition))
            y: (window.activeMode === "eth" || multiShift <= 0.001 || !visible) ? (orbitContainer.height / 2 - height / 2) : ((orbitContainer.height / 2 - height / 2) + (Math.sin(coreOrbitAngle) * myOrbitRadiusY * multiShift * activeTransition))

            opacity: activeTransition * window.easeOut(window.animWin(window.introState, coreIntroStart, coreIntroStart + 0.22))
            scale: coreContainer.bumpScale * (0.8 + 0.2 * activeTransition) * coreIntroProg
            visible: opacity > 0.01

            property string myId: myDevice ? (window.activeMode === "wifi" ? (myDevice.id || myDevice.ssid || "") : (window.activeMode === "eth" ? (myDevice.id || "") : (myDevice.mac || ""))) : "unknown"
            property bool isMyDisconnecting: !!window.disconnectingDevices[myId]

            property bool showNoExternalWifi: isPrimary && window.currentPower && window.activeMode === "wifi" && window.wifiAdapterView === "external" && !window.hasExternalWifi && window.pendingWifiId === ""
            property bool showScanning: isPrimary && window.currentPower && !window.currentConn && window.pendingWifiId === "" && window.activeMode !== "eth" && !showNoExternalWifi
            property bool showConnected: window.currentConn && hasDevice && window.pendingWifiId === ""
            property bool showPassword: isPrimary && window.pendingWifiId !== "" && window.activeMode === "wifi"
            property bool showEthDisconnected: isPrimary && window.currentPower && !window.currentConn && window.activeMode === "eth"

            Loader {
                id: coreBodyLoader
                anchors.fill: parent
                active: coreContainer.visible
                sourceComponent: coreBodyComp
            }

            Component {
                id: coreBodyComp

                Item {
                    anchors.fill: parent

                    Loader {
                        anchors.fill: centralCore
                        z: -1
                        active: !ThemeBackend.liquidGlass && window.visible
                        sourceComponent: Component {
                            MultiEffect {
                                source: centralCore
                                anchors.fill: parent
                                shadowEnabled: window.visible && window.currentPower
                                shadowColor: "#000000"
                                shadowOpacity: window.currentPower ? 0.5 : 0.0
                                shadowBlur: 1.2
                                shadowVerticalOffset: window.s(5)
                                Behavior on shadowOpacity { enabled: window.visible; NumberAnimation { duration: 600 } }
                            }
                        }
                    }

                    Rectangle {
                        id: centralCore
                        anchors.fill: parent
                        radius: width / 2

                        property real disconnectFill: 0.0
                        property bool disconnectTriggered: false
                        property real flashOpacity: 0.0
                        property bool isDangerState: coreMa.containsMouse || disconnectFill > 0 || coreContainer.isMyDisconnecting
                        property real wavePhase: 0.0
                        readonly property real waveAmp: (disconnectFill > 0.001 && disconnectFill < 0.99) ? (window.s(10) * Math.sin(disconnectFill * Math.PI)) : 0

                        NumberAnimation on wavePhase {
                            running: window.visible && centralCore.disconnectFill > 0.0 && centralCore.disconnectFill < 1.0
                            loops: Animation.Infinite
                            from: 0; to: Math.PI * 2; duration: 800
                        }

                        color: "transparent"
                        gradient: coreGlass.active ? null : legacyGradient

                        readonly property Gradient legacyGradient: Gradient {
                            orientation: Gradient.Vertical
                            GradientStop {
                                position: 0.0
                                color: {
                                    if (!window.currentPower) return ThemeBackend.mantle;
                                    if (coreContainer.isMyDisconnecting) return ThemeBackend.surface0;
                                    if (centralCore.isDangerState && window.currentConn && !coreContainer.showPassword) return Qt.tint(Qt.lighter(window.activeColor, 1.15), Qt.rgba(ThemeBackend.red.r, ThemeBackend.red.g, ThemeBackend.red.b, 0.75));
                                    return window.currentConn || coreContainer.showPassword ? Qt.lighter(window.activeColor, 1.15) : ThemeBackend.surface0;
                                }
                                Behavior on color { enabled: window.visible; ColorAnimation { duration: 250 } }
                            }
                            GradientStop {
                                position: 1.0
                                color: {
                                    if (!window.currentPower) return ThemeBackend.crust;
                                    if (coreContainer.isMyDisconnecting) return ThemeBackend.base;
                                    if (centralCore.isDangerState && window.currentConn && !coreContainer.showPassword) return Qt.tint(window.activeColor, Qt.rgba(ThemeBackend.red.r, ThemeBackend.red.g, ThemeBackend.red.b, 0.75));
                                    return window.currentConn || coreContainer.showPassword ? window.activeColor : ThemeBackend.base;
                                }
                                Behavior on color { enabled: window.visible; ColorAnimation { duration: 250 } }
                            }
                        }

                        border.color: {
                            if (!window.currentPower) return ThemeBackend.crust;
                            if (coreContainer.isMyDisconnecting) return ThemeBackend.surface0;
                            if (centralCore.isDangerState && window.currentConn && !coreContainer.showPassword) return Qt.tint(Qt.lighter(window.activeColor, 1.1), Qt.rgba(ThemeBackend.red.r, ThemeBackend.red.g, ThemeBackend.red.b, 0.45));
                            return window.currentConn || coreContainer.showPassword ? Qt.lighter(window.activeColor, 1.1) : ThemeBackend.surface1;
                        }
                        border.width: ThemeBackend.liquidGlass ? 0 : window.s(2)
                        Behavior on border.color { enabled: window.visible; ColorAnimation { duration: 250 } }

                        GlassFill {
                            id: coreGlass
                            anchors.fill: parent
                            radius: parent.radius
                            tintColor: ThemeBackend.surface0
                            tintAmount: 0.3
                            shadow: 1
                            press: centralCore.disconnectFill > 0 ? 0.6 + 0.4 * centralCore.disconnectFill : (coreMa.containsMouse ? 0.25 : 0)
                            pulse: Math.min(1, centralCore.flashOpacity * 2.5)
                            Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                            Behavior on tintAmount { NumberAnimation { duration: 250 } }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: "#ffffff"
                            visible: !coreGlass.active && centralCore.flashOpacity > 0.001
                            opacity: centralCore.flashOpacity
                        }

                        NumberAnimation {
                            id: coreFlashAnim
                            target: centralCore
                            property: "flashOpacity"
                            to: 0
                            duration: 500
                            easing.type: Easing.OutExpo
                        }

                        Loader {
                            anchors.fill: parent
                            active: window.visible && !coreGlass.active && centralCore.disconnectFill > 0.001
                            sourceComponent: Component {
                                FluidWave {
                                    anchors.fill: parent
                                    opacity: 0.95
                                    radius: width / 2
                                    fillLevel: centralCore.disconnectFill
                                    waveAmp: centralCore.waveAmp
                                    phase: centralCore.wavePhase
                                    vertical: 1.0
                                    color1: ThemeBackend.surface2
                                    color2: ThemeBackend.crust
                                }
                            }
                        }

                        Loader {
                            anchors.fill: parent
                            active: coreGlass.active && centralCore.disconnectFill > 0.001
                            sourceComponent: Component {
                                Item {
                                    anchors.fill: parent
                                    LiquidFill {
                                        anchors.centerIn: parent
                                        width: parent.height
                                        height: parent.width
                                        rotation: -90
                                        radius: width / 2
                                        fillLevel: centralCore.disconnectFill
                                        waveAmp: centralCore.waveAmp
                                        phase: centralCore.wavePhase
                                        color1: Qt.lighter(ThemeBackend.surface2, 1.1)
                                        color2: ThemeBackend.surface2
                                        bodyAlpha: 0.4
                                        property real lift: (centralCore.disconnectFill > 0.001 && centralCore.disconnectFill < 0.999) ? 1.0 : 0.0
                                        Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                                        scale: 1.0 + 0.07 * lift
                                    }
                                }
                            }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width + window.s(30)
                            height: width
                            radius: width / 2
                            color: centralCore.isDangerState && window.currentConn && !coreContainer.showPassword ? ThemeBackend.red : window.activeColor
                            opacity: coreGlass.active ? 0.0 : ((window.currentConn || coreContainer.showPassword) && !coreContainer.isMyDisconnecting ? (centralCore.isDangerState && !coreContainer.showPassword ? 0.45 : 0.15) : 0.0)
                            visible: !coreGlass.active && opacity > 0.001
                            scale: visible ? window.haloBreathScale : 1.0
                            z: -1
                            Behavior on color { enabled: window.visible; ColorAnimation { duration: 250 } }
                            Behavior on opacity { enabled: window.visible; NumberAnimation { duration: 250 } }
                        }

                        Item {
                            id: scanHost
                            anchors.fill: parent
                            opacity: coreContainer.showScanning ? 1.0 : 0.0
                            visible: opacity > 0.01
                            Behavior on opacity { enabled: window.visible; NumberAnimation { duration: 400 } }

                            Loader {
                                anchors.fill: parent
                                active: scanHost.visible
                                sourceComponent: Component {
                                    Item {
                                        anchors.fill: parent
                                        Repeater {
                                            model: 3
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: parent.width * 0.4; height: width; radius: width / 2
                                                color: "transparent"
                                                border.color: window.activeColor; border.width: window.s(2)
                                                SequentialAnimation on scale {
                                                    running: window.visible && coreContainer.showScanning; loops: Animation.Infinite
                                                    PauseAnimation { duration: index * 400 }
                                                    NumberAnimation { from: 1.0; to: 2.5; duration: 2000; easing.type: Easing.OutSine }
                                                }
                                                SequentialAnimation on opacity {
                                                    running: window.visible && coreContainer.showScanning; loops: Animation.Infinite
                                                    PauseAnimation { duration: index * 400 }
                                                    NumberAnimation { from: 0.8; to: 0.0; duration: 2000; easing.type: Easing.OutSine }
                                                }
                                            }
                                        }
                                        Text {
                                            anchors.centerIn: parent
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: window.s(40) - (window.s(12) * coreContainer.multiShift)
                                            color: window.activeColor
                                            text: window.activeMode === "wifi" ? "󰤨" : (window.activeMode === "eth" ? "󰈀" : "󰂯")
                                            SequentialAnimation on opacity {
                                                running: window.visible && coreContainer.showScanning; loops: Animation.Infinite
                                                NumberAnimation { to: 0.5; duration: 1000; easing.type: Easing.InOutSine }
                                                NumberAnimation { to: 1.0; duration: 1000; easing.type: Easing.InOutSine }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Loader {
                            anchors.centerIn: parent
                            active: coreContainer.showEthDisconnected
                            sourceComponent: Component {
                                ColumnLayout {
                                    spacing: window.s(8)
                                    Text { Layout.alignment: Qt.AlignHCenter; font.family: ThemeBackend.fontFamily; font.pixelSize: window.s(40); color: ThemeBackend.overlay0; text: "󰈂" }
                                    Text { Layout.alignment: Qt.AlignHCenter; font.family: ThemeBackend.fontFamily; font.weight: Font.Bold; font.pixelSize: window.s(13); color: ThemeBackend.overlay0; text: window.currentPowerPending ? (window.expectedEthPower === "on" ? (I18n.t("network.status.powering_on") || "Powering on...") : (I18n.t("network.status.powering_off") || "Powering off...")) : (I18n.t("network.status.disconnected") || "Disconnected") }
                                }
                            }
                        }

                        Loader {
                            anchors.centerIn: parent
                            active: coreContainer.showNoExternalWifi
                            sourceComponent: Component {
                                ColumnLayout {
                                    spacing: window.s(6)
                                    Text { Layout.alignment: Qt.AlignHCenter; font.family: ThemeBackend.fontFamily; font.pixelSize: window.s(36); color: ThemeBackend.overlay0; text: "󰕓" }
                                    Text { Layout.alignment: Qt.AlignHCenter; font.family: ThemeBackend.fontFamily; font.weight: Font.Bold; font.pixelSize: window.s(12); color: ThemeBackend.overlay0; text: "No External Wi-Fi" }
                                    Text { Layout.alignment: Qt.AlignHCenter; font.family: ThemeBackend.fontFamily; font.pixelSize: window.s(10); color: ThemeBackend.subtext0; text: "Plug in USB adapter" }
                                }
                            }
                        }

                        Item {
                            id: pwdLayer
                            anchors.fill: parent
                            opacity: coreContainer.showPassword ? 1.0 : 0.0
                            visible: opacity > 0.01
                            scale: coreContainer.showPassword ? 1.0 : 0.8
                            Behavior on scale { enabled: window.visible; NumberAnimation { duration: 400; easing.type: Easing.OutBack; easing.overshoot: 1.5 } }
                            Behavior on opacity { enabled: window.visible; NumberAnimation { duration: 250; easing.type: Easing.OutSine } }

                            Loader {
                                anchors.fill: parent
                                active: pwdLayer.visible
                                sourceComponent: Component {
                                    Item {
                                        anchors.fill: parent

                                        ColumnLayout {
                                            anchors.centerIn: parent
                                            spacing: window.s(6)

                                            Text { Layout.alignment: Qt.AlignHCenter; font.family: ThemeBackend.fontFamily; font.pixelSize: window.s(28); color: coreGlass.active ? ThemeBackend.text : ThemeBackend.crust; text: "󰤨" }

                                            Text {
                                                Layout.alignment: Qt.AlignHCenter; Layout.maximumWidth: pwdLayer.width - window.s(30)
                                                font.family: ThemeBackend.fontFamily; font.weight: Font.Bold; font.pixelSize: window.s(12)
                                                color: coreGlass.active ? ThemeBackend.text : ThemeBackend.crust; text: window.pendingWifiSsid; elide: Text.ElideRight
                                            }

                                            Rectangle {
                                                Layout.alignment: Qt.AlignHCenter
                                                Layout.preferredWidth: pwdLayer.width - window.s(30); height: window.s(32)
                                                radius: ThemeBackend.borderRadius
                                                color: ThemeBackend.surface0
                                                border.color: wifiPasswordField.activeFocus ? (coreGlass.active ? ThemeBackend.text : ThemeBackend.crust) : "transparent"
                                                border.width: 1
                                                Behavior on border.color { enabled: window.visible; ColorAnimation { duration: 250 } }

                                                TextInput {
                                                    id: wifiPasswordField
                                                    anchors.fill: parent
                                                    anchors.leftMargin: window.s(12); anchors.rightMargin: window.s(12)
                                                    verticalAlignment: TextInput.AlignVCenter
                                                    font.family: ThemeBackend.fontFamily; font.pixelSize: window.s(12); color: ThemeBackend.text
                                                    echoMode: TextInput.Password; clip: true
                                                    onAccepted: {
                                                        if (text.trim() !== "") {
                                                            window.connectDevice(window.activeMode, window.pendingWifiId, window.pendingWifiSsid, text, window.pendingWifiIface);
                                                            window.pendingWifiId = ""; window.pendingWifiSsid = ""; window.pendingWifiIface = ""; text = "";
                                                            window.forceActiveFocus();
                                                        }
                                                    }
                                                    Keys.onEscapePressed: { window.pendingWifiId = ""; window.pendingWifiSsid = ""; window.pendingWifiIface = ""; text = ""; window.forceActiveFocus(); }
                                                }
                                            }
                                        }

                                        Timer {
                                            id: deferFocusTimer
                                            interval: 50
                                            onTriggered: {
                                                if (coreContainer.showPassword) wifiPasswordField.forceActiveFocus();
                                            }
                                        }

                                        Component.onCompleted: {
                                            if (coreContainer.showPassword) {
                                                wifiPasswordField.text = "";
                                                deferFocusTimer.start();
                                            }
                                        }

                                        Connections {
                                            target: coreContainer
                                            function onShowPasswordChanged() {
                                                if (coreContainer.showPassword) {
                                                    wifiPasswordField.text = "";
                                                    deferFocusTimer.restart();
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Item {
                            id: showConnectedItem
                            anchors.fill: parent
                            opacity: coreContainer.showConnected ? 1.0 : 0.0
                            visible: opacity > 0.01
                            scale: coreContainer.showConnected ? 1.0 : 0.95
                            Behavior on scale { enabled: window.visible; NumberAnimation { duration: 400; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
                            Behavior on opacity { enabled: window.visible; NumberAnimation { duration: 250; easing.type: Easing.OutSine } }

                            Loader {
                                anchors.fill: parent
                                active: showConnectedItem.visible
                                sourceComponent: Component {
                                    Item {
                                        anchors.fill: parent

                                        ColumnLayout {
                                            id: baseCoreText
                                            anchors.centerIn: parent
                                            spacing: window.s(3)

                                            Text {
                                                id: coreIconText
                                                Layout.alignment: Qt.AlignHCenter
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: window.s(40) - (window.s(12) * coreContainer.multiShift)
                                                color: coreContainer.isMyDisconnecting ? ThemeBackend.overlay1 : (coreGlass.active ? ThemeBackend.text : ThemeBackend.crust)
                                                text: coreContainer.isMyDisconnecting ? "" : (coreMa.containsMouse ? (window.activeMode === "wifi" ? "󰖪" : (window.activeMode === "eth" ? "󰈂" : "󰂲")) : (coreContainer.myDevice ? (coreContainer.myDevice.icon || (window.activeMode === "wifi" ? "󰤨" : (window.activeMode === "eth" ? "󰈀" : "󰂯"))) : ""))
                                                Behavior on color { enabled: window.visible; ColorAnimation { duration: 250 } }
                                            }
                                            Loader {
                                                Layout.alignment: Qt.AlignHCenter
                                                active: coreContainer.isMyDisconnecting
                                                visible: active
                                                sourceComponent: Component {
                                                    LoadingDots { dotCol: ThemeBackend.overlay1 }
                                                }
                                            }
                                            Text {
                                                id: coreNameText
                                                Layout.alignment: Qt.AlignHCenter
                                                Layout.maximumWidth: window.s(130) - (window.s(40) * coreContainer.multiShift)
                                                horizontalAlignment: Text.AlignHCenter
                                                font.family: ThemeBackend.fontFamily; font.weight: Font.Black
                                                font.pixelSize: window.s(14) - (window.s(3) * coreContainer.multiShift)
                                                color: coreContainer.isMyDisconnecting ? ThemeBackend.overlay1 : (coreGlass.active ? ThemeBackend.text : ThemeBackend.crust)
                                                text: coreContainer.myDevice ? (window.activeMode === "wifi" ? (coreContainer.myDevice.ssid || "") : (coreContainer.myDevice.name || "")) : ""
                                                elide: Text.ElideRight
                                                Behavior on color { enabled: window.visible; ColorAnimation { duration: 250 } }
                                            }
                                            Text {
                                                id: coreStatusText
                                                Layout.alignment: Qt.AlignHCenter
                                                Layout.maximumWidth: window.s(130) - (window.s(36) * coreContainer.multiShift)
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                                font.family: ThemeBackend.fontFamily; font.weight: Font.Bold; font.pixelSize: window.s(10)
                                                color: coreContainer.isMyDisconnecting ? ThemeBackend.overlay1 : (coreGlass.active ? Qt.alpha(ThemeBackend.text, coreMa.containsMouse ? 1.0 : 0.7) : (coreMa.containsMouse ? ThemeBackend.crust : "#99000000"))
                                                text: coreContainer.isMyDisconnecting ? (I18n.t("network.status.disconnecting") || "Disconnecting...") : (centralCore.disconnectFill > 0.01 ? (I18n.t("network.status.hold") || "Hold to Disconnect") : (window.activeMode === "wifi" && coreContainer.myDevice && coreContainer.myDevice.adapterLabel ? coreContainer.myDevice.adapterLabel : (I18n.t("network.status.connected") || "Connected")))
                                                Behavior on color { enabled: window.visible; ColorAnimation { duration: 250 } }
                                            }
                                        }

                                        Loader {
                                            anchors.fill: parent
                                            active: centralCore.disconnectFill > 0.001
                                            sourceComponent: Component {
                                                WaveClip {
                                                    id: waveClipItem
                                                    anchors.fill: parent
                                                    radius: width / 2
                                                    fillLevel: centralCore.disconnectFill
                                                    waveAmp: centralCore.waveAmp
                                                    phase: centralCore.wavePhase
                                                    vertical: true

                                                    ColumnLayout {
                                                        spacing: window.s(3)
                                                        x: waveClipItem.width / 2 - width / 2
                                                        y: (centralCore.height / 2) - (height / 2)

                                                        Text {
                                                            Layout.alignment: Qt.AlignHCenter
                                                            font.family: ThemeBackend.fontFamily
                                                            font.pixelSize: window.s(40) - (window.s(12) * coreContainer.multiShift)
                                                            color: ThemeBackend.text
                                                            text: coreContainer.isMyDisconnecting ? "" : (coreMa.containsMouse ? (window.activeMode === "wifi" ? "󰖪" : (window.activeMode === "eth" ? "󰈂" : "󰂲")) : (coreContainer.myDevice ? (coreContainer.myDevice.icon || (window.activeMode === "wifi" ? "󰤨" : (window.activeMode === "eth" ? "󰈀" : "󰂯"))) : ""))
                                                        }
                                                        Loader {
                                                            Layout.alignment: Qt.AlignHCenter
                                                            active: coreContainer.isMyDisconnecting
                                                            visible: active
                                                            sourceComponent: Component {
                                                                LoadingDots { dotCol: ThemeBackend.text }
                                                            }
                                                        }
                                                        Text {
                                                            Layout.alignment: Qt.AlignHCenter
                                                            Layout.maximumWidth: window.s(130) - (window.s(40) * coreContainer.multiShift)
                                                            horizontalAlignment: Text.AlignHCenter
                                                            font.family: ThemeBackend.fontFamily; font.weight: Font.Black
                                                            font.pixelSize: window.s(14) - (window.s(3) * coreContainer.multiShift)
                                                            color: ThemeBackend.text
                                                            text: coreContainer.myDevice ? (window.activeMode === "wifi" ? (coreContainer.myDevice.ssid || "") : (coreContainer.myDevice.name || "")) : ""
                                                            elide: Text.ElideRight
                                                        }
                                                        Text {
                                                            Layout.alignment: Qt.AlignHCenter
                                                            Layout.maximumWidth: window.s(130) - (window.s(36) * coreContainer.multiShift)
                                                            horizontalAlignment: Text.AlignHCenter
                                                            elide: Text.ElideRight
                                                            font.family: ThemeBackend.fontFamily; font.weight: Font.Bold; font.pixelSize: window.s(10)
                                                            color: ThemeBackend.text
                                                            text: coreContainer.isMyDisconnecting ? (I18n.t("network.status.disconnecting") || "Disconnecting...") : (centralCore.disconnectFill > 0.01 ? (I18n.t("network.status.hold") || "Hold to Disconnect") : (window.activeMode === "wifi" && coreContainer.myDevice && coreContainer.myDevice.adapterLabel ? coreContainer.myDevice.adapterLabel : (I18n.t("network.status.connected") || "Connected")))
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: coreMa
                            anchors.fill: parent
                            enabled: window.visible
                            hoverEnabled: window.visible
                            cursorShape: window.currentConn && !coreContainer.isMyDisconnecting && !coreContainer.showPassword ? Qt.PointingHandCursor : Qt.ArrowCursor

                            onEntered: {
                                if (window.currentConn && !coreContainer.showPassword) {
                                    window.disconnectHoverCount++;
                                }
                            }
                            onExited: {
                                if (window.currentConn && !coreContainer.showPassword) {
                                    window.disconnectHoverCount = Math.max(0, window.disconnectHoverCount - 1);
                                }
                            }

                            onPressed: {
                                if (window.currentConn && !coreContainer.isMyDisconnecting && !centralCore.disconnectTriggered && !coreContainer.showPassword) {
                                    coreDrainAnim.stop();
                                    coreFillAnim.start();
                                }
                            }
                            onReleased: {
                                if (!centralCore.disconnectTriggered && !coreContainer.isMyDisconnecting && !coreContainer.showPassword) {
                                    coreFillAnim.stop();
                                    coreDrainAnim.start();
                                }
                            }
                        }

                        NumberAnimation {
                            id: coreFillAnim
                            target: centralCore
                            property: "disconnectFill"
                            to: 1.0
                            duration: 800 * (1.0 - centralCore.disconnectFill)
                            easing.type: Easing.InSine
                            onFinished: {
                                if (!coreMa.pressed) {
                                    centralCore.disconnectFill = 0.0;
                                    return;
                                }

                                centralCore.disconnectTriggered = true;
                                centralCore.flashOpacity = 0.6;
                                coreFlashAnim.start();
                                coreBumpAnim.start();

                                Sounds.playSfx("network/disconnect.wav");

                                let dd = window.disconnectingDevices;
                                dd[coreContainer.myId] = true;
                                window.disconnectingDevices = Object.assign({}, dd);
                                window.busyTimeoutTimer.restart();

                                if (window.activeMode === "bt") {
                                    let devList = window.getBtDevicesList();
                                    let devToDisconnect = null;
                                    for (let i = 0; i < devList.length; i++) {
                                        if (devList[i] && devList[i].address === coreContainer.myId) { devToDisconnect = devList[i]; break; }
                                    }
                                    if (devToDisconnect) devToDisconnect.disconnect();
                                } else if (window.activeMode === "eth") {
                                    if (window.ethDevice) window.ethDevice.disconnect();
                                } else if (window.activeMode === "wifi") {
                                    window.disconnectWifiDevice(coreContainer.myDevice ? (coreContainer.myDevice.ifaceName || "") : "");
                                }

                                centralCore.disconnectFill = 0.0;
                                centralCore.disconnectTriggered = false;
                            }
                        }

                        NumberAnimation {
                            id: coreDrainAnim
                            target: centralCore
                            property: "disconnectFill"
                            to: 0.0
                            duration: 1500 * centralCore.disconnectFill
                            easing.type: Easing.OutQuad
                        }

                        Loader {
                            z: 5
                            anchors.fill: parent
                            active: Festive.decorations
                            sourceComponent: Component {
                                NetworkCoreChristmasDecor {
                                    window: orbitContainer.window
                                    isPrimary: coreContainer.isPrimary
                                    showConnected: coreContainer.showConnected
                                    showScanning: coreContainer.showScanning
                                    isDangerState: centralCore.isDangerState
                                    isMyDisconnecting: coreContainer.isMyDisconnecting
                                    disconnectFill: centralCore.disconnectFill
                                    coreIndex: index
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
