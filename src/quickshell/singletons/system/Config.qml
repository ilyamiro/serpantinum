pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Item {
    id: config

    readonly property string homeDir: Caching.home
    readonly property string userConfigDir: Caching.configDir
    readonly property string settingsJsonPath: Quickshell.env("QS_SETTINGS") ? Quickshell.env("QS_SETTINGS") : (userConfigDir + "/settings.json")

    property bool dataReady: false
    property bool _settingsMarked: false
    property var rawSettings: ({})
    readonly property var barMonitors: (rawSettings && rawSettings.bar && Array.isArray(rawSettings.bar.monitors)) ? rawSettings.bar.monitors : null
    readonly property bool autoUpdate: Boolean(_resolveSetting("general.autoUpdate", true))
    property bool isWriting: false
    property bool parseFailed: false
    property var pendingPayload: null
    property var _debouncedPayload: null
    property string lastWrittenContent: ""

    onDataReadyChanged: {
        if (dataReady && !_settingsMarked) {
            _settingsMarked = true;
            StartupPerf.mark("settingsReady");
        }
    }

    function isBarEnabledOnScreen(screen) {
        let monitors = config.barMonitors;
        if (!Array.isArray(monitors)) return true;
        let name = (typeof screen === "string") ? screen : (screen && screen.name ? screen.name : "");
        if (!name) return false;
        return monitors.indexOf(name) !== -1;
    }

    readonly property string writerScript:
        'target="$(readlink -f "$1" 2>/dev/null)"\n' +
        '[ -n "$target" ] && [ -w "$(dirname "$target")" ] || target="$1"\n' +
        'broken="$1.broken" keep="$2"\n' +
        'shift 2\n' +
        'dir="$(dirname "$target")"\n' +
        'mkdir -p "$dir" || exit 1\n' +
        'tmp="$dir/.settings_tmp_$$\"\n' +
        'trap \'rm -f "$tmp"\' EXIT INT TERM HUP\n' +
        '{ printf "%s" "$@" && echo; } > "$tmp" || exit 1\n' +
        'if [ -s "$tmp" ]; then\n' +
        '  chmod 644 "$tmp" 2>/dev/null || true\n' +
        '  [ "$keep" = 1 ] && cp "$target" "$broken"\n' +
        '  mv "$tmp" "$target"\n' +
        'fi\n'

    function writerCommand(str) {
        let keep = parseFailed ? "1" : "0";
        parseFailed = false;
        return ["bash", "-c", writerScript, "_", settingsJsonPath, keep].concat(str.match(/[\s\S]{1,30000}/gu));
    }

    signal settingsLoaded()

    function areEqual(a, b) {
        if (a === b) return true;
        if (a === null || b === null || typeof a !== "object" || typeof b !== "object") return false;
        if (Array.isArray(a) !== Array.isArray(b)) return false;
        let keysA = Object.keys(a);
        let keysB = Object.keys(b);
        if (keysA.length !== keysB.length) return false;
        for (let i = 0; i < keysA.length; i++) {
            let k = keysA[i];
            if (!Object.prototype.hasOwnProperty.call(b, k)) return false;
            if (!areEqual(a[k], b[k])) return false;
        }
        return true;
    }

    function setNestedValue(obj, path, value) {
        let parts = typeof path === "string" ? path.split(".") : [path];
        let cur = obj;
        for (let i = 0; i < parts.length - 1; i++) {
            let p = parts[i];
            if (!cur[p] || typeof cur[p] !== "object") {
                cur[p] = {};
            }
            cur = cur[p];
        }
        cur[parts[parts.length - 1]] = value;
    }

    function cloneValue(val) {
        if (val === null || typeof val !== "object") return val;
        if (Array.isArray(val)) {
            let arr = new Array(val.length);
            for (let i = 0; i < val.length; i++) {
                let item = val[i];
                arr[i] = (item === undefined || typeof item === "function") ? null : cloneValue(item);
            }
            return arr;
        }
        let obj = {};
        for (let k in val) {
            if (Object.prototype.hasOwnProperty.call(val, k)) {
                let v = val[k];
                if (v !== undefined && typeof v !== "function") obj[k] = cloneValue(v);
            }
        }
        return obj;
    }

    function _resolveSetting(key, fallbackValue) {
        if (!rawSettings || typeof rawSettings !== "object") {
            return fallbackValue;
        }
        if (Object.prototype.hasOwnProperty.call(rawSettings, key) && rawSettings[key] !== undefined && rawSettings[key] !== null) {
            return rawSettings[key];
        }
        if (typeof key === "string" && key.indexOf(".") !== -1) {
            let parts = key.split(".");
            let cur = rawSettings;
            for (let i = 0; i < parts.length; i++) {
                if (cur && typeof cur === "object" && Object.prototype.hasOwnProperty.call(cur, parts[i])) {
                    cur = cur[parts[i]];
                } else {
                    return fallbackValue;
                }
            }
            return (cur !== undefined && cur !== null) ? cur : fallbackValue;
        }
        return fallbackValue;
    }

    function peekSetting(key, fallbackValue) {
        return _resolveSetting(key, fallbackValue);
    }

    function getSetting(key, fallbackValue) {
        let val = _resolveSetting(key, fallbackValue);
        if (val !== null && typeof val === "object") {
            return cloneValue(val);
        }
        return val;
    }

    function setSetting(key, value) {
        let obj = {};
        obj[key] = value;
        updateJsonBulk(obj);
    }

    function updateJsonBulk(dataObj) {
        let next = cloneValue(rawSettings || {});
        for (let key in dataObj) {
            let val = dataObj[key];
            let clonedVal = (val !== null && typeof val === "object") ? cloneValue(val) : val;
            if (typeof key === "string" && key.indexOf(".") !== -1) {
                setNestedValue(next, key, clonedVal);
            } else {
                next[key] = clonedVal;
            }
        }
        if (areEqual(rawSettings, next)) return;
        rawSettings = next;
        scheduleWrite(next);
    }

    function replaceSettings(settingsObj) {
        if (!settingsObj || typeof settingsObj !== "object") return;
        let next = cloneValue(settingsObj);
        if (areEqual(rawSettings, next)) return;
        rawSettings = next;
        writeDebounceTimer.stop();
        _debouncedPayload = null;
        dispatchWrite(next);
    }

    function scheduleWrite(settingsObj) {
        _debouncedPayload = cloneValue(settingsObj);
        writeDebounceTimer.restart();
    }

    function flushWrite() {
        writeDebounceTimer.stop();
        if (_debouncedPayload === null) return;
        let next = _debouncedPayload;
        _debouncedPayload = null;
        dispatchWrite(next);
    }

    Timer {
        id: writeDebounceTimer
        interval: 200
        repeat: false
        onTriggered: config.flushWrite()
    }

    function dispatchWrite(settingsObj) {
        if (isWriting) {
            pendingPayload = cloneValue(settingsObj);
            return;
        }
        let str = JSON.stringify(settingsObj, null, 2);
        if (str === lastWrittenContent) {
            return;
        }
        isWriting = true;
        lastWrittenContent = str;
        writerProc.command = writerCommand(str);
        writerProc.running = true;
    }

    Process {
        id: writerProc
        command: []
        onExited: function(exitCode, exitStatus) {
            config.isWriting = false;
            if (config.pendingPayload !== null) {
                let next = config.pendingPayload;
                config.pendingPayload = null;
                config.dispatchWrite(next);
            } else if (!writeDebounceTimer.running && config._debouncedPayload === null) {
                config.settingsLoaded();
            }
        }
    }

    FileView {
        id: settingsWatcher
        path: config.settingsJsonPath
        watchChanges: true
        onFileChanged: reload()

        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) config.dataReady = true;
        }

        onLoaded: {
            try {
                let raw = typeof text === "function" ? text() : text;
                if (typeof raw === "string") {
                    let trimmed = raw.trim();
                    if (config.isWriting || config.pendingPayload !== null || writeDebounceTimer.running || config._debouncedPayload !== null) {
                        config.dataReady = true;
                        return;
                    }

                    if (trimmed === config.lastWrittenContent.trim()) {
                        config.parseFailed = false;
                        config.dataReady = true;
                        return;
                    }
                    if (trimmed.length > 0) {
                        let parsed = JSON.parse(trimmed);
                        config.parseFailed = false;
                        if (parsed && typeof parsed === "object") {
                            config.lastWrittenContent = JSON.stringify(parsed, null, 2);
                            if (!config.areEqual(config.rawSettings, parsed)) {
                                config.rawSettings = parsed;
                                config.settingsLoaded();
                            }
                        }
                    }
                }
            } catch (e) {
                config.parseFailed = true;
                console.warn("Config: settings.json is not valid JSON, it will be kept as settings.json.broken", e);
            }
            config.dataReady = true;
        }
    }

    Component.onCompleted: {
        if (settingsWatcher.path) {
            settingsWatcher.reload();
        }
    }

    function flushOnExit() {
        writeDebounceTimer.stop();
        if (!dataReady) return;
        let targetObj = _debouncedPayload !== null ? _debouncedPayload : (pendingPayload !== null ? pendingPayload : rawSettings);
        let str = JSON.stringify(targetObj, null, 2);
        if (_debouncedPayload === null && pendingPayload === null && (str === lastWrittenContent || (lastWrittenContent === "" && str === "{}"))) return;
        _debouncedPayload = null;
        pendingPayload = null;
        lastWrittenContent = str;
        Quickshell.execDetached(writerCommand(str));
    }

    Component.onDestruction: flushOnExit()
}
