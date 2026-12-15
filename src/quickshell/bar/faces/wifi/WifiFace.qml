import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Networking
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarPillFaceBase {
    id: root

    readonly property color moduleAccent: themeAccent("wifi")

    property string wifiStyle: String(readSetting("wifiStyle", "wifi.style", "button"))
    property bool showIcon: Boolean(readSetting("wifiShowIcon", "wifi.showIcon", true))
    property bool showName: Boolean(readSetting("wifiShowName", "wifi.showName", true))

    pillStyle: wifiStyle
    pillSourceComponent: root.isVertical ? sideButtonComponent : topButtonComponent

    readonly property bool isDesktop: !SystemInfo.hasBatSupply
    property string ethStatus: "Ethernet"
    property string wifiStatus: isPreview ? "Enabled" : "Off"
    property string wifiIcon: isPreview ? "󰤨" : "󰤮"
    property string wifiSsid: isPreview ? "Home-WiFi" : ""
    property bool isWifiOn: isPreview ? true : Networking.wifiEnabled
    property bool showEthernet: !isPreview && (ethStatus === "Connected" || (isDesktop && !isWifiOn))
    readonly property var wifiPill: pillLoader.item

    property var ethDevice: null
    property var wifiDevice: null
    property var connectedNetwork: null
    property bool _updateQueued: false

    function scheduleUpdate() {
        if (root._updateQueued) return;
        root._updateQueued = true;
        Qt.callLater(root._flushUpdate);
    }

    function _flushUpdate() {
        root._updateQueued = false;
        root.updateNetworkData();
    }

    Component.onCompleted: {
        findDevices();
        updateNetworkData();
    }

    Connections {
        target: module || null
        function onModuleActiveChanged() {
            if (!module || module.moduleActive) {
                root.findDevices();
                root.updateNetworkData();
            }
        }
    }

    function isEthDevice(dev) {
        return !!dev && dev.type === DeviceType.Wired;
    }

    function isWifiDevice(dev) {
        return !!dev && dev.type === DeviceType.Wifi;
    }

    function findDevices() {
        if (!Networking || !Networking.devices) return;
        let devs = Networking.devices.values || Networking.devices;
        let count = devs.length !== undefined ? devs.length : (devs.count !== undefined ? devs.count : 0);
        let bestEth = null;
        let bestRank = -1;
        let wifi = null;
        for (let i = 0; i < count; i++) {
            let d = devs[i] !== undefined ? devs[i] : (devs.get ? devs.get(i) : null);
            if (!d) continue;
            if (isEthDevice(d)) {
                let rank = d.connected ? 2 : (d.hasLink ? 1 : 0);
                if (rank > bestRank) {
                    bestEth = d;
                    bestRank = rank;
                }
            } else if (!wifi && isWifiDevice(d)) {
                wifi = d;
            }
        }
        if (root.wifiDevice !== wifi) root.wifiDevice = wifi;
        if (root.ethDevice !== bestEth) root.ethDevice = bestEth;
    }

    function getWifiNetworksList() {
        if (!wifiDevice || !wifiDevice.networks) return [];
        let nets = wifiDevice.networks.values || wifiDevice.networks;
        let list = [];
        let count = nets.length !== undefined ? nets.length : (nets.count !== undefined ? nets.count : 0);
        for (let i = 0; i < count; i++) {
            let n = nets[i] !== undefined ? nets[i] : (nets.get ? nets.get(i) : null);
            if (n) list.push(n);
        }
        return list;
    }

    function updateNetworkData() {
        findDevices();

        let isWifiEnabled = Networking.wifiEnabled;
        wifiStatus = isWifiEnabled ? "Enabled" : "Off";

        if (ethDevice) {
            if (ethDevice.connected) {
                ethStatus = "Connected";
            } else if (ethDevice.hasLink) {
                ethStatus = "Disconnected";
            } else {
                ethStatus = "Ethernet";
            }
        } else {
            ethStatus = "Ethernet";
        }

        if (!isWifiEnabled) {
            if (root.connectedNetwork !== null) root.connectedNetwork = null;
            wifiSsid = "";
            wifiIcon = "󰤮";
            return;
        }

        let connectedNet = null;
        let netList = getWifiNetworksList();
        for (let i = 0; i < netList.length; i++) {
            let n = netList[i];
            if (n && n.connected) {
                connectedNet = n;
                break;
            }
        }
        if (root.connectedNetwork !== connectedNet) root.connectedNetwork = connectedNet;

        if (connectedNet) {
            wifiSsid = connectedNet.name || connectedNet.ssid || "";
            let sig = connectedNet.signalStrength !== undefined ? Math.round(connectedNet.signalStrength * (connectedNet.signalStrength <= 1 ? 100 : 1)) : 100;
            if (sig >= 80) wifiIcon = "󰤨";
            else if (sig >= 60) wifiIcon = "󰤥";
            else if (sig >= 40) wifiIcon = "󰤢";
            else if (sig >= 20) wifiIcon = "󰤟";
            else wifiIcon = "󰤯";
        } else {
            wifiSsid = "";
            wifiIcon = "󰤯";
        }
    }

    Item {
        visible: false

        Connections {
            target: Networking
            ignoreUnknownSignals: true
            function onWifiEnabledChanged() { root.scheduleUpdate(); }
            function onDevicesChanged() {
                root.findDevices();
                root.scheduleUpdate();
            }
        }

        Connections {
            target: Networking.devices || null
            ignoreUnknownSignals: true
            function onObjectInsertedPost(object, index) {
                root.findDevices();
                root.scheduleUpdate();
            }
            function onObjectRemovedPost(object, index) {
                root.findDevices();
                root.scheduleUpdate();
            }
            function onCountChanged() {
                root.findDevices();
                root.scheduleUpdate();
            }
        }

        Connections {
            target: root.ethDevice || null
            ignoreUnknownSignals: true
            function onConnectedChanged() { root.scheduleUpdate(); }
            function onStateChanged() { root.scheduleUpdate(); }
            function onHasLinkChanged() { root.scheduleUpdate(); }
        }

        Connections {
            target: root.wifiDevice || null
            ignoreUnknownSignals: true
            function onConnectedChanged() { root.scheduleUpdate(); }
            function onStateChanged() { root.scheduleUpdate(); }
            function onNetworksChanged() { root.scheduleUpdate(); }
        }

        Connections {
            target: (root.wifiDevice && root.wifiDevice.networks) ? root.wifiDevice.networks : null
            ignoreUnknownSignals: true
            function onObjectInsertedPost(object, index) { root.scheduleUpdate(); }
            function onObjectRemovedPost(object, index) { root.scheduleUpdate(); }
            function onCountChanged() { root.scheduleUpdate(); }
        }

        Connections {
            target: root.connectedNetwork || null
            ignoreUnknownSignals: true
            function onSignalStrengthChanged() { root.scheduleUpdate(); }
            function onNameChanged() { root.scheduleUpdate(); }
            function onSsidChanged() { root.scheduleUpdate(); }
        }

        Repeater {
            id: netDeviceRepeater
            model: Networking.devices
            Item {
                property var device: modelData
                Component.onCompleted: {
                    if (device && device.type === DeviceType.Wired) {
                        root.findDevices();
                    } else if (device && device.type === DeviceType.Wifi) {
                        root.wifiDevice = device;
                    }
                    root.scheduleUpdate();
                }
                Connections {
                    target: device || null
                    ignoreUnknownSignals: true
                    function onStateChanged() { root.scheduleUpdate(); }
                    function onConnectedChanged() { root.scheduleUpdate(); }
                    function onHasLinkChanged() { root.scheduleUpdate(); }
                }
            }
        }

        Repeater {
            id: wifiNetworkRepeater
            model: root.wifiDevice ? root.wifiDevice.networks : null
            Item {
                property var network: modelData
                Component.onCompleted: root.scheduleUpdate()
                Connections {
                    target: network || null
                    ignoreUnknownSignals: true
                    function onStateChanged() { root.scheduleUpdate(); }
                    function onConnectedChanged() { root.scheduleUpdate(); }
                }
            }
        }
    }

    property string effectiveIcon: root.showEthernet ? "󰈀" : root.wifiIcon
    property string effectiveName: root.showEthernet ? root.ethStatus : ((root.isWifiOn ? (root.wifiSsid !== "" ? root.wifiSsid : "On") : "Off"))
    readonly property bool isActive: root.showEthernet ? (root.ethStatus === "Connected") : root.isWifiOn

    onTextClicked: root.togglePanel("network", "wifi")

    Item {
        visible: root.showIcon
        width: root.isVertical ? textIcon.implicitWidth : s(root.isCompact ? 18 : 20)
        height: root.isVertical ? textIcon.implicitHeight : width

        Text {
            id: textIcon
            anchors.centerIn: parent
            text: root.effectiveIcon
            font.family: ThemeBackend.iconFont
            font.pixelSize: s(root.isCompact ? 14 : 15)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: root.textMouseArea.containsMouse ? Qt.lighter(root.moduleAccent, 1.15) : (root.isActive ? root.moduleAccent : ThemeBackend.subtext0)
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }

    Text {
        visible: root.showName
        text: root.isVertical ? (root.effectiveName.length > 6 ? (root.effectiveName.substring(0, 5) + "…") : root.effectiveName) : root.effectiveName
        font.family: ThemeBackend.fontFamily
        font.pixelSize: root.isVertical ? s(root.isCompact ? 9 : 10) : s(root.isCompact ? 11 : 12)
        font.bold: true
        color: root.textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    Component {
        id: topButtonComponent

        ClickButton {
            id: wifiPill
            property bool initAnimTrigger: root.showLayout
            property bool isActive: root.isActive
            glassFlat: true

            height: s(root.isCompact ? 28 : 30)
            maxWidth: s(root.isCompact ? 156 : 160)
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
            horizontalPadding: s(root.isCompact ? 10 : 12)
            buttonIcon: root.showIcon ? root.effectiveIcon : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            buttonText: root.showName ? root.effectiveName : ""
            textFontSize: s(root.isCompact ? 11 : 12)
            textFontWeight: ThemeBackend.liquidGlass ? Font.DemiBold : -1
            accentColor: ThemeBackend.liquidGlass && !root.isChristmasStyle
                ? ThemeBackend.surface0
                : root.festiveFill(isActive ? (root.isCompact ? Qt.lighter(root.moduleAccent, 1.08) : root.moduleAccent) : (root.isCompact ? Qt.lighter(ThemeBackend.surface0, 1.18) : ThemeBackend.surface0), isActive)
            textColor: ThemeBackend.liquidGlass
                ? (isActive ? ThemeBackend.text : Qt.alpha(ThemeBackend.text, 0.65))
                : (isActive ? ThemeBackend.base : (root.isCompact ? Qt.lighter(ThemeBackend.text, 1.05) : ThemeBackend.text))

            property real targetWidth: (root.showIcon || root.showName) ? implicitWidth : 0
            width: targetWidth
            Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate { y: wifiPill.initAnimTrigger ? 0 : s(15); Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } } }
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            onClicked: root.togglePanel("network", "wifi")

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: wifiPill.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: wifiPill.isHoveredOrHighlighted
                    active: wifiPill.isActive
                    running: root.isFaceVisible && root.barShown
                    mirrored: I18n.rtl
                    seed: 11
                    bulbColor: Festive.blue
                }
            }
        }
    }

    Component {
        id: sideButtonComponent

        ClickButton {
            id: wifiSide
            glassFlat: true
            width: s(root.isCompact ? 28 : 30)
            height: (root.showIcon || root.showName) ? s(root.isCompact ? 28 : 30) : 0
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
            horizontalPadding: 0
            buttonIcon: root.showIcon ? root.effectiveIcon : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            buttonText: (!root.showIcon && root.showName) ? (root.effectiveName.length > 3 ? root.effectiveName.substring(0, 3) : root.effectiveName) : ""
            textFontSize: s(root.isCompact ? 9 : 10)
            textFontWeight: ThemeBackend.liquidGlass ? Font.DemiBold : -1
            accentColor: ThemeBackend.liquidGlass && !root.isChristmasStyle
                ? ThemeBackend.surface0
                : root.festiveFill(root.isActive ? (root.isCompact ? Qt.lighter(root.moduleAccent, 1.08) : root.moduleAccent) : (root.isCompact ? Qt.lighter(ThemeBackend.surface0, 1.18) : ThemeBackend.surface0), root.isActive)
            textColor: ThemeBackend.liquidGlass
                ? (root.isActive ? ThemeBackend.text : Qt.alpha(ThemeBackend.text, 0.65))
                : (root.isActive ? ThemeBackend.base : (root.isCompact ? Qt.lighter(ThemeBackend.text, 1.05) : ThemeBackend.text))
            onClicked: root.togglePanel("network", "wifi")

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: wifiSide.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: wifiSide.isHoveredOrHighlighted
                    active: root.isActive
                    running: root.isFaceVisible && root.barShown
                    mirrored: I18n.rtl
                    seed: 11
                    bulbColor: Festive.blue
                }
            }
        }
    }
}
