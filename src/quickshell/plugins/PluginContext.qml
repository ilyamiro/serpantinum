import QtQuick
import Quickshell
import Quickshell.Io
import "../"
import "Permissions.js" as Permissions
import "PluginUtil.js" as Util

Scope {
    id: root

    property string pluginId: ""
    property var manifest: ({})
    property string rootPath: ""
    property var revoked: []
    property var settingsData: ({})
    property var ipcObjects: []
    property var translations: ({ "en": {}, "lang": {} })
    property var logLines: []
    property var _f: ({})
    property var _main: null

    readonly property string id: pluginId
    readonly property string name: _resolve(manifest.name, pluginId)
    readonly property string version: manifest.version ? String(manifest.version) : ""
    readonly property string path: rootPath
    readonly property string dir: Util.fileUrl(rootPath) + "/"
    readonly property string dataDir: Caching.pluginDataRoot + "/" + pluginId
    readonly property string cacheDir: Caching.pluginCacheRoot + "/" + pluginId
    readonly property string runDir: Caching.pluginRunRoot + "/" + pluginId
    readonly property string logPath: Caching.logDir + "/plugins/" + pluginId + ".log"
    readonly property var settings: settingsData
    readonly property var theme: ThemeBackend
    readonly property var main: _main
    readonly property var grantedList: {
        let wanted = Util.toArray(manifest.permissions);
        let blocked = Util.toArray(revoked);
        return wanted.filter(p => typeof p === "string" && Permissions.find(p) !== null && blocked.indexOf(p) < 0);
    }
    readonly property var permissions: ({
        "granted": grantedList,
        "has": function (p) { return grantedList.indexOf(p) >= 0; }
    })

    readonly property var media: _f.media || null
    readonly property var audio: _f.audio || null
    readonly property var system: _f.system || null
    readonly property var network: _f.network || null
    readonly property var weather: _f.weather || null
    readonly property var location: _f.location || null
    readonly property var compositor: _f.compositor || null
    readonly property var notifications: _f.notifications || null
    readonly property var clipboard: _f.clipboard || null
    readonly property var wallpaper: _f.wallpaper || null
    readonly property var themeControl: _f.themeControl || null
    readonly property var power: _f.power || null
    readonly property var shellSettings: _f.shellSettings || null

    readonly property var log: ({
        "info": function (msg) { root.writeLog("INFO", msg); },
        "warn": function (msg) { root.writeLog("WARN", msg); },
        "error": function (msg) { root.writeLog("ERROR", msg); }
    })

    readonly property var windows: ({
        "open": function (win) { PluginManager.windowAction(root.pluginId, win, "open"); },
        "close": function (win) { PluginManager.windowAction(root.pluginId, win, "close"); },
        "toggle": function (win) { PluginManager.windowAction(root.pluginId, win, "toggle"); },
        "isOpen": function (win) { return PluginManager.windowIsOpen(root.pluginId, win); }
    })

    readonly property var popups: ({
        "open": function (popup) { return PluginManager.popupAction(root.pluginId, popup, "open"); },
        "close": function (popup) { return PluginManager.popupAction(root.pluginId, popup, "close"); },
        "toggle": function (popup) { return PluginManager.popupAction(root.pluginId, popup, "toggle"); }
    })

    readonly property var facadeTable: ({
        "media": { "prop": "media", "file": "facades/MediaApi.qml" },
        "audio": { "prop": "audio", "file": "facades/AudioApi.qml" },
        "system": { "prop": "system", "file": "facades/SystemApi.qml" },
        "network": { "prop": "network", "file": "facades/NetworkApi.qml" },
        "weather": { "prop": "weather", "file": "facades/WeatherApi.qml" },
        "location": { "prop": "location", "file": "facades/LocationApi.qml" },
        "compositor": { "prop": "compositor", "file": "facades/CompositorApi.qml" },
        "notifications": { "prop": "notifications", "file": "facades/NotificationsApi.qml" },
        "clipboard": { "prop": "clipboard", "file": "facades/ClipboardApi.qml" },
        "wallpaper": { "prop": "wallpaper", "file": "facades/WallpaperApi.qml" },
        "theme-control": { "prop": "themeControl", "file": "facades/ThemeControlApi.qml" },
        "power": { "prop": "power", "file": "facades/PowerApi.qml" },
        "shell-settings": { "prop": "shellSettings", "file": "facades/ShellSettingsApi.qml" }
    })

    function _resolve(value, fallback) {
        if (typeof value !== "string" || value === "") return fallback;
        return value.charAt(0) === "@" ? t(value.slice(1), fallback) : value;
    }

    function _catalogue(lang) {
        let rel = typeof manifest.i18n === "string" && Util.safeRelative(manifest.i18n) ? manifest.i18n : "";
        return rel !== "" && lang !== "" ? rootPath + "/" + rel + "/" + lang + ".json" : "";
    }

    function _parse(view) {
        try {
            let text = view.text();
            return text ? JSON.parse(text) : {};
        } catch (e) {
            return {};
        }
    }

    function rebuildTranslations() {
        translations = { "en": _parse(enCatalogue), "lang": _parse(langCatalogue) };
    }

    function t(key, fallback) {
        let value = Util.lookup(translations.lang, key);
        if (value === null) value = Util.lookup(translations.en, key);
        if (value !== null) return value;
        return fallback !== undefined && fallback !== null ? String(fallback) : String(key);
    }

    function s(value) {
        return Scaler.s(value);
    }

    function setting(key, fallback) {
        let value = settings ? settings[key] : undefined;
        return value !== undefined ? value : fallback;
    }

    function setSetting(key, value) {
        let all = Config.getSetting("plugins", {});
        let entry = Object.assign({}, all[pluginId] || {});
        let next = Object.assign({}, entry.settings || {});
        next[key] = value;
        entry.settings = next;
        all[pluginId] = entry;
        Config.setSetting("plugins", all);
    }

    function _need(perm) {
        if (grantedList.indexOf(perm) >= 0) return true;
        writeLog("WARN", "permission " + perm + " not granted");
        return false;
    }

    function writeLog(level, msg) {
        let text = String(msg);
        let prefix = "[plugin:" + pluginId + "] ";
        if (level === "WARN") console.warn(prefix + text);
        else if (level === "ERROR") console.error(prefix + text);
        else console.log(prefix + text);
        let lines = logLines.concat([new Date().toISOString() + " " + level + " " + text]);
        logLines = lines.length > 500 ? lines.slice(lines.length - 500) : lines;
        flushTimer.restart();
    }

    function logText() {
        return logLines.join("\n");
    }

    function flushLog() {
        logFile.setText(logText() + "\n");
    }

    function prepare() {
        Quickshell.execDetached(["mkdir", "-p", dataDir, cacheDir, runDir, Caching.logDir + "/plugins"]);
        rebuildTranslations();
        syncFacades();
    }

    function shutdown() {
        flushTimer.stop();
        if (logLines.length > 0) flushLog();
        let current = _f;
        _f = ({});
        for (let key in current) if (current[key]) current[key].destroy();
    }

    function syncFacades() {
        let next = Object.assign({}, _f);
        for (let perm in facadeTable) {
            let entry = facadeTable[perm];
            let wanted = grantedList.indexOf(perm) >= 0;
            if (wanted && !next[entry.prop]) {
                let comp = Qt.createComponent(entry.file);
                if (comp.status === Component.Ready) {
                    next[entry.prop] = comp.createObject(root);
                } else {
                    writeLog("ERROR", "facade " + perm + " failed: " + comp.errorString());
                }
            } else if (!wanted && next[entry.prop]) {
                next[entry.prop].destroy();
                delete next[entry.prop];
            }
        }
        _f = next;
    }

    function attachMain(item) {
        _main = item;
    }

    function registerIpc(obj) {
        if (obj && ipcObjects.indexOf(obj) < 0) ipcObjects = ipcObjects.concat([obj]);
    }

    function unregisterIpc(obj) {
        ipcObjects = ipcObjects.filter(o => o !== obj);
    }

    function notify(summary, body, opts) {
        let cmd = [Caching.coreBinary, "notify", "--app", name];
        if (opts && opts.icon) cmd = cmd.concat(["--icon", String(opts.icon)]);
        Quickshell.execDetached(cmd.concat(["--", String(summary), body ? String(body) : ""]));
    }

    function openUrl(url) {
        Qt.openUrlExternally(url);
    }

    function fetch(url, opts, cb) {
        if (!_need("network")) return false;
        let options = opts || {};
        let xhr = new XMLHttpRequest();
        let finished = false;
        let timer = timerComp.createObject(root, { "interval": options.timeout > 0 ? options.timeout : 15000 });
        let finish = function (status, text) {
            if (finished) return;
            finished = true;
            timer.destroy();
            let json = null;
            try { json = JSON.parse(text); } catch (e) { json = null; }
            if (cb) cb(status, text, json);
        };
        timer.triggered.connect(function () {
            xhr.abort();
            finish(0, "");
        });
        xhr.onreadystatechange = function () {
            if (xhr.readyState === XMLHttpRequest.DONE) finish(xhr.status, xhr.responseText);
        };
        xhr.open(options.method || "GET", url);
        let headers = options.headers || {};
        for (let h in headers) xhr.setRequestHeader(h, String(headers[h]));
        timer.start();
        xhr.send(options.body !== undefined ? options.body : null);
        return true;
    }

    function _run(argv, cb) {
        let proc = runComp.createObject(root, { "command": argv, "callback": cb });
        proc.running = true;
    }

    function exec(argv, cb) {
        if (!_need("exec")) return false;
        _run(argv, cb ? (code, out, err) => cb(code, out, err) : null);
        return true;
    }

    function ipcCall(target, fn, args, cb) {
        if (!_need("ipc")) return false;
        let mainQml = Quickshell.env("MAIN_QML") ? Quickshell.env("MAIN_QML") : (Caching.qsDir + "/Shell.qml");
        let argv = ["quickshell", "-p", mainQml, "ipc", "call", String(target), String(fn)].concat((args || []).map(a => String(a)));
        _run(argv, (code, out, err) => {
            if (cb) cb(code === 0, code === 0 ? out.trim() : (err.trim() !== "" ? err.trim() : out.trim()));
        });
        return true;
    }

    onGrantedListChanged: syncFacades()

    Component {
        id: timerComp
        Timer {
            repeat: false
        }
    }

    Component {
        id: runComp
        Process {
            id: proc
            property var callback: null
            property int code: -1
            property bool exited: false
            property int streamsDone: 0

            function tryDone() {
                if (!exited || streamsDone < 2) return;
                if (callback) callback(code, outCollector.text, errCollector.text);
                destroy();
            }

            stdout: StdioCollector {
                id: outCollector
                onStreamFinished: {
                    proc.streamsDone++;
                    proc.tryDone();
                }
            }
            stderr: StdioCollector {
                id: errCollector
                onStreamFinished: {
                    proc.streamsDone++;
                    proc.tryDone();
                }
            }
            onExited: (exitCode) => {
                proc.code = exitCode;
                proc.exited = true;
                proc.tryDone();
            }
        }
    }

    Timer {
        id: flushTimer
        interval: 1000
        repeat: false
        onTriggered: root.flushLog()
    }

    FileView {
        id: logFile
        path: root.logPath
        preload: false
        printErrors: false
    }

    FileView {
        id: enCatalogue
        path: root._catalogue("en")
        blockLoading: true
        printErrors: false
        onLoaded: root.rebuildTranslations()
        onLoadFailed: root.rebuildTranslations()
    }

    FileView {
        id: langCatalogue
        path: I18n.currentLang !== "en" ? root._catalogue(I18n.currentLang) : ""
        blockLoading: true
        printErrors: false
        onPathChanged: root.rebuildTranslations()
        onLoaded: root.rebuildTranslations()
        onLoadFailed: root.rebuildTranslations()
    }
}
