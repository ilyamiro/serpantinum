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

HostedPanel {
    id: popupWindowRoot

    property bool _destroyed: false
    property bool _ethRebuildPending: false
    property bool _wifiRebuildPending: false

    function handleEscape() {
        if (popupWindowRoot.pendingWifiId !== "") {
            popupWindowRoot.pendingWifiId = "";
            popupWindowRoot.pendingWifiSsid = "";
            popupWindowRoot.pendingWifiIface = "";
            return true;
        }
        return false;
    }

    function animWin(t, a, b) {
        if (t <= a) return 0.0;
        if (t >= b) return 1.0;
        return (t - a) / (b - a);
    }

    function easeOut(t) {
        let c = Math.max(0.0, Math.min(1.0, t));
        return 1.0 - Math.pow(1.0 - c, 3);
    }

    function easeBack(t) {
        let c = Math.max(0.0, Math.min(1.0, t));
        return 1.0 + 2.7 * Math.pow(c - 1.0, 3) + 1.7 * Math.pow(c - 1.0, 2);
    }

    Timer {
        id: btRebuildDebounce
        interval: 150
        repeat: false
        onTriggered: popupWindowRoot.rebuildBtData(false)
    }

    function requestBtRebuild() {
        if (popupWindowRoot.visible) btRebuildDebounce.restart();
    }

    function getBtDevicesList() {
        let adapter = Bluetooth.defaultAdapter;
        if (!adapter || !adapter.devices) return [];
        let devs = adapter.devices.values || adapter.devices;
        let list = [];
        let count = devs.length !== undefined ? devs.length : (devs.count !== undefined ? devs.count : 0);
        for (let i = 0; i < count; i++) {
            let d = devs[i] !== undefined ? devs[i] : (devs.get ? devs.get(i) : null);
            if (d) list.push(d);
        }
        return list;
    }

    function isEthDevice(dev) {
        return !!dev && dev.type === DeviceType.Wired;
    }

    function isWifiDevice(dev) {
        return !!dev && dev.type === DeviceType.Wifi;
    }

    function getDeviceName(dev) {
        if (!dev) return "";
        return dev.name || dev.interfaceName || dev.interface || "";
    }

    function wifiKindFor(dev) {
        let iface = popupWindowRoot.getDeviceName(dev);
        if (iface !== "" && popupWindowRoot.wifiDeviceKinds[iface]) {
            return popupWindowRoot.wifiDeviceKinds[iface];
        }
        if (popupWindowRoot.wifiDevices.length > 0 && popupWindowRoot.wifiDevices[0] === dev) {
            return "system";
        }
        return "external";
    }

    function getSystemWifiDevice() {
        for (let i = 0; i < popupWindowRoot.wifiDevices.length; i++) {
            let d = popupWindowRoot.wifiDevices[i];
            if (d && popupWindowRoot.wifiKindFor(d) === "system") return d;
        }
        return popupWindowRoot.wifiDevices.length > 0 ? popupWindowRoot.wifiDevices[0] : null;
    }

    function getExternalWifiDevices() {
        let sysDev = popupWindowRoot.getSystemWifiDevice();
        let list = [];
        for (let i = 0; i < popupWindowRoot.wifiDevices.length; i++) {
            let d = popupWindowRoot.wifiDevices[i];
            if (d && d !== sysDev) list.push(d);
        }
        return list;
    }

    function getActiveWifiDevices() {
        if (popupWindowRoot.wifiAdapterView === "system") {
            let sysDev = popupWindowRoot.getSystemWifiDevice();
            return sysDev ? [sysDev] : [];
        }
        if (popupWindowRoot.wifiAdapterView === "external") {
            return popupWindowRoot.getExternalWifiDevices();
        }
        return popupWindowRoot.wifiDevices.slice();
    }

    function findWifiDeviceByName(ifaceName) {
        if (ifaceName && ifaceName !== "") {
            for (let i = 0; i < popupWindowRoot.wifiDevices.length; i++) {
                let d = popupWindowRoot.wifiDevices[i];
                if (d && popupWindowRoot.getDeviceName(d) === ifaceName) return d;
            }
        }
        let active = popupWindowRoot.getActiveWifiDevices();
        return active.length > 0 ? active[0] : popupWindowRoot.wifiDevice;
    }

    function disconnectWifiDevice(ifaceName) {
        let dev = popupWindowRoot.findWifiDeviceByName(ifaceName);
        if (dev) dev.disconnect();
    }

    function refreshWifiDeviceKinds() {
        if (!wifiKindDetector.running) wifiKindDetector.running = true;
    }

    function findDevices() {
        if (!Networking || !Networking.devices) return;
        let devs = Networking.devices.values || Networking.devices;
        let count = devs.length !== undefined ? devs.length : (devs.count !== undefined ? devs.count : 0);
        let foundEth = null;
        let foundWifis = [];
        for (let i = 0; i < count; i++) {
            let d = devs[i] !== undefined ? devs[i] : (devs.get ? devs.get(i) : null);
            if (!d) continue;
            if (!foundEth && popupWindowRoot.isEthDevice(d)) {
                foundEth = d;
            } else if (popupWindowRoot.isWifiDevice(d)) {
                foundWifis.push(d);
            }
        }
        popupWindowRoot.ethDevice = foundEth;
        popupWindowRoot.wifiDevices = foundWifis;
        let activeWifis = popupWindowRoot.getActiveWifiDevices();
        popupWindowRoot.wifiDevice = activeWifis.length > 0 ? activeWifis[0] : (foundWifis.length > 0 ? foundWifis[0] : null);
        if (foundWifis.length > 0) {
            popupWindowRoot.refreshWifiDeviceKinds();
            popupWindowRoot.startWifiScan();
        }
    }

    function gotoTab(tabName) {
        if (!tabName) return;
        let t = String(tabName).toLowerCase();
        if (t === "wifi" || t === "wlan") t = "wifi";
        else if (t === "bt" || t === "bluetooth") t = "bt";
        else if (t === "eth" || t === "ethernet" || t === "wired") t = "eth";
        if (t === "bt" && Bluetooth.defaultAdapter) {
            popupWindowRoot.btMissCount = 0;
            popupWindowRoot.btPresent = true;
        }
        let present = (t === "wifi" && popupWindowRoot.wifiPresent) ||
            (t === "bt" && popupWindowRoot.btPresent) ||
            (t === "eth" && popupWindowRoot.ethPresent);
        if (!present) return;
        popupWindowRoot.tabRequested = true;
        if (popupWindowRoot.activeMode === t) popupWindowRoot.writeModeFile(t);
        else popupWindowRoot.activeMode = t;
    }

    property real introState: 0.0
    Behavior on introState {
        enabled: popupWindowRoot.visible
        NumberAnimation { duration: 900; easing.type: Easing.Linear }
    }

    property int cardIntroDelay: 0
    property real exitOpacity: 1.0

    function startExit(onFinished) {
        introPlayTimer.stop();
        popupWindowRoot.exitCallback = onFinished;
        exitAnim.restart();
    }

    SequentialAnimation {
        id: exitAnim
        running: false
        NumberAnimation {
            target: popupWindowRoot
            property: "exitOpacity"
            to: 0.0
            duration: 85
            easing.type: Easing.OutQuad
        }
        ScriptAction {
            script: {
                popupWindowRoot.introState = 0.0;
                popupWindowRoot.exitOpacity = 1.0;
                popupWindowRoot.finishExit();
            }
        }
    }

    function resetAndPlayIntro() {
        exitAnim.stop();
        popupWindowRoot.exitOpacity = 1.0;
        popupWindowRoot.powerAnimAllowed = false;
        powerAnimBlocker.restart();
        popupWindowRoot.cardIntroDelay = 0;
        popupWindowRoot.introState = 0.0;
        introPlayTimer.restart();
    }

    Timer {
        id: introPlayTimer
        interval: 10
        repeat: false
        onTriggered: popupWindowRoot.introState = 1.0
    }

    onVisibleChanged: {
        if (visible) {
            modeFile.reload();
            popupWindowRoot.scheduleFocus();
            resetAndPlayIntro();
            popupWindowRoot.startBtScan();
            popupWindowRoot.startWifiScan();
            popupWindowRoot.findDevices();
            popupWindowRoot.rebuildEthData();
            popupWindowRoot.rebuildWifiData();
            popupWindowRoot.rebuildBtData(false);
            if (popupWindowRoot.activeMode === "bt" && popupWindowRoot.isBtConn && !btProfilePoller.running) btProfilePoller.running = true;
        } else {
            popupWindowRoot.tabRequested = false;
            exitAnim.stop();
            popupWindowRoot.exitOpacity = 1.0;
            popupWindowRoot.stopBtScan();
            popupWindowRoot.stopWifiScan();
            btProfilePoller.running = false;
            btConnectSimTimer.stop();
            btConnectDelayTimer.stop();
            btLinkDropTimer.stop();
            busyTimeout.stop();
            failClearTimer.stop();
            btRebuildDebounce.stop();
            powerMinSpinTimer.stop();
            introPlayTimer.stop();
            popupWindowRoot.stopFocusTimer();
            popupWindowRoot.pendingWifiId = "";
            popupWindowRoot.pendingWifiSsid = "";
            popupWindowRoot.pendingWifiIface = "";
            popupWindowRoot.pendingPairThenConnect = "";
            popupWindowRoot.connectAfterLinkDrop = "";
            popupWindowRoot.btOpsInFlight = ({});
            popupWindowRoot.busyTasks = ({});
            popupWindowRoot.disconnectingDevices = ({});
            popupWindowRoot.connectingId = "";
            popupWindowRoot.failedId = "";
            popupWindowRoot.hoveredCardCount = 0;
            popupWindowRoot.disconnectHoverCount = 0;
            popupWindowRoot.introState = 0.0;
            Qt.callLater(function() {
                if (!popupWindowRoot._destroyed && !popupWindowRoot.visible) gc();
            });
        }
    }

    Component.onDestruction: {
        popupWindowRoot._destroyed = true;
        popupWindowRoot.stopBtScan();
        popupWindowRoot.stopWifiScan();
    }

    property int disconnectHoverCount: 0
    readonly property bool isDisconnectHovered: disconnectHoverCount > 0

    Timer {
        id: btConnectSimTimer
        property string targetId: ""
        property int attemptId: 0
        interval: 10000
        onTriggered: {
            if (popupWindowRoot.activeConnectId !== attemptId) return;
            let bt = popupWindowRoot.busyTasks;
            if (bt[targetId]) {
                delete bt[targetId];
                popupWindowRoot.busyTasks = Object.assign({}, bt);
                popupWindowRoot.failedId = targetId;
                failClearTimer.restart();
                Sounds.playSfx("network/error.wav");
            }
            popupWindowRoot.connectingId = "";
        }
    }

    Timer {
        id: btConnectDelayTimer
        repeat: false
        property string targetMac: ""
        property string targetId: ""
        property int attemptId: 0
        onTriggered: {
            if (popupWindowRoot.activeConnectId !== attemptId) return;
            let mac = targetMac;
            let id = targetId;
            if (popupWindowRoot.isBtOpBusy(mac)) return;

            popupWindowRoot.withBtOpLock(mac, function() {
                let devList = popupWindowRoot.getBtDevicesList();
                let d = null;
                for (let i = 0; i < devList.length; i++) {
                    if (devList[i] && devList[i].address === mac) { d = devList[i]; break; }
                }
                if (!d) {
                    let b = popupWindowRoot.busyTasks; delete b[id]; popupWindowRoot.busyTasks = Object.assign({}, b);
                    popupWindowRoot.connectingId = "";
                    popupWindowRoot.failedId = id || "";
                    failClearTimer.restart();
                    return;
                }
                d.trusted = true;
                if (!d.paired && !d.bonded) {
                    popupWindowRoot.pendingPairThenConnect = mac;
                    d.pair();
                } else {
                    d.connect();
                    btConnectSimTimer.targetId = id || "";
                    btConnectSimTimer.attemptId = popupWindowRoot.activeConnectId;
                    btConnectSimTimer.restart();
                }
            });
        }
    }

    Item {
        visible: false
        Connections {
            target: Bluetooth
            enabled: popupWindowRoot.visible
            ignoreUnknownSignals: true
            function onDefaultAdapterChanged() {
                popupWindowRoot.rebuildBtData(false);
            }
        }
        Connections {
            target: Bluetooth.defaultAdapter || null
            enabled: popupWindowRoot.visible
            ignoreUnknownSignals: true
            function onEnabledChanged() {
                if (popupWindowRoot.visible) popupWindowRoot.startBtScan();
                popupWindowRoot.rebuildBtData(false);
            }
            function onDiscoveringChanged() {
                popupWindowRoot.requestBtRebuild();
            }
        }
        Connections {
            target: (Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.devices) ? Bluetooth.defaultAdapter.devices : null
            enabled: popupWindowRoot.visible
            ignoreUnknownSignals: true
            function onObjectInsertedPost(object, index) {
                popupWindowRoot.requestBtRebuild();
            }
            function onObjectRemovedPost(object, index) {
                popupWindowRoot.requestBtRebuild();
            }
        }
        Repeater {
            id: btDeviceRepeater
            model: (popupWindowRoot.visible && Bluetooth.defaultAdapter) ? Bluetooth.defaultAdapter.devices : null
            Item {
                property var device: modelData
                Connections {
                    target: device || null
                    enabled: popupWindowRoot.visible
                    ignoreUnknownSignals: true
                    function onConnectedChanged() {
                        popupWindowRoot.requestBtRebuild();
                        if (device && !device.connected && popupWindowRoot.connectAfterLinkDrop === device.address) {
                            popupWindowRoot.connectAfterLinkDrop = "";
                            btLinkDropTimer.stop();
                            popupWindowRoot.connectPairedDevice(device.address);
                        }
                    }
                    function onBatteryChanged() { popupWindowRoot.requestBtRebuild(); }
                    function onBatteryAvailableChanged() { popupWindowRoot.requestBtRebuild(); }
                    function onStateChanged() { popupWindowRoot.requestBtRebuild(); }
                    function onPairedChanged() {
                        popupWindowRoot.requestBtRebuild();
                        if (device && device.paired && popupWindowRoot.pendingPairThenConnect === device.address) {
                            popupWindowRoot.pendingPairThenConnect = "";
                            if (device.connected) {
                                popupWindowRoot.connectAfterLinkDrop = device.address;
                                btLinkDropTimer.restart();
                                return;
                            }
                            popupWindowRoot.connectPairedDevice(device.address);
                        }
                    }
                    function onTrustedChanged() { popupWindowRoot.requestBtRebuild(); }
                    function onNameChanged() { popupWindowRoot.requestBtRebuild(); }
                    function onDeviceNameChanged() { popupWindowRoot.requestBtRebuild(); }
                }
            }
        }
    }

    property var ethDevice: null
    property var wifiDevice: null
    property var wifiDevices: []
    property var wifiDeviceKinds: ({})
    property string wifiAdapterView: "system"
    readonly property bool hasExternalWifi: {
        let _devs = popupWindowRoot.wifiDevices;
        let _kinds = popupWindowRoot.wifiDeviceKinds;
        return popupWindowRoot.getExternalWifiDevices().length > 0;
    }
    readonly property string systemWifiName: {
        let _devs = popupWindowRoot.wifiDevices;
        let _kinds = popupWindowRoot.wifiDeviceKinds;
        return popupWindowRoot.getDeviceName(popupWindowRoot.getSystemWifiDevice());
    }
    readonly property string externalWifiName: {
        let _devs = popupWindowRoot.wifiDevices;
        let _kinds = popupWindowRoot.wifiDeviceKinds;
        let exts = popupWindowRoot.getExternalWifiDevices();
        return exts.length > 0 ? popupWindowRoot.getDeviceName(exts[0]) : "";
    }

    // The System/External/Both switch only exists while an external adapter is plugged in;
    // fall back to the system adapter when it is removed so the list never gets stuck empty.
    onHasExternalWifiChanged: {
        if (!popupWindowRoot.hasExternalWifi && popupWindowRoot.wifiAdapterView !== "system") {
            popupWindowRoot.wifiAdapterView = "system";
        }
    }

    onWifiAdapterViewChanged: {
        popupWindowRoot.pendingWifiId = "";
        popupWindowRoot.pendingWifiSsid = "";
        popupWindowRoot.pendingWifiIface = "";
        popupWindowRoot.hoveredCardCount = 0;
        popupWindowRoot.disconnectHoverCount = 0;
        popupWindowRoot.nextWifiList = null;
        popupWindowRoot.nextInfoList = null;
        let activeWifis = popupWindowRoot.getActiveWifiDevices();
        popupWindowRoot.wifiDevice = activeWifis.length > 0 ? activeWifis[0] : (popupWindowRoot.wifiDevices.length > 0 ? popupWindowRoot.wifiDevices[0] : null);
        popupWindowRoot.currentCores = [null, null, null, null, null];
        popupWindowRoot.coreVisualIndices = [0, 0, 0, 0, 0];
        popupWindowRoot.activeCoreCount = 0;
        popupWindowRoot.rebuildWifiData();
        popupWindowRoot.syncCores();
        popupWindowRoot.showInfoView = popupWindowRoot.isWifiConn;
        if (popupWindowRoot.showInfoView) popupWindowRoot.updateInfoNodes();
        popupWindowRoot.refreshOrbitDisplay();
    }

    Process {
        id: wifiKindDetector
        command: ["bash", "-c", "printf '{'; first=1; for p in /sys/class/net/*; do n=$(basename \"$p\"); [ -d \"$p/wireless\" ] || continue; dev=$(readlink -f \"$p/device\" 2>/dev/null || echo ''); kind=system; case \"$dev\" in */usb*) kind=external ;; esac; [ $first -eq 0 ] && printf ','; first=0; printf '\"%s\":\"%s\"' \"$n\" \"$kind\"; done; printf '}\n'"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(this.text.trim());
                    let hasSys = false;
                    for (let k in parsed) {
                        if (parsed[k] === "system") {
                            if (hasSys) parsed[k] = "external";
                            else hasSys = true;
                        }
                    }
                    if (!popupWindowRoot.deepEqual(popupWindowRoot.wifiDeviceKinds, parsed)) {
                        popupWindowRoot.wifiDeviceKinds = parsed;
                        popupWindowRoot.rebuildWifiData();
                    }
                } catch (e) {}
            }
        }
    }

    function scheduleEthRebuild() {
        if (popupWindowRoot._destroyed || popupWindowRoot._ethRebuildPending) return;
        popupWindowRoot._ethRebuildPending = true;
        Qt.callLater(function() {
            if (popupWindowRoot._destroyed) return;
            popupWindowRoot._ethRebuildPending = false;
            popupWindowRoot.rebuildEthData();
        });
    }
    function scheduleWifiRebuild() {
        if (popupWindowRoot._destroyed || popupWindowRoot._wifiRebuildPending) return;
        popupWindowRoot._wifiRebuildPending = true;
        Qt.callLater(function() {
            if (popupWindowRoot._destroyed) return;
            popupWindowRoot._wifiRebuildPending = false;
            popupWindowRoot.rebuildWifiData();
        });
    }

    Item {
        visible: false
        Connections {
            target: Networking
            enabled: popupWindowRoot.visible
            ignoreUnknownSignals: true
            function onWifiEnabledChanged() { popupWindowRoot.scheduleWifiRebuild(); }
            function onDevicesChanged() {
                popupWindowRoot.findDevices();
                popupWindowRoot.scheduleEthRebuild();
                popupWindowRoot.scheduleWifiRebuild();
            }
        }
        Repeater {
            id: netDeviceRepeater
            model: popupWindowRoot.visible ? Networking.devices : null
            Item {
                property var device: modelData

                function syncDevice() {
                    if (!device) return;
                    popupWindowRoot.findDevices();
                    popupWindowRoot.scheduleEthRebuild();
                    popupWindowRoot.scheduleWifiRebuild();
                }

                onDeviceChanged: syncDevice()
                Component.onCompleted: syncDevice()

                Connections {
                    target: device || null
                    enabled: popupWindowRoot.visible
                    ignoreUnknownSignals: true
                    function onStateChanged() { popupWindowRoot.isEthDevice(device) ? popupWindowRoot.scheduleEthRebuild() : popupWindowRoot.scheduleWifiRebuild(); }
                    function onConnectedChanged() { popupWindowRoot.isEthDevice(device) ? popupWindowRoot.scheduleEthRebuild() : popupWindowRoot.scheduleWifiRebuild(); }
                }
                Connections {
                    target: (device && popupWindowRoot.isEthDevice(device)) ? device : null
                    enabled: popupWindowRoot.visible
                    ignoreUnknownSignals: true
                    function onHasLinkChanged() { popupWindowRoot.scheduleEthRebuild(); }
                    function onLinkSpeedChanged() { popupWindowRoot.scheduleEthRebuild(); }
                }
            }
        }
        Repeater {
            id: wifiDevicesNetworkWatcher
            model: popupWindowRoot.visible ? popupWindowRoot.wifiDevices : null
            Item {
                property var wifiDev: modelData
                Repeater {
                    model: (popupWindowRoot.visible && wifiDev) ? wifiDev.networks : null
                    Item {
                        property var network: modelData
                        Connections {
                            target: network || null
                            enabled: popupWindowRoot.visible
                            ignoreUnknownSignals: true
                            function onSignalStrengthChanged() { popupWindowRoot.scheduleWifiRebuild(); }
                            function onStateChanged() { popupWindowRoot.scheduleWifiRebuild(); }
                            function onConnectedChanged() { popupWindowRoot.scheduleWifiRebuild(); }
                            function onKnownChanged() { popupWindowRoot.scheduleWifiRebuild(); }
                            function onConnectionFailed(reason) {
                                let devName = popupWindowRoot.getDeviceName(wifiDev);
                                let netId = devName !== "" ? (devName + "::" + (network.name || "")) : (network.name || "");
                                popupWindowRoot.failedId = netId;
                                failClearTimer.restart();
                                Sounds.playSfx("network/error.wav");
                                let bt = popupWindowRoot.busyTasks;
                                if (netId) delete bt[netId];
                                if (network.name) delete bt[network.name];
                                popupWindowRoot.busyTasks = Object.assign({}, bt);
                                popupWindowRoot.connectingId = "";
                            }
                        }
                    }
                }
            }
        }
    }

    property var coreInterfaces: ({})
    property string wifiDeviceName: ""
    property string connectivityState: "unknown"
    readonly property string portalProbeUrl: "http://nmcheck.gnome.org/check_network_status.txt"

    function interfaceIp(name) {
        let iface = popupWindowRoot.coreInterfaces[name];
        return iface && iface.ipv4 ? iface.ipv4 : "";
    }

    function interfaceFreq(name) {
        let iface = popupWindowRoot.coreInterfaces[name];
        return iface && iface.frequency ? String(iface.frequency) : "";
    }

    Process {
        id: networkWatcher
        running: popupWindowRoot.visible
        command: ["serpantinum-core", "watch", "network"]
        stdout: SplitParser {
            onRead: data => {
                let state;
                try { state = JSON.parse(data); } catch (e) { return; }
                let connectivity = state.connectivity || "unknown";
                let connectivityChanged = connectivity !== popupWindowRoot.connectivityState;
                popupWindowRoot.coreInterfaces = state.interfaces || {};
                popupWindowRoot.connectivityState = connectivity;
                if (popupWindowRoot.ethDeviceName !== "") popupWindowRoot.scheduleEthRebuild();
                if (popupWindowRoot.wifiDeviceName !== "") popupWindowRoot.scheduleWifiRebuild();
                if (connectivityChanged && popupWindowRoot.activeMode === "wifi" && popupWindowRoot.isWifiConn) popupWindowRoot.updateInfoNodes();
            }
        }
    }

    function startBtScan() {
        let adapter = Bluetooth.defaultAdapter;
        if (adapter && adapter.enabled && !adapter.discovering) adapter.discovering = true;
    }

    function stopBtScan() {
        let adapter = Bluetooth.defaultAdapter;
        if (adapter && adapter.discovering) adapter.discovering = false;
    }

    function startWifiScan() {
        if (popupWindowRoot.visible && popupWindowRoot.activeMode === "wifi" && popupWindowRoot.wifiPower === "on") {
            for (let i = 0; i < popupWindowRoot.wifiDevices.length; i++) {
                let d = popupWindowRoot.wifiDevices[i];
                if (d) d.scannerEnabled = true;
            }
        }
    }

    function stopWifiScan() {
        for (let i = 0; i < popupWindowRoot.wifiDevices.length; i++) {
            let d = popupWindowRoot.wifiDevices[i];
            if (d) d.scannerEnabled = false;
        }
    }

    function deepEqual(a, b) {
        if (a === b) return true;
        if (!a || !b || typeof a !== "object" || typeof b !== "object") return false;
        if (Array.isArray(a) !== Array.isArray(b)) return false;
        let ak = Object.keys(a), bk = Object.keys(b);
        if (ak.length !== bk.length) return false;
        for (let k of ak) {
            if (!deepEqual(a[k], b[k])) return false;
        }
        return true;
    }

    readonly property string cacheDir: Caching.getCacheDir("network")
    readonly property string modeFilePath: (Caching.xdgRuntimeDir !== "" ? Caching.getRunDir("network") : cacheDir) + "/mode"

    Shortcut {
        sequence: "Tab"
        enabled: popupWindowRoot.visible
        onActivated: {
            if (popupWindowRoot.pendingWifiId !== "") {
                popupWindowRoot.pendingWifiId = ""; popupWindowRoot.pendingWifiSsid = "";
                return;
            }
            Sounds.playSfx("network/switch.wav");
            let modes = [];
            if (popupWindowRoot.ethPresent) modes.push("eth");
            if (popupWindowRoot.wifiPresent) modes.push("wifi");
            if (popupWindowRoot.btPresent) modes.push("bt");
            if (modes.length > 1) {
                let idx = modes.indexOf(popupWindowRoot.activeMode);
                let nextMode = modes[(idx + 1) % modes.length];
                if (nextMode && popupWindowRoot.activeMode !== nextMode) {
                    popupWindowRoot.powerAnimAllowed = false;
                    powerAnimBlocker.restart();
                    popupWindowRoot.activeMode = nextMode;
                }
            }
        }
    }

    QtObject {
        id: cache
        property string lastWifiSsid: ""
    }

    property var btDeviceMap: ({})
    property var btAudioProfiles: ({})

    property bool ethPresent: false
    property bool wifiPresent: false
    property bool btPresent: false

    property int btMissCount: 0
    property bool btFirstLoad: true

    property bool powerAnimAllowed: false
    Timer { id: powerAnimBlocker; interval: 250; running: true; onTriggered: popupWindowRoot.powerAnimAllowed = true }

    Timer {
        id: firstLoadFailsafe
        interval: 1500
        running: true
        onTriggered: {
            if (popupWindowRoot.btFirstLoad) {
                popupWindowRoot.btFirstLoad = false;
                popupWindowRoot.validateActiveMode();
            }
        }
    }

    property bool isValidatingMode: false
    function validateActiveMode() {
        if (popupWindowRoot.btFirstLoad) return;
        if (isValidatingMode) return;
        isValidatingMode = true;

        let validModes = [];
        if (popupWindowRoot.ethPresent) validModes.push("eth");
        if (popupWindowRoot.wifiPresent) validModes.push("wifi");
        if (popupWindowRoot.btPresent) validModes.push("bt");

        if (validModes.length > 0 && validModes.indexOf(popupWindowRoot.activeMode) === -1) {
            popupWindowRoot.powerAnimAllowed = false;
            powerAnimBlocker.restart();
            popupWindowRoot.activeMode = validModes[0];
        }

        isValidatingMode = false;
    }

    property bool ignoreNextModeFileUpdate: false
    property bool tabRequested: false
    property string _lastSavedMode: ""

    function writeModeFile(mode) {
        if (!mode || mode === popupWindowRoot._lastSavedMode) return;
        popupWindowRoot._lastSavedMode = mode;
        modeFile.setText(mode + "\n");
    }

    FileView {
        id: modeFile
        path: popupWindowRoot.modeFilePath
        watchChanges: popupWindowRoot.visible
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                popupWindowRoot._lastSavedMode = "";
                popupWindowRoot.writeModeFile(popupWindowRoot.activeMode);
            }
        }
        onLoaded: {
            let mode = text().trim();
            if (mode === "wifi" || mode === "bt" || mode === "eth") {
                if (!popupWindowRoot.tabRequested || popupWindowRoot.activeMode === mode) {
                    popupWindowRoot._lastSavedMode = mode;
                }
            }
            if (popupWindowRoot.tabRequested) return;
            if ((mode === "wifi" || mode === "bt" || mode === "eth") && popupWindowRoot.activeMode !== mode) {
                if ((mode === "eth" && popupWindowRoot.ethPresent) ||
                    (mode === "wifi" && popupWindowRoot.wifiPresent) ||
                    (mode === "bt" && popupWindowRoot.btPresent)) {
                    popupWindowRoot.powerAnimAllowed = false;
                    powerAnimBlocker.restart();
                    popupWindowRoot.ignoreNextModeFileUpdate = true;
                    popupWindowRoot.activeMode = mode;
                }
            }
        }
    }

    Component.onCompleted: {
        popupWindowRoot.findDevices();
        popupWindowRoot.rebuildEthData();
        popupWindowRoot.rebuildWifiData();

        popupWindowRoot.validateActiveMode();
        popupWindowRoot.refreshOrbitDisplay();

        if (visible) {
            popupWindowRoot.scheduleFocus();
            resetAndPlayIntro();
            popupWindowRoot.startBtScan();
            popupWindowRoot.startWifiScan();
        }
    }

    readonly property string scriptsDir: Caching.qsDir + "/network"

    readonly property color sharedAccent: Qt.lighter(ThemeBackend.sapphire, 1.15)
    readonly property color btAccent: ThemeBackend.mauve

    property string activeMode: "wifi"
    readonly property color activeColor: activeMode === "bt" ? popupWindowRoot.btAccent : popupWindowRoot.sharedAccent
    readonly property color activeGradientSecondary: Qt.darker(popupWindowRoot.activeColor, 1.25)

    property var busyTasks: ({})
    property var disconnectingDevices: ({})
    readonly property bool hasDisconnecting: Object.keys(disconnectingDevices).length > 0
    readonly property bool hasPendingOps: hasDisconnecting || Object.keys(busyTasks).length > 0
    property string connectingId: ""
    property string failedId: ""

    property var btOpsInFlight: ({})
    property string pendingPairThenConnect: ""
    property string connectAfterLinkDrop: ""

    function connectPairedDevice(mac) {
        popupWindowRoot.withBtOpLock(mac, function() {
            let devList = popupWindowRoot.getBtDevicesList();
            let d = null;
            for (let i = 0; i < devList.length; i++) {
                if (devList[i] && devList[i].address === mac) { d = devList[i]; break; }
            }
            if (!d) return;
            d.connect();
            btConnectSimTimer.targetId = popupWindowRoot.connectingId;
            btConnectSimTimer.attemptId = popupWindowRoot.activeConnectId;
            btConnectSimTimer.restart();
        });
    }

    Timer { id: btLinkDropTimer; interval: 15000; onTriggered: popupWindowRoot.connectAfterLinkDrop = "" }

    function isBtOpBusy(mac) {
        return !!popupWindowRoot.btOpsInFlight[mac];
    }

    function withBtOpLock(mac, fn) {
        if (!mac || popupWindowRoot.isBtOpBusy(mac)) return false;

        let ops = popupWindowRoot.btOpsInFlight;
        ops[mac] = true;
        popupWindowRoot.btOpsInFlight = Object.assign({}, ops);

        Qt.callLater(function() {
            if (popupWindowRoot._destroyed) return;
            try {
                fn();
            } catch (e) {
                console.warn("BT op failed for", mac, e);
            } finally {
                if (!popupWindowRoot._destroyed) {
                    let o = popupWindowRoot.btOpsInFlight;
                    delete o[mac];
                    popupWindowRoot.btOpsInFlight = Object.assign({}, o);
                }
            }
        });
        return true;
    }

    Timer { id: busyTimeout; interval: 15000; onTriggered: { popupWindowRoot.busyTasks = ({}); popupWindowRoot.disconnectingDevices = ({}); popupWindowRoot.connectingId = ""; } }
    Timer { id: failClearTimer; interval: 4000; onTriggered: popupWindowRoot.failedId = "" }

    Timer { id: ethPendingReset; interval: 8000; onTriggered: { popupWindowRoot.ethPowerPending = false; popupWindowRoot.expectedEthPower = ""; } }
    Timer { id: wifiPendingReset; interval: 8000; onTriggered: { popupWindowRoot.wifiPowerPending = false; popupWindowRoot.expectedWifiPower = ""; } }
    Timer { id: btPendingReset; interval: 8000; onTriggered: { popupWindowRoot.btPowerPending = false; popupWindowRoot.expectedBtPower = ""; } }
    Timer { id: powerMinSpinTimer; interval: 800; onTriggered: { if (popupWindowRoot.activeMode === "eth") popupWindowRoot.rebuildEthData(); else if (popupWindowRoot.activeMode === "wifi") popupWindowRoot.rebuildWifiData(); else popupWindowRoot.rebuildBtData(false); } }

    property bool showInfoView: false
    onShowInfoViewChanged: {
        popupWindowRoot.hoveredCardCount = 0;
        if (popupWindowRoot.showInfoView) {
            popupWindowRoot.updateInfoNodes();
        }
        popupWindowRoot.refreshOrbitDisplay();
    }

    property string pendingWifiSsid: ""
    property string pendingWifiId: ""
    property string pendingWifiIface: ""

    function wifiSecurityLabel(type) {
        switch (type) {
        case WifiSecurityType.Open: return "Open";
        case WifiSecurityType.Owe: return "OWE";
        case WifiSecurityType.StaticWep:
        case WifiSecurityType.DynamicWep: return "WEP";
        case WifiSecurityType.WpaPsk: return "WPA";
        case WifiSecurityType.Wpa2Psk: return "WPA2";
        case WifiSecurityType.Sae: return "WPA3";
        case WifiSecurityType.WpaEap: return "WPA Enterprise";
        case WifiSecurityType.Wpa2Eap: return "WPA2 Enterprise";
        case WifiSecurityType.Wpa3SuiteB192: return "WPA3 Enterprise";
        case WifiSecurityType.Leap: return "Enterprise";
        default: return "Secure";
        }
    }

    property int activeConnectId: 0

    function connectDevice(mode, id, macOrSsid, password, ifaceName) {
        popupWindowRoot.activeConnectId++;
        popupWindowRoot.connectingId = id || "";
        popupWindowRoot.failedId = "";
        let bt = popupWindowRoot.busyTasks;
        if (id) bt[id] = true;
        popupWindowRoot.busyTasks = Object.assign({}, bt);
        busyTimeout.restart();

        if (mode === "eth") {
            if (popupWindowRoot.ethDevice && popupWindowRoot.ethDevice.network) {
                popupWindowRoot.ethDevice.network.connect();
            }
        } else if (mode === "wifi") {
            let targetDev = popupWindowRoot.findWifiDeviceByName(ifaceName || "");
            if (targetDev && targetDev.networks) {
                let targetNet = null;
                let nets = targetDev.networks.values;
                for (let i = 0; i < nets.length; i++) {
                    let net = nets[i];
                    if (net && net.name === macOrSsid) { targetNet = net; break; }
                }
                if (targetNet) {
                    if (password && password !== "") targetNet.connectWithPsk(password);
                    else targetNet.connect();
                }
            }
        } else {
            let wasScanning = Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.discovering;
            popupWindowRoot.stopBtScan();
            let mac = macOrSsid;
            if (popupWindowRoot.isBtOpBusy(mac)) return;

            btConnectDelayTimer.targetMac = mac;
            btConnectDelayTimer.targetId = id || "";
            btConnectDelayTimer.attemptId = popupWindowRoot.activeConnectId;
            btConnectDelayTimer.interval = wasScanning ? 350 : 50;
            btConnectDelayTimer.restart();
        }
    }

    property var currentCores: [null, null, null, null, null]
    property var coreVisualIndices: [0, 0, 0, 0, 0]
    property int activeCoreCount: 0
    property real smoothedActiveCoreCount: activeCoreCount
    Behavior on smoothedActiveCoreCount { enabled: popupWindowRoot.visible; NumberAnimation { duration: 1000; easing.type: Easing.InOutExpo } }

    function syncCores() {
        let list = [];
        if (activeMode === "eth") {
            list = popupWindowRoot.ethConnected ? [popupWindowRoot.ethConnected] : [];
        } else if (activeMode === "wifi") {
            list = popupWindowRoot.wifiConnectedList || [];
        } else {
            list = popupWindowRoot.btConnected || [];
        }

        if (!currentPower) list = [];
        else if (!Array.isArray(list)) list = [list];

        let newCores = [popupWindowRoot.currentCores[0], popupWindowRoot.currentCores[1], popupWindowRoot.currentCores[2], popupWindowRoot.currentCores[3], popupWindowRoot.currentCores[4]];
        let found = [false, false, false, false, false];

        for (let i = 0; i < list.length && i < 5; i++) {
            let dev = list[i];
            if (!dev) continue;
            let id = activeMode === "wifi" ? (dev.id || dev.ssid) : (activeMode === "eth" ? dev.id : dev.mac);
            if (!id) continue;
            for (let c = 0; c < 5; c++) {
                if (newCores[c]) {
                    let cId = activeMode === "wifi" ? (newCores[c].id || newCores[c].ssid) : (activeMode === "eth" ? newCores[c].id : newCores[c].mac);
                    if (cId === id) { found[c] = true; newCores[c] = dev; break; }
                }
            }
        }

        for (let c = 0; c < 5; c++) { if (!found[c]) newCores[c] = null; }

        for (let i = 0; i < list.length && i < 5; i++) {
            let dev = list[i];
            if (!dev) continue;
            let id = activeMode === "wifi" ? (dev.id || dev.ssid) : (activeMode === "eth" ? dev.id : dev.mac);
            if (!id) continue;
            let isFound = false;
            for (let c = 0; c < 5; c++) {
                if (newCores[c]) {
                    let cId = activeMode === "wifi" ? (newCores[c].id || newCores[c].ssid) : (activeMode === "eth" ? newCores[c].id : newCores[c].mac);
                    if (cId === id) { isFound = true; break; }
                }
            }
            if (!isFound) {
                for (let c = 0; c < 5; c++) {
                    if (!newCores[c]) { newCores[c] = dev; break; }
                }
            }
        }

        popupWindowRoot.currentCores = [...newCores];

        let activeCount = 0;
        let newVis = [0, 0, 0, 0, 0];
        for (let c = 0; c < 5; c++) {
            if (newCores[c]) {
                newVis[c] = activeCount;
                activeCount++;
            }
        }
        popupWindowRoot.coreVisualIndices = newVis;
        popupWindowRoot.activeCoreCount = activeCount;
    }

    onCurrentConnChanged: {
        showInfoView = currentConn;
        if (currentConn) updateInfoNodes();
    }

    onActiveModeChanged: {
        popupWindowRoot.cardIntroDelay = 0;
        if (!popupWindowRoot.ignoreNextModeFileUpdate) {
            popupWindowRoot.writeModeFile(popupWindowRoot.activeMode);
        }
        popupWindowRoot.ignoreNextModeFileUpdate = false;

        popupWindowRoot.hoveredCardCount = 0;
        popupWindowRoot.disconnectHoverCount = 0;
        popupWindowRoot.nextWifiList = null;
        popupWindowRoot.nextBtList = null;
        popupWindowRoot.nextInfoList = null;

        popupWindowRoot.pendingWifiId = ""; popupWindowRoot.pendingWifiSsid = "";
        if (popupWindowRoot.activeMode === "bt" && popupWindowRoot.visible && popupWindowRoot.isBtConn && !btProfilePoller.running) btProfilePoller.running = true;

        infoListModel.clear();
        popupWindowRoot.busyTasks = ({});
        popupWindowRoot.disconnectingDevices = ({});
        popupWindowRoot.currentCores = [null, null, null, null, null];
        popupWindowRoot.coreVisualIndices = [0, 0, 0, 0, 0];
        popupWindowRoot.activeCoreCount = 0;
        syncCores();
        popupWindowRoot.showInfoView = popupWindowRoot.currentConn;

        if (popupWindowRoot.activeMode === "wifi") {
            popupWindowRoot.startWifiScan();
            popupWindowRoot.rebuildWifiData();
        } else if (popupWindowRoot.activeMode === "bt") {
            popupWindowRoot.stopWifiScan();
            popupWindowRoot.rebuildBtData(false);
        } else if (popupWindowRoot.activeMode === "eth") {
            popupWindowRoot.stopWifiScan();
            popupWindowRoot.rebuildEthData();
        }

        if (popupWindowRoot.showInfoView) popupWindowRoot.updateInfoNodes();
        popupWindowRoot.refreshOrbitDisplay();
    }

    ListModel { id: wifiListModel }
    ListModel { id: btListModel }
    ListModel { id: infoListModel }
    ListModel { id: orbitDisplayModel }

    function refreshOrbitDisplay() {
        let src = (popupWindowRoot.currentConn && popupWindowRoot.showInfoView) ? infoListModel : (popupWindowRoot.activeMode === "wifi" ? wifiListModel : (popupWindowRoot.activeMode === "bt" ? btListModel : null));
        let arr = [];
        if (src) {
            for (let i = 0; i < src.count; i++) arr.push(src.get(i));
        }
        popupWindowRoot.syncModel(orbitDisplayModel, arr);
    }

    function syncModel(listModel, dataArray) {
        if (!listModel || !dataArray) return;
        let limit = Math.min(dataArray.length, 30);
        let wanted = new Set();
        let parentCounts = {};
        for (let j = 0; j < limit; j++) {
            let item = dataArray[j];
            if (!item) continue;
            wanted.add(item.id);
            let pIdx = item.parentIndex !== undefined ? item.parentIndex : -1;
            parentCounts[pIdx] = (parentCounts[pIdx] || 0) + 1;
        }

        let ids = [];
        for (let i = listModel.count - 1; i >= 0; i--) {
            let item = listModel.get(i);
            let id = item ? item.id : null;
            if (id === null || id === undefined || !wanted.has(id)) listModel.remove(i);
            else ids.push(id);
        }
        ids.reverse();

        let parentSeen = {};
        for (let i = 0; i < limit; i++) {
            let d = dataArray[i];
            if (!d) continue;
            let foundIdx = ids.indexOf(d.id);
            let pIdx = d.parentIndex !== undefined ? d.parentIndex : -1;
            let locIdx = parentSeen[pIdx] || 0;
            parentSeen[pIdx] = locIdx + 1;

            let obj = {
                id: d.id || "", ssid: d.ssid || "", mac: d.mac || "",
                ifaceName: d.ifaceName || "", adapterLabel: d.adapterLabel || "",
                name: d.name || d.ssid || "", icon: d.icon || "", security: d.security || "", action: d.action || "",
                isInfoNode: d.isInfoNode || false, isActionable: d.isActionable !== undefined ? d.isActionable : true,
                cmdStr: d.cmdStr || "", parentIndex: pIdx,
                siblingsCount: Math.max(1, parentCounts[pIdx] || 1),
                localIndex: locIdx
            };

            if (foundIdx === -1) {
                listModel.insert(i, obj);
                if (i <= ids.length) ids.splice(i, 0, obj.id);
            } else {
                if (foundIdx !== i) {
                    listModel.move(foundIdx, i, 1);
                    if (i < ids.length) ids.splice(i, 0, ids.splice(foundIdx, 1)[0]);
                }
                let currentModelItem = listModel.get(i);
                if (currentModelItem) {
                    for (let key in obj) {
                        if (currentModelItem[key] !== obj[key]) {
                            listModel.setProperty(i, key, obj[key]);
                        }
                    }
                }
            }
        }
    }

    property int hoveredCardCount: 0
    readonly property bool isListLocked: hoveredCardCount > 0
    property var nextWifiList: null
    property var nextBtList: null
    property var nextInfoList: null

    onIsListLockedChanged: {
        if (!isListLocked) {
            if (nextWifiList !== null) { popupWindowRoot.syncModel(wifiListModel, nextWifiList); popupWindowRoot.wifiList = nextWifiList; nextWifiList = null; }
            if (nextBtList !== null) { popupWindowRoot.syncModel(btListModel, nextBtList); popupWindowRoot.btList = nextBtList; nextBtList = null; }
            if (nextInfoList !== null) { popupWindowRoot.syncModel(infoListModel, nextInfoList); nextInfoList = null; }
            popupWindowRoot.refreshOrbitDisplay();
        }
    }

    property string ethDeviceName: ""
    property bool ethPowerPending: false
    property string expectedEthPower: ""
    property string ethPower: "off"
    property var ethConnected: null
    readonly property bool isEthConn: !!popupWindowRoot.ethConnected

    onEthConnectedChanged: { syncCores(); if (popupWindowRoot.currentConn && popupWindowRoot.activeMode === "eth") updateInfoNodes(); }

    property bool wifiPowerPending: false
    property string expectedWifiPower: ""
    property string wifiPower: "off"
    property var wifiConnectedList: []
    property var wifiConnected: null
    property var wifiList: []
    property string strongestWifiSsid: ""
    readonly property bool isWifiConn: popupWindowRoot.wifiConnectedList.length > 0

    readonly property string targetWifiSsid: {
        let found = false;
        if (cache.lastWifiSsid !== "") {
            for (let i = 0; i < wifiList.length; i++) {
                if (wifiList[i] && (wifiList[i].id === cache.lastWifiSsid || wifiList[i].ssid === cache.lastWifiSsid)) { found = true; break; }
            }
        }
        return found ? cache.lastWifiSsid : strongestWifiSsid;
    }

    onWifiConnectedListChanged: {
        if (popupWindowRoot.wifiConnectedList.length > 0 && popupWindowRoot.wifiConnectedList[0].ssid) {
            cache.lastWifiSsid = popupWindowRoot.wifiConnectedList[0].ssid;
        }
        syncCores();
        if (popupWindowRoot.currentConn && popupWindowRoot.activeMode === "wifi") updateInfoNodes();
    }

    property bool btPowerPending: false
    property string expectedBtPower: ""
    property string btPower: "off"
    property var btConnected: []
    property var btList: []
    readonly property bool isBtConn: popupWindowRoot.btConnected.length > 0

    onBtConnectedChanged: {
        syncCores();
        if (popupWindowRoot.visible && popupWindowRoot.activeMode === "bt" && popupWindowRoot.isBtConn && !btProfilePoller.running) {
            btProfilePoller.running = true;
        }
        if (popupWindowRoot.currentConn && popupWindowRoot.activeMode === "bt") updateInfoNodes();
    }

    readonly property bool currentPower: activeMode === "eth" ? popupWindowRoot.ethPower === "on" : (activeMode === "wifi" ? popupWindowRoot.wifiPower === "on" : popupWindowRoot.btPower === "on")
    onCurrentPowerChanged: { syncCores(); }

    readonly property bool currentPowerPending: activeMode === "eth" ? popupWindowRoot.ethPowerPending : (activeMode === "wifi" ? popupWindowRoot.wifiPowerPending : popupWindowRoot.btPowerPending)
    readonly property bool currentConn: activeMode === "eth" ? popupWindowRoot.isEthConn : (activeMode === "wifi" ? popupWindowRoot.isWifiConn : popupWindowRoot.isBtConn)

    readonly property var currentObjList: activeMode === "eth" ? (popupWindowRoot.isEthConn ? [popupWindowRoot.ethConnected] : []) : (activeMode === "wifi" ? popupWindowRoot.wifiConnectedList : popupWindowRoot.btConnected)

    readonly property string orbitSourceKey: (popupWindowRoot.currentConn && popupWindowRoot.showInfoView)
        ? ("info_" + popupWindowRoot.activeMode + "_" + popupWindowRoot.wifiAdapterView)
        : (popupWindowRoot.activeMode === "wifi" ? ("wifi_" + popupWindowRoot.wifiAdapterView) : (popupWindowRoot.activeMode === "bt" ? "bt" : (popupWindowRoot.activeMode === "eth" ? "eth" : "none")))
    onOrbitSourceKeyChanged: {
        popupWindowRoot.hoveredCardCount = 0;
        popupWindowRoot.refreshOrbitDisplay();
    }

    readonly property bool isLogicMultiState: (popupWindowRoot.activeMode === "bt" || popupWindowRoot.activeMode === "wifi") && popupWindowRoot.activeCoreCount > 1

    property real multiTransitionState: (isLogicMultiState && popupWindowRoot.currentPower) ? 1.0 : 0.0
    Behavior on multiTransitionState { enabled: popupWindowRoot.visible; NumberAnimation { duration: 1200; easing.type: Easing.InOutExpo } }

    function updateInfoNodes() {
        let nodes = [];
        let cList = [];

        if (popupWindowRoot.activeMode === "eth") {
            cList = popupWindowRoot.ethConnected ? [popupWindowRoot.ethConnected] : [];
        } else if (popupWindowRoot.activeMode === "wifi") {
            cList = popupWindowRoot.wifiConnectedList || [];
        } else {
            cList = popupWindowRoot.btConnected || [];
        }

        if (popupWindowRoot.currentConn && cList.length > 0) {
            for (let i = 0; i < cList.length; i++) {
                let obj = cList[i];
                if (!obj) continue;
                let cIndex = 0;

                if (popupWindowRoot.activeMode === "bt" && obj.mac) {
                    for (let c = 0; c < 5; c++) {
                        if (popupWindowRoot.currentCores[c] && popupWindowRoot.currentCores[c].mac === obj.mac) { cIndex = c; break; }
                    }
                } else if (popupWindowRoot.activeMode === "wifi" && (obj.id || obj.ssid)) {
                    let targetId = obj.id || obj.ssid;
                    for (let c = 0; c < 5; c++) {
                        if (popupWindowRoot.currentCores[c] && (popupWindowRoot.currentCores[c].id || popupWindowRoot.currentCores[c].ssid) === targetId) { cIndex = c; break; }
                    }
                }

                if (popupWindowRoot.activeMode === "eth") {
                    nodes.push({ id: "ip", name: obj.ip || I18n.t("network.status.no_ip") || "No IP", icon: "󰩟", action: "", isInfoNode: true, isActionable: true, cmdStr: "COPY:" + (obj.ip || ""), parentIndex: cIndex });
                    nodes.push({ id: "spd", name: obj.speed || I18n.t("network.status.unknown") || "Unknown", icon: "󰓅", action: "", isInfoNode: true, isActionable: false, parentIndex: cIndex });
                    nodes.push({ id: "mac", name: obj.mac || I18n.t("network.status.unknown") || "Unknown", icon: "󰒋", action: "", isInfoNode: true, isActionable: false, parentIndex: cIndex });
                } else if (popupWindowRoot.activeMode === "wifi") {
                    let sigValue = obj.signal !== undefined ? obj.signal + "%" : (I18n.t("network.status.calculating") || "Calculating...");
                    if (obj.adapterLabel) {
                        nodes.push({ id: "iface_" + i, name: obj.adapterLabel, icon: obj.adapterKind === "external" ? "󰕓" : "󰌢", action: "", isInfoNode: true, isActionable: false, parentIndex: cIndex });
                    }
                    nodes.push({ id: "sig_" + i, name: sigValue, icon: obj.icon || "󰤨", action: "", isInfoNode: true, isActionable: false, parentIndex: cIndex });
                    nodes.push({ id: "sec_" + i, name: obj.security || I18n.t("network.status.open") || "Open", icon: "󰦝", action: "", isInfoNode: true, isActionable: false, parentIndex: cIndex });
                    if (obj.ip) nodes.push({ id: "ip_" + i, name: obj.ip, icon: "󰩟", action: "", isInfoNode: true, isActionable: true, cmdStr: "COPY:" + obj.ip, parentIndex: cIndex });
                    if (obj.freq) nodes.push({ id: "freq_" + i, name: obj.freq, icon: "󰖧", action: "", isInfoNode: true, isActionable: false, parentIndex: cIndex });
                    if (popupWindowRoot.connectivityState === "portal") nodes.push({ id: "action_portal_" + i, name: I18n.t("network.actions.sign_in") || "Sign in", icon: "󰖟", action: "", isInfoNode: true, isActionable: true, cmdStr: "OPEN:" + popupWindowRoot.portalProbeUrl, parentIndex: cIndex });
                } else if (obj.mac) {
                    nodes.push({ id: "bat_" + obj.mac, name: (obj.battery || "0") + "%", icon: "󰥉", action: "", isInfoNode: true, isActionable: false, parentIndex: cIndex });
                    if (obj.profile) {
                        nodes.push({ id: "prof_" + obj.mac, name: obj.profile, icon: (obj.profile === "Hi-Fi (A2DP)" ? "󰓃" : "󰋎"), action: "", isInfoNode: true, isActionable: false, parentIndex: cIndex });
                    }
                    nodes.push({ id: "mac_" + obj.mac, name: obj.mac || I18n.t("network.status.unknown") || "Unknown", icon: "󰒋", action: "", isInfoNode: true, isActionable: false, parentIndex: cIndex });
                    nodes.push({ id: "forget_" + obj.mac, name: I18n.t("network.actions.unpair") || "Unpair", icon: "󰆴", action: "", isInfoNode: true, isActionable: true, cmdStr: "BT_FORGET_" + obj.mac, parentIndex: cIndex });
                }
            }
            if (popupWindowRoot.activeMode !== "eth") {
                nodes.push({ id: "action_scan", name: I18n.t("network.actions.scan") || "Scan", icon: "󰍉", action: "", isInfoNode: true, isActionable: true, cmdStr: "TOGGLE_VIEW", parentIndex: -1 });
            }
        }

        if (popupWindowRoot.isListLocked && popupWindowRoot.activeMode !== "eth") popupWindowRoot.nextInfoList = nodes;
        else {
            popupWindowRoot.syncModel(infoListModel, nodes);
            popupWindowRoot.nextInfoList = null;
            if (popupWindowRoot.currentConn && popupWindowRoot.showInfoView) popupWindowRoot.refreshOrbitDisplay();
        }
    }

    function rebuildEthData() {
        if (!popupWindowRoot.ethDevice) popupWindowRoot.findDevices();
        let hasEth = !!popupWindowRoot.ethDevice && (popupWindowRoot.ethDevice.hasLink || popupWindowRoot.ethDevice.connected);
        popupWindowRoot.ethPresent = hasEth;
        if (!popupWindowRoot.ethPresent) {
            popupWindowRoot.ethConnected = null;
            popupWindowRoot.validateActiveMode();
            return;
        }

        popupWindowRoot.ethDeviceName = (popupWindowRoot.ethDevice && (popupWindowRoot.ethDevice.name || popupWindowRoot.ethDevice.interfaceName || popupWindowRoot.ethDevice.interface)) ? (popupWindowRoot.ethDevice.name || popupWindowRoot.ethDevice.interfaceName || popupWindowRoot.ethDevice.interface) : "";
        let fetchedPower = (popupWindowRoot.ethDevice.hasLink || popupWindowRoot.ethDevice.connected) ? "on" : "off";

        if (popupWindowRoot.ethPowerPending) {
            popupWindowRoot.ethPower = popupWindowRoot.expectedEthPower;
            if (fetchedPower === popupWindowRoot.expectedEthPower && !powerMinSpinTimer.running) {
                popupWindowRoot.ethPowerPending = false;
                ethPendingReset.stop();
            }
        } else {
            popupWindowRoot.ethPower = fetchedPower;
            popupWindowRoot.expectedEthPower = "";
        }

        let newConnected = null;
        if (popupWindowRoot.ethDevice.connected) {
            newConnected = {
                id: popupWindowRoot.ethDeviceName,
                mac: popupWindowRoot.ethDevice.address || "",
                speed: popupWindowRoot.ethDevice.linkSpeed ? popupWindowRoot.ethDevice.linkSpeed.toString() + " Mbps" : "",
                ip: popupWindowRoot.interfaceIp(popupWindowRoot.ethDeviceName)
            };
        }

        if (!popupWindowRoot.deepEqual(popupWindowRoot.ethConnected, newConnected)) {
            if (!popupWindowRoot.isEthConn && newConnected && popupWindowRoot.activeMode === "eth") Sounds.playSfx("network/connect.wav");
            popupWindowRoot.ethConnected = newConnected;
        }

        if (popupWindowRoot.activeMode === "eth") {
            let dd = popupWindowRoot.disconnectingDevices;
            let ddChanged = false;
            for (let devId in dd) {
                if (!newConnected || newConnected.id !== devId) {
                    delete dd[devId];
                    ddChanged = true;
                }
            }
            if (ddChanged) {
                popupWindowRoot.disconnectingDevices = Object.assign({}, dd);
                if (Object.keys(popupWindowRoot.disconnectingDevices).length === 0 && Object.keys(popupWindowRoot.busyTasks).length === 0) busyTimeout.stop();
            }
        }
        popupWindowRoot.validateActiveMode();
    }

    function rebuildWifiData() {
        if (popupWindowRoot.wifiDevices.length === 0) popupWindowRoot.findDevices();
        popupWindowRoot.wifiPresent = popupWindowRoot.wifiDevices.length > 0;
        if (!popupWindowRoot.wifiPresent) {
            popupWindowRoot.wifiConnectedList = [];
            popupWindowRoot.wifiConnected = null;
            popupWindowRoot.validateActiveMode();
            return;
        }

        let activeDevs = popupWindowRoot.getActiveWifiDevices();
        popupWindowRoot.wifiDevice = activeDevs.length > 0 ? activeDevs[0] : popupWindowRoot.wifiDevices[0];
        popupWindowRoot.wifiDeviceName = popupWindowRoot.getDeviceName(popupWindowRoot.wifiDevice);
        let fetchedPower = Networking.wifiEnabled ? "on" : "off";

        if (popupWindowRoot.wifiPowerPending) {
            popupWindowRoot.wifiPower = popupWindowRoot.expectedWifiPower;
            if (fetchedPower === popupWindowRoot.expectedWifiPower && !powerMinSpinTimer.running) {
                popupWindowRoot.wifiPowerPending = false;
                wifiPendingReset.stop();
            }
        } else {
            popupWindowRoot.wifiPower = fetchedPower;
            popupWindowRoot.expectedWifiPower = "";
        }

        let newConnectedList = [];
        let newNetworks = [];
        let maxSig = -1;
        let bestId = "";
        let tagWithAdapter = popupWindowRoot.wifiAdapterView === "both" && popupWindowRoot.wifiDevices.length > 1;

        for (let dIdx = 0; dIdx < activeDevs.length; dIdx++) {
            let dev = activeDevs[dIdx];
            if (!dev || !dev.networks) continue;
            let iface = popupWindowRoot.getDeviceName(dev);
            let kind = popupWindowRoot.wifiKindFor(dev);
            let shortTag = kind === "external" ? "EXT" : "SYS";
            let adapterLabel = (kind === "external" ? "External" : "System") + (iface !== "" ? (" · " + iface) : "");

            let nets = dev.networks.values;
            for (let i = 0; i < nets.length; i++) {
                let net = nets[i];
                if (!net || !net.name) continue;

                let secStr = popupWindowRoot.wifiSecurityLabel(net.security);
                let sig = net.signalStrength !== undefined ? Math.round(net.signalStrength * 100) : 0;
                let entryId = iface !== "" ? (iface + "::" + net.name) : net.name;
                if (sig > maxSig) { maxSig = sig; bestId = entryId; }

                let nObj = {
                    id: entryId,
                    ssid: net.name,
                    mac: "",
                    ifaceName: iface,
                    adapterKind: kind,
                    adapterLabel: adapterLabel,
                    name: tagWithAdapter ? (shortTag + " · " + net.name) : net.name,
                    icon: kind === "external" ? "󰕓" : "󰤨",
                    security: secStr,
                    signal: sig.toString(),
                    action: net.known ? "" : "Connect",
                    isActionable: true
                };

                if (net.connected) {
                    nObj.ip = popupWindowRoot.interfaceIp(iface);
                    nObj.freq = popupWindowRoot.interfaceFreq(iface);
                    newConnectedList.push(nObj);
                } else {
                    newNetworks.push(nObj);
                }
            }
        }

        popupWindowRoot.strongestWifiSsid = bestId;

        let newPrimaryConnected = newConnectedList.length > 0 ? newConnectedList[0] : null;
        let isNowWifiConn = newConnectedList.length > 0;
        let wasWifiConn = popupWindowRoot.wifiConnectedList.length > 0;

        if (!popupWindowRoot.deepEqual(popupWindowRoot.wifiConnectedList, newConnectedList)) {
            popupWindowRoot.wifiConnectedList = newConnectedList;
            popupWindowRoot.wifiConnected = newPrimaryConnected;
        }

        newNetworks.sort((a, b) => (a && b && a.id && b.id) ? a.id.localeCompare(b.id) : 0);

        if (isNowWifiConn && popupWindowRoot.activeMode === "wifi") {
            newNetworks.push({ id: "action_settings", ssid: I18n.t("network.status.current_device") || "Current Device", mac: "", ifaceName: "", adapterLabel: "", name: I18n.t("network.status.current_device") || "Current Device", icon: "󰒓", action: "", isInfoNode: false, isActionable: true, cmdStr: "TOGGLE_VIEW", parentIndex: -1 });
        }

        if (!popupWindowRoot.deepEqual(popupWindowRoot.wifiList, newNetworks)) {
            if (popupWindowRoot.isListLocked) popupWindowRoot.nextWifiList = newNetworks;
            else {
                popupWindowRoot.syncModel(wifiListModel, newNetworks);
                popupWindowRoot.wifiList = newNetworks;
                popupWindowRoot.nextWifiList = null;
                if (popupWindowRoot.orbitSourceKey.indexOf("wifi_") === 0) popupWindowRoot.refreshOrbitDisplay();
            }
        }

        if (popupWindowRoot.activeMode === "wifi") {
            if (!wasWifiConn && isNowWifiConn) popupWindowRoot.showInfoView = true;

            let dd = popupWindowRoot.disconnectingDevices;
            let ddChanged = false;
            for (let key in dd) {
                let stillConn = false;
                for (let j = 0; j < newConnectedList.length; j++) {
                    if (newConnectedList[j] && (newConnectedList[j].id === key || newConnectedList[j].ssid === key)) { stillConn = true; break; }
                }
                if (!stillConn) {
                    delete dd[key];
                    ddChanged = true;
                }
            }
            if (ddChanged) {
                popupWindowRoot.disconnectingDevices = Object.assign({}, dd);
                if (Object.keys(popupWindowRoot.disconnectingDevices).length === 0 && Object.keys(popupWindowRoot.busyTasks).length === 0) busyTimeout.stop();
            }

            let newlyConnected = false;
            let bt = popupWindowRoot.busyTasks;
            for (let j = 0; j < newConnectedList.length; j++) {
                let cObj = newConnectedList[j];
                if (!cObj) continue;
                if (bt[cObj.id] || bt[cObj.ssid]) {
                    newlyConnected = true;
                    delete bt[cObj.id];
                    delete bt[cObj.ssid];
                    popupWindowRoot.connectingId = "";
                }
            }
            if (newlyConnected) {
                Sounds.playSfx("network/connect.wav");
                popupWindowRoot.busyTasks = Object.assign({}, bt);
                if (Object.keys(popupWindowRoot.busyTasks).length === 0 && Object.keys(popupWindowRoot.disconnectingDevices).length === 0) busyTimeout.stop();
            }

            if (isNowWifiConn || popupWindowRoot.isBtConn || popupWindowRoot.isEthConn) popupWindowRoot.updateInfoNodes();
        }
        popupWindowRoot.validateActiveMode();
    }

    function rebuildBtData(isCache) {
        if (!isCache && popupWindowRoot.btFirstLoad) {
            popupWindowRoot.powerAnimAllowed = false;
            powerAnimBlocker.restart();
            popupWindowRoot.btFirstLoad = false;
        }
        let adapter = Bluetooth.defaultAdapter;
        if (!adapter) {
            popupWindowRoot.btMissCount++;
            if (popupWindowRoot.btMissCount >= 2) popupWindowRoot.btPresent = false;
            if (!isCache) validateActiveMode();
            return;
        }

        popupWindowRoot.btMissCount = 0;
        popupWindowRoot.btPresent = true;

        let fetchedPower = adapter.enabled ? "on" : "off";

        if (popupWindowRoot.btPowerPending) {
            popupWindowRoot.btPower = popupWindowRoot.expectedBtPower;
            if (fetchedPower === popupWindowRoot.expectedBtPower && !powerMinSpinTimer.running) {
                popupWindowRoot.btPowerPending = false;
                btPendingReset.stop();
            }
        } else {
            popupWindowRoot.btPower = fetchedPower;
            popupWindowRoot.expectedBtPower = "";
        }

        let oldBtLen = popupWindowRoot.btConnected ? popupWindowRoot.btConnected.length : 0;
        let newBtConnected = [];
        let newDevices = [];
        let map = {};

        let devList = popupWindowRoot.getBtDevicesList();
        for (let i = 0; i < devList.length; i++) {
            let d = devList[i];
            if (!d) continue;
            let mac = d.address || "";
            if (mac === "") continue;

            map[mac] = d;

            let deviceName = d.deviceName || "";
            let alias = d.name || "";
            let hasName = deviceName !== "";
            let paired = d.paired || d.bonded;

            let name = hasName ? deviceName : (alias !== "" ? alias : mac);

            let connected = d.connected;
            let battery = d.batteryAvailable ? Math.round(d.battery * 100) : 0;
            let iconType = d.icon || "";

            let icon = "";
            let typeLower = iconType.toLowerCase();
            let nameLower = name.toLowerCase();
            if (typeLower.indexOf("headset") !== -1 || typeLower.indexOf("headphone") !== -1 || nameLower.indexOf("headphone") !== -1 || nameLower.indexOf("buds") !== -1 || nameLower.indexOf("pods") !== -1) icon = "🎧";
            else if (typeLower.indexOf("audio") !== -1 || typeLower.indexOf("speaker") !== -1 || typeLower.indexOf("card") !== -1 || nameLower.indexOf("speaker") !== -1) icon = "📻";
            else if (typeLower.indexOf("phone") !== -1 || nameLower.indexOf("phone") !== -1 || nameLower.indexOf("iphone") !== -1 || nameLower.indexOf("android") !== -1) icon = "📱";
            else if (typeLower.indexOf("mouse") !== -1 || nameLower.indexOf("mouse") !== -1) icon = "󰍽";
            else if (typeLower.indexOf("keyboard") !== -1 || nameLower.indexOf("keyboard") !== -1) icon = "⌨️";
            else if (typeLower.indexOf("controller") !== -1 || nameLower.indexOf("controller") !== -1) icon = "🎮";

            if (connected) {
                newBtConnected.push({
                    id: mac,
                    name: name,
                    mac: mac,
                    icon: icon,
                    battery: battery.toString(),
                    profile: popupWindowRoot.btAudioProfiles[mac.toLowerCase()] || "Connected"
                });
            } else {
                if (!hasName && !paired) continue;

                newDevices.push({
                    id: mac,
                    name: name,
                    mac: mac,
                    icon: icon,
                    action: paired ? "Connect" : "Pair",
                    isActionable: true
                });
            }
        }

        popupWindowRoot.btDeviceMap = map;
        let isNowBtConn = newBtConnected.length > 0;

        if (!popupWindowRoot.deepEqual(popupWindowRoot.btConnected, newBtConnected)) {
            popupWindowRoot.btConnected = newBtConnected;
        }

        newDevices.sort((a, b) => (a && b && a.id && b.id) ? a.id.localeCompare(b.id) : 0);

        if (isNowBtConn && popupWindowRoot.activeMode === "bt") {
            newDevices.push({ id: "action_settings", ssid: "", mac: "action_settings", name: I18n.t("network.status.current_device") || "Current Device", icon: "󰒓", action: "", isInfoNode: false, isActionable: true, cmdStr: "TOGGLE_VIEW", parentIndex: -1 });
        }

        if (!popupWindowRoot.deepEqual(popupWindowRoot.btList, newDevices)) {
            if (popupWindowRoot.isListLocked) popupWindowRoot.nextBtList = newDevices;
            else {
                popupWindowRoot.syncModel(btListModel, newDevices);
                popupWindowRoot.btList = newDevices;
                popupWindowRoot.nextBtList = null;
                if (popupWindowRoot.orbitSourceKey === "bt") popupWindowRoot.refreshOrbitDisplay();
            }
        }

        if (popupWindowRoot.activeMode === "bt") {
            if (newBtConnected.length > oldBtLen) {
                popupWindowRoot.showInfoView = true;
            }

            let dd = popupWindowRoot.disconnectingDevices;
            let ddChanged = false;
            for (let mac in dd) {
                let stillConnected = false;
                for (let i = 0; i < newBtConnected.length; i++) {
                    if (newBtConnected[i] && newBtConnected[i].mac === mac) { stillConnected = true; break; }
                }
                if (!stillConnected) {
                    delete dd[mac];
                    ddChanged = true;
                }
            }
            if (ddChanged) {
                popupWindowRoot.disconnectingDevices = Object.assign({}, dd);
                if (Object.keys(popupWindowRoot.disconnectingDevices).length === 0 && Object.keys(popupWindowRoot.busyTasks).length === 0) busyTimeout.stop();
            }

            let newlyConnected = false;
            let bt = popupWindowRoot.busyTasks;
            for (let i = 0; i < newBtConnected.length; i++) {
                if (newBtConnected[i] && newBtConnected[i].mac) {
                    let mac = newBtConnected[i].mac;
                    if (bt[mac]) {
                        newlyConnected = true;
                        delete bt[mac];
                        popupWindowRoot.connectingId = "";
                    }
                }
            }
            if (newlyConnected) {
                btConnectSimTimer.stop();
                Sounds.playSfx("network/connect.wav");
                popupWindowRoot.busyTasks = Object.assign({}, bt);
                if (Object.keys(popupWindowRoot.busyTasks).length === 0 && Object.keys(popupWindowRoot.disconnectingDevices).length === 0) busyTimeout.stop();
            }

            if (isNowBtConn || popupWindowRoot.isWifiConn || popupWindowRoot.isEthConn) popupWindowRoot.updateInfoNodes();
        }
        if (!isCache) validateActiveMode();
    }

    Process {
        id: btProfilePoller
        command: ["bash", popupWindowRoot.scriptsDir + "/bluetooth_panel_logic.sh"]
        running: false
        property string lastText: ""
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let text = this.text.trim();
                    if (text !== "" && text !== btProfilePoller.lastText) {
                        btProfilePoller.lastText = text;
                        popupWindowRoot.btAudioProfiles = JSON.parse(text);
                        popupWindowRoot.requestBtRebuild();
                    }
                } catch (e) { console.warn("NetworkPopup: parsing Bluetooth audio profiles failed", e); }
            }
        }
    }

    Timer {
        id: mainPollerTimer
        interval: popupWindowRoot.hasPendingOps ? 1000 : 3000
        running: popupWindowRoot.visible && popupWindowRoot.activeMode === "bt" && popupWindowRoot.isBtConn
        repeat: true
        onRunningChanged: {
            if (!running) btProfilePoller.running = false;
        }
        onTriggered: {
            if (!btProfilePoller.running) btProfilePoller.running = true;
        }
    }

    property real globalOrbitAngle: 0
    property real haloBreathScale: 1.0
    Timer {
        id: orbitTickTimer
        interval: 50
        repeat: true
        running: popupWindowRoot.visible && popupWindowRoot.currentPower
        property real lastMs: 0
        property real haloPhase: 0
        onRunningChanged: {
            if (running) lastMs = Date.now();
        }
        onTriggered: {
            let now = Date.now();
            let dt = lastMs > 0 ? Math.min(200, Math.max(1, now - lastMs)) : interval;
            lastMs = now;
            popupWindowRoot.globalOrbitAngle = (popupWindowRoot.globalOrbitAngle + (dt / 400000.0) * Math.PI * 2) % (Math.PI * 2);
            if (!ThemeBackend.liquidGlass && (popupWindowRoot.currentConn || popupWindowRoot.pendingWifiId !== "")) {
                haloPhase = (haloPhase + (dt / 4000.0) * Math.PI * 2) % (Math.PI * 2);
                popupWindowRoot.haloBreathScale = 1.05 - 0.05 * Math.cos(haloPhase);
            }
        }
    }

    property real lightningStrikeProg: popupWindowRoot.animWin(popupWindowRoot.introState, 0.40, 0.85)

    property alias busyTimeoutTimer: busyTimeout
    property alias ethPendingResetTimer: ethPendingReset
    property alias wifiPendingResetTimer: wifiPendingReset
    property alias btPendingResetTimer: btPendingReset
    property alias powerMinSpinTimerRef: powerMinSpinTimer
    property alias powerAnimBlockerTimer: powerAnimBlocker
    property alias orbitModel: orbitDisplayModel

    Loader {
        id: bodyLoader
        anchors.fill: parent
        active: popupWindowRoot.visible
        sourceComponent: bodyComp
    }

    Component {
        id: introBlurComp
        MultiEffect {
            blurEnabled: true
            blurMax: 12
            blur: (1.0 - popupWindowRoot.easeOut(popupWindowRoot.animWin(popupWindowRoot.introState, 0.0, 0.40))) * 0.35
        }
    }

    Component {
        id: bodyComp

        Item {
            id: bodyRoot
            readonly property Item glassBackdropItem: bgBlur
            anchors.fill: parent
            opacity: popupWindowRoot.exitOpacity * popupWindowRoot.easeOut(popupWindowRoot.animWin(popupWindowRoot.introState, 0.0, 0.12))
            scale: (0.96 + 0.04 * popupWindowRoot.easeOut(popupWindowRoot.animWin(popupWindowRoot.introState, 0.0, 0.12))) * (0.97 + 0.03 * popupWindowRoot.exitOpacity)
            transformOrigin: Item.Center

            Rectangle {
                anchors.fill: parent
                radius: ThemeBackend.borderRadius
                color: Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity)
                clip: true

                WallpaperBlur {
                    id: bgBlur
                    z: -1
                    anchors.fill: parent
                    surfaceEnabled: popupWindowRoot.visible
                    topLeftRadius: parent.topLeftRadius
                    topRightRadius: parent.topRightRadius
                    bottomLeftRadius: parent.bottomLeftRadius
                    bottomRightRadius: parent.bottomRightRadius
                }

                Loader {
                    anchors.fill: parent
                    active: Festive.decorations
                    sourceComponent: Component {
                        NetworkChristmasUnder {
                            window: popupWindowRoot
                        }
                    }
                }
            }

            Item {
                anchors.fill: parent
                clip: true
                readonly property bool introBlurActive: popupWindowRoot.visible && popupWindowRoot.introState > 0.001 && popupWindowRoot.introState < 0.4
                layer.enabled: introBlurActive
                layer.smooth: true
                layer.effect: introBlurActive ? introBlurComp : null

                Rectangle {
                    width: parent.width * 0.8; height: width; radius: width / 2
                    x: (parent.width / 2 - width / 2) + Math.cos(popupWindowRoot.globalOrbitAngle * 2) * popupWindowRoot.s(120)
                    y: (parent.height / 2 - height / 2) + Math.sin(popupWindowRoot.globalOrbitAngle * 2) * popupWindowRoot.s(80)
                    opacity: (popupWindowRoot.currentPower ? (popupWindowRoot.isDisconnectHovered ? 0.05 : 0.03) : 0.01) * popupWindowRoot.easeOut(popupWindowRoot.animWin(popupWindowRoot.introState, 0.02, 0.22))
                    color: popupWindowRoot.isDisconnectHovered && popupWindowRoot.currentConn
                        ? ThemeBackend.red
                        : (popupWindowRoot.currentConn ? popupWindowRoot.activeColor : ThemeBackend.surface2)
                    Behavior on color { enabled: popupWindowRoot.visible; ColorAnimation { duration: 250; easing.type: Easing.OutQuad } }
                    Behavior on opacity { enabled: popupWindowRoot.visible && popupWindowRoot.introState >= 1.0; NumberAnimation { duration: 250; easing.type: Easing.OutQuad } }
                    visible: opacity > 0.005
                }

                Rectangle {
                    width: parent.width * 0.9; height: width; radius: width / 2
                    x: (parent.width / 2 - width / 2) + Math.sin(popupWindowRoot.globalOrbitAngle * 1.5) * popupWindowRoot.s(-120)
                    y: (parent.height / 2 - height / 2) + Math.cos(popupWindowRoot.globalOrbitAngle * 1.5) * popupWindowRoot.s(-80)
                    opacity: (popupWindowRoot.currentPower ? (popupWindowRoot.isDisconnectHovered ? 0.04 : 0.02) : 0.005) * popupWindowRoot.easeOut(popupWindowRoot.animWin(popupWindowRoot.introState, 0.04, 0.26))
                    color: popupWindowRoot.isDisconnectHovered && popupWindowRoot.currentConn
                        ? Qt.darker(ThemeBackend.red, 1.25)
                        : (popupWindowRoot.currentConn ? popupWindowRoot.activeGradientSecondary : ThemeBackend.surface1)
                    Behavior on color { enabled: popupWindowRoot.visible; ColorAnimation { duration: 250; easing.type: Easing.OutQuad } }
                    Behavior on opacity { enabled: popupWindowRoot.visible && popupWindowRoot.introState >= 1.0; NumberAnimation { duration: 250; easing.type: Easing.OutQuad } }
                    visible: opacity > 0.002
                }

                Item {
                    id: beamHost
                    anchors.fill: parent
                    anchors.bottomMargin: popupWindowRoot.s(65)
                    z: 0
                    property real beamOpacity: (popupWindowRoot.currentConn && popupWindowRoot.showInfoView && popupWindowRoot.currentPower && popupWindowRoot.lightningStrikeProg > 0.01) ? 1.0 : 0.0
                    Behavior on beamOpacity { enabled: popupWindowRoot.visible; NumberAnimation { duration: 400 } }

                    Loader {
                        anchors.fill: parent
                        active: popupWindowRoot.visible && beamHost.beamOpacity > 0.01
                        sourceComponent: Component {
                            ShaderEffect {
                                id: nodeLinesCanvas
                                anchors.fill: parent
                                opacity: beamHost.beamOpacity

                                property real animTime: 0.0
                                Timer {
                                    id: beamAnimTimer
                                    interval: 33
                                    repeat: true
                                    running: popupWindowRoot.visible && beamHost.beamOpacity > 0.01 && popupWindowRoot.currentPower
                                    property real lastMs: 0
                                    onRunningChanged: {
                                        if (running) lastMs = Date.now();
                                    }
                                    onTriggered: {
                                        let now = Date.now();
                                        let dt = lastMs > 0 ? Math.min(100, Math.max(1, now - lastMs)) : interval;
                                        lastMs = now;
                                        nodeLinesCanvas.animTime = (nodeLinesCanvas.animTime + dt / 1000.0) % 1000.0;
                                    }
                                }

                                property vector2d itemSize: Qt.vector2d(width, height)
                                property real time: animTime
                                property real strikeProg: popupWindowRoot.lightningStrikeProg
                                property real scale: popupWindowRoot.s(1.0)
                                property color activeColor: popupWindowRoot.activeColor

                                readonly property vector4d emptyBeam: Qt.vector4d(-1, -1, -1, -1)
                                property int prevBeamCount: 0
                                property real beamCount: 0
                                property real coreRadius: 0
                                property vector4d beam0: emptyBeam
                                property vector4d beam1: emptyBeam
                                property vector4d beam2: emptyBeam
                                property vector4d beam3: emptyBeam
                                property vector4d beam4: emptyBeam
                                property vector4d beam5: emptyBeam
                                property vector4d beam6: emptyBeam
                                property vector4d beam7: emptyBeam
                                property vector4d beam8: emptyBeam
                                property vector4d beam9: emptyBeam
                                property vector4d beam10: emptyBeam
                                property vector4d beam11: emptyBeam
                                property vector4d beam12: emptyBeam
                                property vector4d beam13: emptyBeam
                                property vector4d beam14: emptyBeam
                                property vector4d beam15: emptyBeam

                                function setBeam(idx, val) {
                                    switch (idx) {
                                    case 0: beam0 = val; break;
                                    case 1: beam1 = val; break;
                                    case 2: beam2 = val; break;
                                    case 3: beam3 = val; break;
                                    case 4: beam4 = val; break;
                                    case 5: beam5 = val; break;
                                    case 6: beam6 = val; break;
                                    case 7: beam7 = val; break;
                                    case 8: beam8 = val; break;
                                    case 9: beam9 = val; break;
                                    case 10: beam10 = val; break;
                                    case 11: beam11 = val; break;
                                    case 12: beam12 = val; break;
                                    case 13: beam13 = val; break;
                                    case 14: beam14 = val; break;
                                    case 15: beam15 = val; break;
                                    }
                                }

                                function updateBeams() {
                                    let count = 0;
                                    if (popupWindowRoot.currentConn && popupWindowRoot.showInfoView && popupWindowRoot.currentPower && popupWindowRoot.lightningStrikeProg > 0.001) {
                                        let cardRep = cardLayer.repeater;
                                        let coreRep = coreLayer.repeater;
                                        let cardCount = cardRep.count;
                                        let coreCount = coreRep.count;
                                        for (let i = 0; i < cardCount && count < 16; i++) {
                                            let item = cardRep.itemAt(i);
                                            if (!item || !item.isLoaded) continue;
                                            let targetX = item.x + item.width * 0.5;
                                            let targetY = item.y + item.height * 0.5;
                                            let pIdx = item.myParentIdx;
                                            if (pIdx === -1) {
                                                for (let c = 0; c < coreCount && count < 16; c++) {
                                                    let cItem = coreRep.itemAt(c);
                                                    if (cItem && cItem.activeTransition > 0.01) {
                                                        setBeam(count++, Qt.vector4d(cItem.x + cItem.width * 0.5, cItem.y + cItem.height * 0.5, targetX, targetY));
                                                    }
                                                }
                                            } else if (pIdx >= 0 && pIdx < coreCount) {
                                                let pItem = coreRep.itemAt(pIdx);
                                                if (pItem && pItem.activeTransition > 0.01) {
                                                    setBeam(count++, Qt.vector4d(pItem.x + pItem.width * 0.5, pItem.y + pItem.height * 0.5, targetX, targetY));
                                                }
                                            }
                                        }
                                    }

                                    for (let i = count; i < prevBeamCount; i++) {
                                        setBeam(i, emptyBeam);
                                    }
                                    prevBeamCount = count;
                                    beamCount = count;

                                    let r = 0;
                                    let coreRep = coreLayer.repeater;
                                    for (let c = 0; c < coreRep.count; c++) {
                                        let cItem = coreRep.itemAt(c);
                                        if (cItem && cItem.activeTransition > 0.01) r = Math.max(r, cItem.width * cItem.scale * 0.5);
                                    }
                                    coreRadius = r;
                                }

                                property bool beamSettling: true
                                function pokeBeamTrack() {
                                    beamSettling = true;
                                    beamSettleTimer.restart();
                                    updateBeams();
                                }

                                Timer {
                                    id: beamSettleTimer
                                    interval: 1200
                                    repeat: false
                                    running: true
                                    onTriggered: {
                                        nodeLinesCanvas.beamSettling = false;
                                        nodeLinesCanvas.updateBeams();
                                    }
                                }

                                Connections {
                                    target: popupWindowRoot
                                    function onGlobalOrbitAngleChanged() {
                                        if (!nodeLinesCanvas.beamSettling) nodeLinesCanvas.updateBeams();
                                    }
                                    function onActiveModeChanged() { nodeLinesCanvas.pokeBeamTrack(); }
                                    function onActiveCoreCountChanged() { nodeLinesCanvas.pokeBeamTrack(); }
                                    function onShowInfoViewChanged() { nodeLinesCanvas.pokeBeamTrack(); }
                                }

                                Connections {
                                    target: popupWindowRoot.orbitModel
                                    function onCountChanged() { nodeLinesCanvas.pokeBeamTrack(); }
                                }

                                Component.onCompleted: pokeBeamTrack()

                                FrameAnimation {
                                    running: popupWindowRoot.visible && beamHost.beamOpacity > 0.01 && (nodeLinesCanvas.beamSettling || popupWindowRoot.introState < 0.999 || (popupWindowRoot.multiTransitionState > 0.001 && popupWindowRoot.multiTransitionState < 0.999))
                                    onTriggered: nodeLinesCanvas.updateBeams()
                                }

                                fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/vfx/node_beams_clipped.frag.qsb"
                            }
                        }
                    }
                }

                NetworkCoreLayer {
                    id: coreLayer
                    window: popupWindowRoot
                }

                NetworkCardLayer {
                    id: cardLayer
                    window: popupWindowRoot
                    orbitContainer: coreLayer
                    coreRepeater: coreLayer.repeater
                }

                NetworkControls {
                    window: popupWindowRoot
                }
            }

            Loader {
                anchors.fill: parent
                active: Festive.decorations
                sourceComponent: Component {
                    NetworkChristmasOver {
                        window: popupWindowRoot
                    }
                }
            }
        }
    }
}
