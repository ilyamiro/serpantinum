import QtQuick
import Quickshell
import Quickshell.Io
import "../"
import "../singletons/widgetcontrols"
import "../lock/redactor"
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
    property var _notices: []
    property var _jobs: []
    property var _unlisted: []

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
    readonly property var settingDefaults: {
        let out = {};
        let list = manifest.contributes ? Util.toArray(manifest.contributes.settings) : [];
        for (let e of list) if (e && e.default !== undefined) out[e.key] = e.default;
        return out;
    }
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
    readonly property var brightness: _f.brightness || null
    readonly property var shell: ShellApi {
        version: PluginManager._version
        _onLockScreen: LockLayoutStore.pluginIds.indexOf(root.pluginId) >= 0
    }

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
        "open": function (popup, anchor) { return PluginManager.popupAction(root.pluginId, popup, "open", anchor); },
        "close": function (popup) { return PluginManager.popupAction(root.pluginId, popup, "close"); },
        "toggle": function (popup, anchor) { return PluginManager.popupAction(root.pluginId, popup, "toggle", anchor); }
    })

    readonly property var osd: ({
        "show": function (spec) {
            let item = spec || {};
            OsdController.showPlugin({
                "pluginId": root.pluginId,
                "icon": String(item.icon || root.manifest.icon || "󰐱"),
                "title": String(item.title || root.name),
                "text": item.text !== undefined ? String(item.text) : "",
                "value": item.value,
                "active": item.active !== false,
                "muted": item.muted === true,
                "color": item.color,
                "onMoved": item.onMoved,
                "onClicked": item.onClicked
            });
        },
        "hide": function () { if (OsdController.kind === "plugin" && OsdController.pluginSpec.pluginId === root.pluginId) OsdController.hide(); }
    })

    readonly property var settingsTabs: ({
        "open": function (tab) { return PluginManager.openSettingsTab(root.pluginId, tab); }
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
        "shell-settings": { "prop": "shellSettings", "file": "facades/ShellSettingsApi.qml" },
        "brightness": { "prop": "brightness", "file": "facades/BrightnessApi.qml" }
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
        if (value !== undefined) return value;
        let declared = settingDefaults[key];
        return declared !== undefined ? declared : fallback;
    }

    function setSetting(key, value) {
        if (!PluginManager.pluginInfo(pluginId)) return;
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
        flushTimer.start();
    }

    function logText() {
        return logLines.join("\n");
    }

    function flushLog() {
        logFile.setText(logText() + "\n");
    }

    function prepare() {
        rebuildTranslations();
        syncFacades();
    }

    function shutdown() {
        osd.hide();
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
        let buttons = opts ? Util.toArray(opts.buttons).filter(b => b && b.text) : [];
        if (buttons.length > 0) {
            let key = "plugin:" + Math.floor(Math.random() * 1e15);
            cmd.push("--no-wait");
            for (let i = 0; i < buttons.length; i++) cmd.push("--action", key + ":" + i + "=" + buttons[i].text);
            _notices = _notices.concat([{ "key": key, "buttons": buttons }]).slice(-NotificationManager.maxHistory);
        }
        Quickshell.execDetached(cmd.concat(["--", String(summary), body ? String(body) : ""]));
    }

    function pressNotice(action) {
        let at = action.lastIndexOf(":");
        let notice = _notices.find(n => n.key === action.slice(0, at));
        if (!notice) return false;
        _notices = _notices.filter(n => n !== notice);
        let button = notice.buttons[Number(action.slice(at + 1))];
        try {
            if (button && typeof button.onClicked === "function") button.onClicked();
        } catch (e) {
            log.error("notification button failed: " + e);
        }
        return true;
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

    function _checkListed(argv) {
        let listed = Util.programs(manifest);
        let program = argv ? String(argv[0]) : "";
        if (listed.length === 0 || program.indexOf("/") >= 0 || _unlisted.indexOf(program) >= 0 || listed.some(p => p.name === program)) return;
        _unlisted.push(program);
        writeLog("WARN", program + " is not in the programs of the manifest");
    }

    function exec(argv, cb, opts) {
        if (!_need("exec")) return false;
        _checkListed(argv);
        runComp.createObject(root, {
            "command": argv,
            "timeLimit": opts && opts.timeout > 0 ? opts.timeout : 0,
            "callback": cb ? (code, out, err) => cb(code, out, err) : null
        }).start();
        return true;
    }

    function run(argv, opts) {
        if (!_need("exec")) return null;
        _checkListed(argv);
        let options = opts || {};
        let job = jobComp.createObject(null);
        let proc = runComp.createObject(root, {
            "command": argv,
            "timeLimit": options.timeout > 0 ? options.timeout : 0,
            "input": options.input === true ? true : String(options.input || ""),
            "callback": options.onExit,
            "lineCallback": options.onLine,
            "errorCallback": options.onErrorLine,
            "job": job
        });
        job._process = proc;
        _jobs = _jobs.concat([proc]);
        proc.start();
        return job;
    }

    function ipcCall(target, fn, args, cb) {
        if (!_need("ipc")) return false;
        let mainQml = Quickshell.env("MAIN_QML") ? Quickshell.env("MAIN_QML") : (Caching.qsDir + "/Shell.qml");
        let argv = ["quickshell", "-p", mainQml, "ipc", "call", "--", String(target), String(fn)].concat((args || []).map(a => String(a)));
        runComp.createObject(root, {
            "command": argv,
            "callback": (code, out, err) => {
                let text = out.trim() !== "" ? out.trim() : err.trim();
                let refused = /^(Target not found|Function not found|Too (few|many) arguments provided)/.test(text);
                if (cb) cb(code === 0 && !refused, text);
            }
        }).start();
        return true;
    }

    onGrantedListChanged: {
        syncFacades();
        if (grantedList.indexOf("exec") < 0) for (let proc of _jobs) proc.end();
    }

    Component {
        id: timerComp
        Timer {
            repeat: false
        }
    }

    Component {
        id: jobComp
        QtObject {
            property var _process: null
            readonly property bool running: _process !== null

            function write(text) {
                if (_process) _process.write(String(text));
            }

            function stop() {
                if (_process) _process.cancel();
            }
        }
    }

    Component {
        id: runComp
        Process {
            id: proc
            property var callback: null
            property var lineCallback: null
            property var errorCallback: null
            property var input
            property var job: null
            property int timeLimit: 0
            property bool cut: false
            property bool canceled: false
            property bool finished: false
            readonly property StdioCollector outText: StdioCollector {}
            readonly property StdioCollector errText: StdioCollector {}
            readonly property SplitParser outLines: SplitParser { onRead: line => { if (!proc.canceled) proc.lineCallback(line); } }
            readonly property SplitParser errLines: SplitParser { onRead: line => { if (!proc.canceled) proc.errorCallback(line); } }
            readonly property Timer limit: Timer {
                interval: proc.timeLimit
                running: proc.timeLimit > 0 && proc.running && !proc.cut
                onTriggered: proc.end()
            }
            readonly property Timer killer: Timer {
                interval: 3000
                running: proc.cut
                onTriggered: proc.signal(9)
            }

            function start() {
                running = true;
                if (typeof input !== "string") return;
                write(input);
                stdinEnabled = false;
            }

            function end() {
                cut = true;
                running = false;
            }

            function cancel() {
                canceled = true;
                release();
                end();
            }

            function release() {
                if (job) job._process = null;
                root._jobs = root._jobs.filter(p => p !== proc);
            }

            function finish(code) {
                finished = true;
                release();
                destroy();
                if (code === -1) root.writeLog("WARN", command[0] + " could not be started, is it installed?");
                if (callback && !canceled) callback(cut ? -2 : code, outText.text, errText.text);
            }

            stdinEnabled: input !== undefined
            stdout: lineCallback ? outLines : outText
            stderr: errorCallback ? errLines : errText
            onExited: (exitCode) => proc.finish(exitCode)
            onRunningChanged: if (!running && !finished) finish(-1)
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
        blockWrites: true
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
