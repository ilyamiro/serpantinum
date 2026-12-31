pragma Singleton
import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "../../"

RefCountedService {
    id: root

    property int cpu: 0
    property int gpu: 0
    readonly property string gpuWatchScript: Caching.serpantinumDir + "/scripts/gpu_watch.py"
    property int ramPercent: 0
    property real ramGb: 0.0
    property int temp: 0
    property real netRx: 0
    property real netTx: 0
    property int diskPercent: 0
    property real diskGb: 0.0
    property real diskTotalGb: 0.0

    readonly property int historySize: 64
    property var historyUsers: ({})

    readonly property bool isDesktop: UPower.displayDevice.ready ? !UPower.displayDevice.isLaptopBattery : SystemInfo.isDesktop
    readonly property int batteryCapacity: UPower.displayDevice.ready ? Math.round(UPower.displayDevice.percentage * 100) : 0
    readonly property bool isCharging: UPower.displayDevice.ready && (UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged)
    readonly property string batteryStatus: {
        if (!UPower.displayDevice.ready) return "Unknown";
        switch (UPower.displayDevice.state) {
            case UPowerDeviceState.FullyCharged: return "Fully Charged";
            case UPowerDeviceState.Charging: return "Charging";
            case UPowerDeviceState.Discharging: return "Discharging";
            default: return "Unknown";
        }
    }
    readonly property string batteryIcon: isCharging ? "󰂄" : (batteryCapacity > 20 ? "󰁹" : "󰂃")
    readonly property bool onBattery: UPower.displayDevice.ready && UPower.displayDevice.state === UPowerDeviceState.Discharging

    property bool netPrimed: false
    property bool _restartingStream: false

    onActivated: {
        root.netPrimed = false;
    }

    function formatGb(gb) {
        const units = "GTPEZY";
        let i = 0;
        while (gb >= 1023.95 && i < units.length - 1) {
            gb /= 1024;
            i++;
        }
        return gb.toFixed(1) + units[i];
    }

    function pushHistory(list, value) {
        let next = list.length >= root.historySize ? list.slice(1) : list.slice();
        next.push(isNaN(value) ? 0 : Number(value));
        return next;
    }

    function historyFor(interval) {
        for (let i = 0; i < historyTracks.count; i++) {
            let track = historyTracks.objectAt(i);
            if (track && track.interval === interval) return track;
        }
        return null;
    }

    function acquireHistory(interval) {
        let users = root.historyUsers[interval] || 0;
        if (users === 0) {
            let exists = false;
            for (let i = 0; i < historyModel.count; i++) {
                if (historyModel.get(i).interval === interval) exists = true;
            }
            if (!exists) historyModel.append({ interval: interval });
        }
        root.historyUsers[interval] = users + 1;
    }

    function releaseHistory(interval) {
        root.historyUsers[interval] = Math.max(0, (root.historyUsers[interval] || 0) - 1);
        if (root.historyUsers[interval] === 0) historyPruneTimer.restart();
    }

    ListModel {
        id: historyModel
    }

    Timer {
        id: historyPruneTimer
        interval: 3000
        onTriggered: {
            for (let i = historyModel.count - 1; i >= 0; i--) {
                let interval = historyModel.get(i).interval;
                if (!root.historyUsers[interval]) {
                    delete root.historyUsers[interval];
                    historyModel.remove(i);
                }
            }
        }
    }

    Instantiator {
        id: historyTracks
        model: historyModel

        delegate: QtObject {
            id: track
            required property int interval
            property var cpu: []
            property var gpu: []
            property var ramPercent: []
            property var ramGb: []
            property var temp: []
            property bool legacy: false
            property bool answered: false

            function pushObject(u) {
                if (!u) return;
                track.answered = true;
                if (Array.isArray(u.cpu)) {
                    track.cpu = u.cpu;
                    track.gpu = track.gpu.length > 0 ? root.pushHistory(track.gpu, root.gpu) : [root.gpu];
                    track.ramPercent = u.ramPercent;
                    track.ramGb = u.ramGb;
                    track.temp = u.temp;
                    return;
                }
                track.cpu = root.pushHistory(track.cpu, u.cpu);
                track.gpu = root.pushHistory(track.gpu, root.gpu);
                track.ramPercent = root.pushHistory(track.ramPercent, u.ramPercent);
                track.ramGb = root.pushHistory(track.ramGb, u.ramGb);
                track.temp = root.pushHistory(track.temp, u.temp);
            }

            property JsonStreamProcess proc: JsonStreamProcess {
                active: true
                command: track.legacy
                    ? ["serpantinum-core", "watch", "sysinfo", "--interval", String(track.interval)]
                    : ["serpantinum-core", "watch", "history", "--interval", String(track.interval), "--count", String(root.historySize)]
                messageHandler: function(data) { track.pushObject(data); }
                onExited: {
                    if (track.legacy || track.answered) return;
                    track.legacy = true;
                }
            }
        }
    }

    function applyUsageObject(u, withNet) {
        if (!u) return;
        root.cpu = u.cpu;
        root.ramPercent = u.ramPercent;
        root.ramGb = u.ramGb;
        root.temp = u.temp;
        if (withNet) {
            if (root.netPrimed) {
                root.netRx = u.netRx || 0;
                root.netTx = u.netTx || 0;
            }
            root.netPrimed = true;
        }
        root.diskPercent = u.diskPercent;
        root.diskGb = u.diskUsedGb;
        root.diskTotalGb = u.diskTotalGb;
    }

    function applyUsage(text, withNet) {
        text = text ? text.trim() : "";
        if (!text) return;

        let u;
        try {
            u = JSON.parse(text);
        } catch (e) {
            return;
        }
        root.applyUsageObject(u, withNet);
    }

    function prewarm() {
        if (!fetchProc.running) {
            fetchProc.running = true;
        }
        if (!gpuFetchProc.running) {
            gpuFetchProc.running = true;
        }
    }

    property int streamInterval: root.onBattery ? 4 : 2
    onStreamIntervalChanged: {
        if (root.active) {
            root._restartingStream = true;
            Qt.callLater(function() {
                root._restartingStream = false;
            });
        }
    }

    JsonStreamProcess {
        id: streamProc
        active: root.active && !root._restartingStream
        command: ["serpantinum-core", "watch", "sysinfo", "--interval", String(root.streamInterval)]
        messageHandler: function(data) { root.applyUsageObject(data, true); }
    }

    JsonStreamProcess {
        id: gpuStreamProc
        active: (root.active || historyModel.count > 0) && !root._restartingStream
        command: ["python3", "-I", "-u", root.gpuWatchScript, "--interval", String(root.streamInterval)]
        messageHandler: function(data) {
            if (data && data.gpu !== undefined) root.gpu = Number(data.gpu) || 0;
        }
    }

    Process {
        id: gpuFetchProc
        running: false
        command: ["python3", "-I", root.gpuWatchScript, "--once"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(this.text.trim());
                    if (d && d.gpu !== undefined) root.gpu = Number(d.gpu) || 0;
                } catch (e) {}
            }
        }
    }

    Process {
        id: fetchProc
        running: false
        command: ["serpantinum-core", "sysinfo"]
        stdout: StdioCollector {
            onStreamFinished: root.applyUsage(this.text, false)
        }
    }
}
