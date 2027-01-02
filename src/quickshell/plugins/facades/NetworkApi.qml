import QtQuick
import Quickshell.Bluetooth
import Quickshell.Networking
import "../../"

QtObject {
    id: root

    function wifiDevice() {
        if (!Networking || !Networking.devices) return null;
        let devs = Networking.devices.values || [];
        for (let i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].type === DeviceType.Wifi) return devs[i];
        }
        return null;
    }

    function connectedWifi() {
        let dev = wifiDevice();
        if (!dev || !dev.networks) return null;
        let nets = dev.networks.values || [];
        for (let i = 0; i < nets.length; i++) {
            if (nets[i] && nets[i].connected) return nets[i];
        }
        return null;
    }

    function anyDeviceConnected() {
        if (!Networking || !Networking.devices) return false;
        let devs = Networking.devices.values || [];
        for (let i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].connected) return true;
        }
        return false;
    }

    readonly property bool wifiEnabled: Networking ? Networking.wifiEnabled === true : false
    readonly property bool connected: anyDeviceConnected()
    readonly property string ssid: {
        let net = connectedWifi();
        return net ? String(net.name || net.ssid || "") : "";
    }
    readonly property bool bluetoothEnabled: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled === true : false
}
