pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Item {
    id: root

    signal settingsChanged()

    property var defaultDisplaySettings: ({ "monitors": {} })
    property var pendingTargets: ({})
    property var appliedStates: ({})
    property var currentBatch: []
    property bool isBusy: false
    property bool initialSettingsApplied: false
    property int _stateRevision: 0

    readonly property bool anyEnabled: {
        let _rev = _stateRevision;
        let _raw = (typeof Config !== "undefined") ? Config.rawSettings : null;
        return isAnyEnabled();
    }

    onSettingsChanged: _stateRevision++

    function getCoordinates() {
        if (typeof Location !== "undefined" && Location.hasValidCoordinates) {
            return Location.coordinates;
        }
        let lat = 0;
        let lon = 0;
        let genSet = typeof Config !== "undefined" ? Config.getSetting("general", {}) : {};
        let loc = genSet.location || {};
        if (loc.latitude !== undefined) lat = Number(loc.latitude);
        if (loc.longitude !== undefined) lon = Number(loc.longitude);
        return { "lat": lat, "lon": lon };
    }

    function getSavedTemperature(monName) {
        if (typeof Config === "undefined") return 50;
        let ds = Config.getSetting("display", defaultDisplaySettings);
        if (!ds) return 50;
        if (monName && ds.monitors && ds.monitors[monName] && ds.monitors[monName].temperature !== undefined) {
            return ds.monitors[monName].temperature;
        }
        if (ds.temperature !== undefined) {
            return ds.temperature;
        }
        if (ds.monitors) {
            let keys = Object.keys(ds.monitors);
            for (let i = 0; i < keys.length; i++) {
                let m = ds.monitors[keys[i]];
                if (m && m.temperature !== undefined) {
                    return m.temperature;
                }
            }
        }
        return 50;
    }

    function getSavedAuto(monName) {
        if (typeof Config === "undefined") return false;
        let ds = Config.getSetting("display", defaultDisplaySettings);
        if (!ds) return false;
        if (monName && ds.monitors && ds.monitors[monName] && ds.monitors[monName].auto !== undefined) {
            return ds.monitors[monName].auto;
        }
        if (ds.auto !== undefined) {
            return ds.auto;
        }
        if (ds.monitors) {
            let keys = Object.keys(ds.monitors);
            for (let i = 0; i < keys.length; i++) {
                let m = ds.monitors[keys[i]];
                if (m && m.auto !== undefined) {
                    return m.auto;
                }
            }
        }
        return false;
    }

    function kelvinFromTemp(temp) {
        let t = (temp !== undefined && temp !== null) ? Number(temp) : 50;
        if (t >= 1000) {
            return Math.min(Math.max(Math.round(t), 1000), 10000);
        }
        return Math.round(6500 - (t / 100) * (6500 - 2500));
    }

    function scheduleNext() {
        if (isBusy || runnerProcess.running || retryTimer.running) return;

        let keys = Object.keys(pendingTargets);
        if (keys.length === 0) return;

        let scriptPath = (typeof Caching !== "undefined" && Caching.serpantinumDir)
            ? Caching.serpantinumDir + "/scripts/gamma.sh"
            : "";

        if (!scriptPath) {
            let resolved = Qt.resolvedUrl("../../../scripts/gamma.sh").toString();
            if (resolved.indexOf("file://") === 0) {
                resolved = resolved.substring(7);
            }
            scriptPath = resolved;
        }

        if (!scriptPath) {
            retryTimer.interval = 100;
            retryTimer.restart();
            return;
        }

        let batch = [];
        let specs = [];
        for (let i = 0; i < keys.length; i++) {
            let key = keys[i];
            let target = pendingTargets[key];
            delete pendingTargets[key];
            if (!target) continue;
            batch.push({ "key": key, "target": target });
            let prefix = target.monName ? (target.monName + "=") : "";
            if (target.enabled) {
                let kelvin = kelvinFromTemp(target.temp);
                if (target.autoMode) {
                    specs.push(prefix + "auto:6500:" + kelvin.toString());
                } else {
                    specs.push(prefix + kelvin.toString());
                }
            } else {
                specs.push(prefix + "reset");
            }
        }
        if (batch.length === 0) return;

        currentBatch = batch;
        isBusy = true;

        let coords = getCoordinates();
        let cmd = ["bash", scriptPath, "apply", coords.lat.toString(), coords.lon.toString()].concat(specs);

        runnerProcess.command = cmd;
        runnerProcess.running = true;
    }

    function onJobFinished(exitCode) {
        isBusy = false;
        let finishedBatch = currentBatch || [];
        currentBatch = [];
        if (finishedBatch.length === 0) {
            scheduleNext();
            return;
        }

        if (exitCode !== 0) {
            let shouldRetry = false;
            for (let i = 0; i < finishedBatch.length; i++) {
                let item = finishedBatch[i];
                let job = item.target;
                let key = item.key;
                if (job.retries > 0) {
                    job.retries -= 1;
                    if (!pendingTargets[key]) {
                        pendingTargets[key] = job;
                    }
                    shouldRetry = true;
                } else {
                    delete appliedStates[key];
                }
            }
            if (shouldRetry) {
                retryTimer.interval = 200;
                retryTimer.restart();
                return;
            }
        }

        scheduleNext();
    }

    Process {
        id: runnerProcess
        running: false
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: function(exitCode) {
            root.onJobFinished(exitCode);
        }
    }

    Timer {
        id: retryTimer
        interval: 200
        repeat: false
        onTriggered: root.scheduleNext()
    }

    function isConnected(monName) {
        if (!monName || typeof Quickshell === "undefined" || !Quickshell.screens || Quickshell.screens.length === 0) return true;
        for (let i = 0; i < Quickshell.screens.length; i++) {
            if (Quickshell.screens[i] && Quickshell.screens[i].name === monName) return true;
        }
        return false;
    }

    function queueApply(monName, enabled, temp, autoMode) {
        if (!isConnected(monName)) return false;
        let key = monName || "global";
        let normEn = !!enabled;
        let normAu = !!autoMode;
        let normTemp = normAu ? 100 : ((temp !== undefined && temp !== null) ? Number(temp) : getSavedTemperature(monName));

        let prev = appliedStates[key];
        if (prev && prev.enabled === normEn && prev.temp === normTemp && prev.autoMode === normAu) {
            return false;
        }

        appliedStates[key] = {
            "enabled": normEn,
            "temp": normTemp,
            "autoMode": normAu
        };

        pendingTargets[key] = {
            "monName": monName || "",
            "enabled": normEn,
            "temp": normTemp,
            "autoMode": normAu,
            "retries": 3
        };
        return true;
    }

    function apply(monName, enabled, temp, autoMode) {
        if (queueApply(monName, enabled, temp, autoMode)) {
            scheduleNext();
        }
    }

    function applyForMonitor(monName) {
        if (!monName) return;
        let ds = typeof Config !== "undefined" ? Config.getSetting("display", defaultDisplaySettings) : defaultDisplaySettings;
        let mSet = (ds && ds.monitors && ds.monitors[monName]) ? ds.monitors[monName] : {};
        let isEn = mSet.enabled !== undefined ? mSet.enabled : false;
        let isAu = mSet.auto !== undefined ? mSet.auto : false;
        let temp = mSet.temperature !== undefined ? mSet.temperature : getSavedTemperature(monName);
        apply(monName, isEn, temp, isAu);
    }

    function setEnabled(monName, enabled) {
        if (typeof enabled === "undefined" && typeof monName === "boolean") {
            enabled = monName;
            monName = "";
        }
        if (!monName) {
            let temp = getSavedTemperature("");
            let autoMode = getSavedAuto("");
            if (typeof Config !== "undefined") {
                let current = Config.getSetting("display", defaultDisplaySettings);
                current.enabled = enabled;
                if (current.monitors) {
                    let keys = Object.keys(current.monitors);
                    for (let i = 0; i < keys.length; i++) {
                        current.monitors[keys[i]].enabled = enabled;
                        let mTemp = current.monitors[keys[i]].temperature !== undefined ? current.monitors[keys[i]].temperature : temp;
                        let mAuto = current.monitors[keys[i]].auto !== undefined ? current.monitors[keys[i]].auto : autoMode;
                        queueApply(keys[i], enabled, mTemp, mAuto);
                    }
                }
                Config.setSetting("display", current);
            }
            queueApply("", enabled, temp, autoMode);
            scheduleNext();
            root.settingsChanged();
            return;
        }
        updateMonitorSetting(monName, "enabled", enabled);
    }

    function setAuto(monName, autoMode) {
        if (typeof autoMode === "undefined" && typeof monName === "boolean") {
            autoMode = monName;
            monName = "";
        }
        if (!monName) {
            let temp = getSavedTemperature("");
            let anyEnabled = isAnyEnabled();
            if (typeof Config !== "undefined") {
                let current = Config.getSetting("display", defaultDisplaySettings);
                current.auto = autoMode;
                if (current.monitors) {
                    let keys = Object.keys(current.monitors);
                    for (let i = 0; i < keys.length; i++) {
                        current.monitors[keys[i]].auto = autoMode;
                        let mEn = current.monitors[keys[i]].enabled !== undefined ? current.monitors[keys[i]].enabled : anyEnabled;
                        let mTemp = current.monitors[keys[i]].temperature !== undefined ? current.monitors[keys[i]].temperature : temp;
                        queueApply(keys[i], mEn, mTemp, autoMode);
                    }
                }
                Config.setSetting("display", current);
            }
            queueApply("", anyEnabled, temp, autoMode);
            scheduleNext();
            root.settingsChanged();
            return;
        }
        updateMonitorSetting(monName, "auto", autoMode);
    }

    function setTemperature(monName, temp) {
        if (typeof temp === "undefined" && (typeof monName === "number" || typeof monName === "string")) {
            temp = monName;
            monName = "";
        }
        let numTemp = Number(temp);
        if (!monName) {
            let autoMode = getSavedAuto("");
            let anyEnabled = isAnyEnabled();
            if (typeof Config !== "undefined") {
                let current = Config.getSetting("display", defaultDisplaySettings);
                current.temperature = numTemp;
                if (current.monitors) {
                    let keys = Object.keys(current.monitors);
                    for (let i = 0; i < keys.length; i++) {
                        current.monitors[keys[i]].temperature = numTemp;
                        let mEn = current.monitors[keys[i]].enabled !== undefined ? current.monitors[keys[i]].enabled : anyEnabled;
                        let mAuto = current.monitors[keys[i]].auto !== undefined ? current.monitors[keys[i]].auto : autoMode;
                        queueApply(keys[i], mEn, numTemp, mAuto);
                    }
                }
                Config.setSetting("display", current);
            }
            queueApply("", anyEnabled, numTemp, autoMode);
            scheduleNext();
            root.settingsChanged();
            return;
        }
        updateMonitorSetting(monName, "temperature", numTemp);
    }

    function reset(monName) {
        let key = monName || "global";
        let prev = appliedStates[key];
        if (prev && !prev.enabled) {
            return;
        }
        let temp = getSavedTemperature(monName);
        appliedStates[key] = {
            "enabled": false,
            "temp": temp,
            "autoMode": false
        };
        pendingTargets[key] = {
            "monName": monName || "",
            "enabled": false,
            "temp": temp,
            "autoMode": false,
            "retries": 3
        };
        scheduleNext();
        root.settingsChanged();
    }

    function isAnyEnabled() {
        if (typeof Config === "undefined") return false;
        let ds = Config.getSetting("display", defaultDisplaySettings);
        if (ds && ds.enabled) return true;
        if (!ds || !ds.monitors) return false;
        let keys = Object.keys(ds.monitors);
        for (let i = 0; i < keys.length; i++) {
            let m = ds.monitors[keys[i]];
            if (m && m.enabled) return true;
        }
        return false;
    }

    function toggleAll() {
        let target = !root.isAnyEnabled();
        let monNames = [];
        let hasConfig = typeof Config !== "undefined" && typeof Config.getSetting === "function";
        let current = hasConfig ? Config.getSetting("display", defaultDisplaySettings) : ({ "monitors": {} });
        if (!current || typeof current !== "object") current = ({ "monitors": {} });
        if (!current.monitors || typeof current.monitors !== "object") current.monitors = {};

        for (let m in current.monitors) {
            if (monNames.indexOf(m) === -1) {
                monNames.push(m);
            }
        }
        if (typeof Quickshell !== "undefined" && Quickshell.screens) {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                let scr = Quickshell.screens[i];
                if (scr && scr.name && monNames.indexOf(scr.name) === -1) {
                    monNames.push(scr.name);
                }
            }
        }
        if (monNames.length > 0) {
            let changed = false;
            if (current.enabled !== undefined && current.enabled !== target) {
                current.enabled = target;
                changed = true;
            }
            for (let i = 0; i < monNames.length; i++) {
                let m = monNames[i];
                if (!current.monitors[m] || typeof current.monitors[m] !== "object") {
                    current.monitors[m] = {};
                }
                if (current.monitors[m].enabled !== target) {
                    current.monitors[m].enabled = target;
                    changed = true;
                }
            }
            if (hasConfig && changed) {
                Config.setSetting("display", current);
            }

            if (!target) {
                let fallbackTemp = getSavedTemperature("");
                let anyConnectedReset = false;
                for (let i = 0; i < monNames.length; i++) {
                    let m = monNames[i];
                    if (!isConnected(m)) continue;
                    let mSet = current.monitors[m] || {};
                    let mTemp = mSet.temperature !== undefined ? Number(mSet.temperature) : fallbackTemp;
                    let prev = appliedStates[m];
                    if (!prev || prev.enabled) {
                        anyConnectedReset = true;
                    }
                    appliedStates[m] = {
                        "enabled": false,
                        "temp": mTemp,
                        "autoMode": false
                    };
                    delete pendingTargets[m];
                }
                let prevGlobal = appliedStates["global"];
                if (anyConnectedReset || !prevGlobal || prevGlobal.enabled) {
                    appliedStates["global"] = {
                        "enabled": false,
                        "temp": fallbackTemp,
                        "autoMode": false
                    };
                    pendingTargets["global"] = {
                        "monName": "",
                        "enabled": false,
                        "temp": fallbackTemp,
                        "autoMode": false,
                        "retries": 3
                    };
                    scheduleNext();
                }
            } else {
                let fallbackTemp = getSavedTemperature("");
                delete pendingTargets["global"];
                for (let i = 0; i < monNames.length; i++) {
                    let m = monNames[i];
                    let mSet = current.monitors[m] || {};
                    let isAu = mSet.auto !== undefined ? Boolean(mSet.auto) : false;
                    let mTemp = mSet.temperature !== undefined ? Number(mSet.temperature) : fallbackTemp;
                    queueApply(m, true, mTemp, isAu);
                }
                scheduleNext();
            }
            root.settingsChanged();
        } else {
            setEnabled("", target);
        }
        return target;
    }

    function updateMonitorSetting(monName, key, value) {
        if (!monName || typeof Config === "undefined") return;
        let current = Config.getSetting("display", defaultDisplaySettings);
        if (!current.monitors) current.monitors = {};
        if (!current.monitors[monName]) current.monitors[monName] = {};

        if (current.monitors[monName][key] === value) return;

        current.monitors[monName][key] = value;
        Config.setSetting("display", current);

        let mSet = current.monitors[monName];
        let isEn = mSet.enabled !== undefined ? mSet.enabled : false;
        let isAu = mSet.auto !== undefined ? mSet.auto : false;
        let temp = mSet.temperature !== undefined ? mSet.temperature : getSavedTemperature(monName);

        apply(monName, isEn, temp, isAu);
        root.settingsChanged();
    }

    function applyAll() {
        if (typeof Config === "undefined") return;
        let ds = Config.getSetting("display", defaultDisplaySettings);
        if (!ds) return;

        if (ds.monitors && Object.keys(ds.monitors).length > 0) {
            let keys = Object.keys(ds.monitors);
            for (let i = 0; i < keys.length; i++) {
                let mName = keys[i];
                let mSet = ds.monitors[mName];
                if (mSet) {
                    let isEn = mSet.enabled !== undefined ? mSet.enabled : false;
                    let isAu = mSet.auto !== undefined ? mSet.auto : false;
                    let temp = mSet.temperature !== undefined ? mSet.temperature : getSavedTemperature(mName);
                    let prev = appliedStates[mName];

                    if (isEn || (prev && prev.enabled)) {
                        queueApply(mName, isEn, temp, isAu);
                    }
                }
            }
            scheduleNext();
        } else if (ds.enabled !== undefined) {
            let temp = ds.temperature !== undefined ? ds.temperature : getSavedTemperature("");
            let autoMode = ds.auto !== undefined ? ds.auto : false;
            apply("", ds.enabled, temp, autoMode);
        }
        root.settingsChanged();
    }

    function ensureInitialApply() {
        if (typeof Config === "undefined") return;
        let ds = Config.getSetting("display", null);
        if (!ds) return;
        if ((!ds.monitors || Object.keys(ds.monitors).length === 0) && ds.enabled === undefined) return;
        root.initialSettingsApplied = true;
        root.applyAll();
    }

    function applyAllAutoOnly() {
        if (typeof Config === "undefined") return;
        let ds = Config.getSetting("display", defaultDisplaySettings);
        if (!ds || !ds.monitors) return;
        let keys = Object.keys(ds.monitors);
        for (let i = 0; i < keys.length; i++) {
            let mName = keys[i];
            let mSet = ds.monitors[mName];
            if (mSet && mSet.enabled && mSet.auto) {
                let temp = mSet.temperature !== undefined ? mSet.temperature : getSavedTemperature(mName);
                let prev = appliedStates[mName];
                if (prev) delete appliedStates[mName];
                queueApply(mName, true, temp, true);
            }
        }
        scheduleNext();
    }

    Timer {
        id: locationDebounce
        interval: 5 * 60 * 1000
        repeat: false
        onTriggered: root.applyAllAutoOnly()
    }

    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsLoaded() {
            root.ensureInitialApply();
        }
    }

    Connections {
        target: typeof Location !== "undefined" ? Location : null
        ignoreUnknownSignals: true
        function onLocationUpdated() {
            locationDebounce.restart();
        }
    }

    Connections {
        target: typeof Quickshell !== "undefined" ? Quickshell : null
        ignoreUnknownSignals: true
        function onScreensChanged() {
            root.appliedStates = ({});
            root.applyAll();
        }
    }

    Component.onCompleted: {
        root.ensureInitialApply();
    }
}
