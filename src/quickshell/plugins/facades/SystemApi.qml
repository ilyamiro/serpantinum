import QtQuick
import Quickshell.Services.UPower
import "../../"

QtObject {
    readonly property int cpu: SysData.cpu
    readonly property int ram: SysData.ramPercent
    readonly property real ramGb: SysData.ramGb
    readonly property int temp: SysData.temp
    readonly property int disk: SysData.diskPercent
    readonly property real netRx: SysData.netRx
    readonly property real netTx: SysData.netTx
    readonly property int uptime: SystemInfo.uptimeSeconds
    readonly property string hostname: SystemInfo.hostname
    readonly property string username: SystemInfo.username
    readonly property string avatar: SystemInfo.avatarPath
    readonly property int battery: UPower.displayDevice && UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery ? Math.round(UPower.displayDevice.percentage * 100) : -1
    readonly property bool charging: !!(UPower.displayDevice && UPower.displayDevice.ready && (UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged))

    Component.onCompleted: {
        SysData.subscribe();
        SystemInfo.registerUptime();
    }

    Component.onDestruction: {
        SysData.unsubscribe();
        SystemInfo.unregisterUptime();
    }
}
