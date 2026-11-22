pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../"
import "../bar"
import "../widgets"
import "Permissions.js" as Permissions
import "PluginUtil.js" as Util

Singleton {
    id: root

    readonly property int apiVersion: 1
    readonly property bool safeMode: Quickshell.env("SERPANTINUM_NO_PLUGINS") === "1"
    readonly property bool globallyDisabled: safeMode || _cfg().disabled === true
    readonly property var plugins: _plugins
    readonly property bool busy: _busy
    readonly property string lastError: _lastError
    readonly property var registry: _registry
    readonly property var registrySources: _registrySources
    readonly property bool registryLoading: _registryLoading

    signal operationFinished(string op, string id, bool ok, string message)

    property var windowsHost: null

    property var _plugins: []
    property var _registry: []
    property var _registrySources: []
    property bool _registryLoading: false
    property bool _busy: false
    property string _lastError: ""
    property var _entries: ({})
    property var _loaded: ({})
    property var _runtimeProblems: ({})
    property int _revision: 0
    property bool _started: false
    property bool _gateForced: false
    property bool _rediscover: false
    property bool _reconciling: false
    property bool _reconcileAgain: false
    property string _settingsSig: ""
    property string _version: ""
    property var _ipcExcluded: null
    property var _ctxComponent: null

    property var _queue: []
    property var _job: null
    property string _out: ""
    property string _err: ""
    property int _code: -1
    property bool _exited: false
    property int _streams: 0

    readonly property bool _gateOpen: Config.dataReady || _gateForced

    function _cfg() {
        let raw = Config.rawSettings;
        return raw && raw.plugins && typeof raw.plugins === "object" ? raw.plugins : ({});
    }

    function _msg(key, fallback, args) {
        let text = I18n.t(key, fallback);
        return args ? Util.format(text, args) : text;
    }

    function start() {
        if (_started) return;
        _started = true;
        discover();
    }

    function contextFor(id) {
        let rev = _revision;
        return _loaded[id] ? _loaded[id].ctx : null;
    }

    function pluginInfo(id) {
        for (let i = 0; i < _plugins.length; i++) {
            if (_plugins[i].id === id) return _plugins[i];
        }
        return null;
    }

    function logText(id) {
        return _loaded[id] ? _loaded[id].ctx.logText() : "";
    }

    function openFolder(id) {
        let entry = _entries[id];
        if (entry) Quickshell.execDetached(["xdg-open", entry.dir]);
    }

    function openLog(id) {
        let path = Caching.logDir + "/plugins/" + id + ".log";
        if (_loaded[id]) _loaded[id].ctx.flushLog();
        Quickshell.execDetached(["xdg-open", path]);
    }

    function windowAction(pluginId, win, action) {
        if (windowsHost && typeof windowsHost[action] === "function") windowsHost[action](pluginId, String(win));
    }

    function windowIsOpen(pluginId, win) {
        return windowsHost ? windowsHost.isOpen(pluginId, String(win)) : false;
    }

    function _entrySettings(id) {
        let entry = _cfg()[id];
        return entry && typeof entry === "object" && entry.settings && typeof entry.settings === "object" ? entry.settings : ({});
    }

    function _revoked(id) {
        let entry = _cfg()[id];
        return entry ? Util.toArray(entry.revoked).filter(p => typeof p === "string") : [];
    }

    function _isEnabled(id) {
        let entry = _cfg()[id];
        return !(entry && typeof entry === "object" && entry.enabled === false);
    }

    function _writePlugins(mutate) {
        let all = Config.getSetting("plugins", {});
        if (!all || typeof all !== "object") all = {};
        mutate(all);
        Config.setSetting("plugins", all);
    }

    function setEnabled(id, enabled) {
        _writePlugins(all => { all[id] = Object.assign({}, all[id] || {}, { "enabled": !!enabled }); });
    }

    function setPermission(id, perm, granted) {
        _writePlugins(all => {
            let entry = Object.assign({}, all[id] || {});
            let revoked = Util.toArray(entry.revoked).filter(p => p !== perm);
            if (!granted) revoked.push(perm);
            entry.revoked = revoked;
            all[id] = entry;
        });
    }

    function setGloballyDisabled(disabled) {
        _writePlugins(all => { all.disabled = !!disabled; });
    }

    function reload(id) {
        _unload(id);
        _rebuildPlugins();
        _reconcile();
    }

    function discover() {
        if (!_started) return;
        if (discoverProc.running) {
            _rediscover = true;
            return;
        }
        discoverProc.command = ["bash", Util.localPath(Qt.resolvedUrl("discover.sh")), Caching.serpantinumDir ? Caching.serpantinumDir + "/plugins" : "", Caching.pluginsDir, Caching.pluginsLock];
        discoverProc.running = true;
    }

    function _onDiscovered(text) {
        let parsed = null;
        try { parsed = JSON.parse(String(text).trim()); } catch (e) { return; }
        let items = parsed && Array.isArray(parsed.items) ? parsed.items : [];
        let map = {};
        for (let i = 0; i < items.length; i++) {
            let entry = _resolveItem(items[i]);
            if (entry) map[entry.id] = entry;
        }
        _entries = map;
        _rebuildPlugins();
        _reconcile();
    }

    function _resolveItem(item) {
        let dirName = String(item.dir || "").split("/").pop();
        let manifest = item.manifest && typeof item.manifest === "object" ? item.manifest : null;
        let id = item.id ? String(item.id) : (manifest && typeof manifest.id === "string" ? manifest.id : dirName);
        let result = _inspectManifest(item, manifest, id);
        return {
            "id": id,
            "dir": String(item.dir),
            "source": item.source ? String(item.source) : "url",
            "repo": item.repo || "",
            "ref": item.ref || "",
            "commit": item.commit || "",
            "manifest": manifest,
            "catalogue": item.catalogue || null,
            "problems": result.problems,
            "blocking": result.blocking,
            "contributes": result.contributes
        };
    }

    function _emptyContributes() {
        return { "barModules": [], "widgets": [], "windows": [], "settings": "" };
    }

    function _inspectManifest(item, manifest, id) {
        let problems = [];
        let contributes = _emptyContributes();
        if (!manifest) {
            problems.push(item.error === "missing manifest" ? _msg("plugins.problem.manifestMissing", "Manifest is missing") : _msg("plugins.problem.manifestInvalid", "Manifest is not valid"));
            return { "problems": problems, "blocking": true, "contributes": contributes };
        }
        let blocking = false;
        if (typeof manifest.id !== "string" || manifest.id !== id) {
            problems.push(_msg("plugins.problem.idMismatch", "Manifest id does not match the plugin folder"));
            blocking = true;
        }
        if (Number(manifest.api) > apiVersion) {
            problems.push(_msg("plugins.problem.newerApi", "Requires a newer Serpantinum"));
            blocking = true;
        }
        if (!blocking) contributes = _normalizeContributes(manifest.contributes, problems);
        return { "problems": problems, "blocking": blocking, "contributes": contributes };
    }

    function _validId(value) {
        return typeof value === "string" && /^[A-Za-z0-9_-]+$/.test(value);
    }

    function _qmlFile(value) {
        return Util.safeRelative(value) && /\.qml$/.test(value);
    }

    function _skip(problems, section, index) {
        problems.push(_msg("plugins.problem.badEntry", "Skipped invalid {section} entry {index}", { "section": section, "index": index + 1 }));
    }

    function _normalizeContributes(raw, problems) {
        let out = _emptyContributes();
        if (raw === undefined || raw === null) return out;
        if (typeof raw !== "object" || Array.isArray(raw)) {
            _skip(problems, "contributes", 0);
            return out;
        }
        for (let key in raw) {
            if (["barModules", "widgets", "windows", "settings"].indexOf(key) < 0) {
                problems.push(_msg("plugins.problem.unknownContribution", "Unsupported contribution: {name}", { "name": key }));
            }
        }
        let seen = {};
        let list = Array.isArray(raw.barModules) ? raw.barModules : [];
        for (let i = 0; i < list.length; i++) {
            let e = list[i];
            let variants = {};
            let variantCount = 0;
            if (e && typeof e.variants === "object" && e.variants !== null) {
                for (let vk in e.variants) {
                    let v = e.variants[vk];
                    if (_validId(vk) && v && _qmlFile(v.face)) {
                        variants[vk] = { "name": v.name, "icon": v.icon, "face": v.face };
                        variantCount++;
                    }
                }
            }
            if (!e || !_validId(e.id) || seen[e.id] || (!_qmlFile(e.face) && variantCount === 0)) {
                _skip(problems, "barModules", i);
                continue;
            }
            seen[e.id] = true;
            out.barModules.push({ "id": e.id, "name": e.name, "icon": e.icon, "face": _qmlFile(e.face) ? e.face : "", "variants": variants, "defaultVariant": e.defaultVariant });
        }
        seen = {};
        list = Array.isArray(raw.widgets) ? raw.widgets : [];
        for (let i = 0; i < list.length; i++) {
            let e = list[i];
            let variants = {};
            let variantCount = 0;
            if (e && typeof e.variants === "object" && e.variants !== null) {
                for (let vk in e.variants) {
                    let v = e.variants[vk];
                    if (_validId(vk) && v && _qmlFile(v.file)) {
                        variants[vk] = { "label": v.label, "icon": v.icon, "file": v.file };
                        variantCount++;
                    }
                }
            } else if (e && _qmlFile(e.file)) {
                variants["default"] = { "label": e.name, "icon": "", "file": e.file };
                variantCount = 1;
            }
            if (!e || !_validId(e.id) || seen[e.id] || variantCount === 0) {
                _skip(problems, "widgets", i);
                continue;
            }
            seen[e.id] = true;
            out.widgets.push({
                "id": e.id,
                "name": e.name,
                "icon": e.icon,
                "category": typeof e.category === "string" ? e.category : "",
                "defaultWidth": Number(e.defaultWidth) > 0 ? Number(e.defaultWidth) : 250,
                "defaultHeight": Number(e.defaultHeight) > 0 ? Number(e.defaultHeight) : 120,
                "variants": variants,
                "defaultVariant": e.defaultVariant
            });
        }
        seen = {};
        list = Array.isArray(raw.windows) ? raw.windows : [];
        for (let i = 0; i < list.length; i++) {
            let e = list[i];
            if (!e || !_validId(e.id) || seen[e.id] || !_qmlFile(e.file)) {
                _skip(problems, "windows", i);
                continue;
            }
            seen[e.id] = true;
            out.windows.push({ "id": e.id, "file": e.file, "autostart": e.autostart === true, "perScreen": e.perScreen === true });
        }
        if (raw.settings !== undefined) {
            if (_qmlFile(raw.settings)) out.settings = raw.settings;
            else _skip(problems, "settings", 0);
        }
        return out;
    }

    function _resolveText(entry, ctx, value, fallback) {
        if (typeof value !== "string" || value === "") return fallback;
        if (value.charAt(0) !== "@") return value;
        let key = value.slice(1);
        if (ctx) return ctx.t(key, fallback);
        let found = Util.lookup(entry.catalogue, key);
        return found !== null ? found : fallback;
    }

    function _buildInfo(entry) {
        let id = entry.id;
        let rec = _loaded[id];
        let ctx = rec ? rec.ctx : null;
        let m = entry.manifest || {};
        let revoked = _revoked(id);
        let perms = [];
        let wanted = Util.toArray(m.permissions);
        for (let i = 0; i < wanted.length; i++) {
            let pid = wanted[i];
            if (typeof pid !== "string") continue;
            let known = Permissions.find(pid);
            perms.push({
                "id": pid,
                "granted": revoked.indexOf(pid) < 0,
                "known": known !== null,
                "icon": known ? known.icon : "󰋗",
                "label": known ? I18n.t(known.labelKey, known.label) : I18n.t("plugins.permissions.unknown.label", "Unknown permission"),
                "description": known ? I18n.t(known.descKey, known.desc) : pid
            });
        }
        let ipcNames = ctx ? ipcMethods(ctx) : [];
        let c = entry.contributes;
        return {
            "id": id,
            "name": _resolveText(entry, ctx, m.name, id),
            "description": _resolveText(entry, ctx, m.description, ""),
            "version": m.version ? String(m.version) : "",
            "authors": Util.toArray(m.authors),
            "icon": typeof m.icon === "string" ? m.icon : "󰏗",
            "homepage": typeof m.homepage === "string" ? m.homepage : "",
            "source": entry.source,
            "repo": entry.repo,
            "ref": entry.ref,
            "commit": entry.commit,
            "dir": entry.dir,
            "enabled": _isEnabled(id),
            "loaded": !!rec,
            "problems": entry.problems.concat(_runtimeProblems[id] || []),
            "permissions": perms,
            "contributions": {
                "barModules": c.barModules.map(x => x.id),
                "widgets": c.widgets.map(x => x.id),
                "windows": c.windows.map(x => x.id),
                "ipc": ipcNames
            },
            "settingsUrl": c.settings !== "" ? Util.fileUrl(entry.dir + "/" + c.settings) : ""
        };
    }

    function _rebuildPlugins() {
        _plugins = Object.keys(_entries).sort().map(id => _buildInfo(_entries[id]));
    }

    function _entrySig(entry) {
        return JSON.stringify([entry.dir, entry.manifest]);
    }

    function _wanted(id) {
        let entry = _entries[id];
        return !!entry && !entry.blocking && _started && _gateOpen && !safeMode && _cfg().disabled !== true && _isEnabled(id);
    }

    function _onSettings() {
        let sig = JSON.stringify(_cfg());
        if (sig === _settingsSig) return;
        _settingsSig = sig;
        for (let id in _cfg()) {
            if (id !== "disabled" && id !== "registries" && !_entries[id]) {
                discover();
                break;
            }
        }
        _reconcile();
    }

    function _reconcile() {
        if (!_started) return;
        if (_reconciling) {
            _reconcileAgain = true;
            return;
        }
        _reconciling = true;
        do {
            _reconcileAgain = false;
            for (let id of Object.keys(_loaded)) {
                if (!_wanted(id) || _loaded[id].sig !== _entrySig(_entries[id])) _unload(id);
            }
            for (let id of Object.keys(_entries)) {
                if (_wanted(id) && !_loaded[id]) _load(id);
            }
            for (let id of Object.keys(_loaded)) {
                let rec = _loaded[id];
                let revoked = _revoked(id);
                if (JSON.stringify(Util.toArray(rec.ctx.revoked)) !== JSON.stringify(revoked)) rec.ctx.revoked = revoked;
                let settings = _entrySettings(id);
                let settingsJson = JSON.stringify(settings);
                if (settingsJson !== rec.settingsJson) {
                    rec.settingsJson = settingsJson;
                    rec.ctx.settingsData = settings;
                }
            }
            _rebuildPlugins();
        } while (_reconcileAgain);
        _reconciling = false;
    }

    function _problem(id, text) {
        let map = Object.assign({}, _runtimeProblems);
        map[id] = (map[id] || []).concat([text]);
        _runtimeProblems = map;
    }

    function _load(id) {
        let entry = _entries[id];
        let settings = _entrySettings(id);
        if (!_ctxComponent) _ctxComponent = Qt.createComponent("PluginContext.qml");
        if (_ctxComponent.status !== Component.Ready) {
            console.warn("[plugins] context failed to load: " + _ctxComponent.errorString());
            return;
        }
        let ctx = _ctxComponent.createObject(host, {
            "pluginId": id,
            "manifest": entry.manifest,
            "rootPath": entry.dir,
            "revoked": _revoked(id),
            "settingsData": settings
        });
        if (!ctx) return;
        let rec = { "ctx": ctx, "main": null, "bar": [], "widgets": [], "sig": _entrySig(entry), "settingsJson": JSON.stringify(settings) };
        _loaded[id] = rec;
        let cleared = Object.assign({}, _runtimeProblems);
        delete cleared[id];
        _runtimeProblems = cleared;
        ctx.prepare();
        let mainFile = entry.manifest.main;
        if (typeof mainFile === "string" && Util.safeRelative(mainFile)) {
            let comp = Qt.createComponent(ctx.dir + mainFile);
            let obj = comp.status === Component.Ready ? comp.createObject(host, { "plugin": ctx }) : null;
            if (obj) {
                rec.main = obj;
                ctx.attachMain(obj);
            } else {
                let text = comp.errorString();
                ctx.log.error("main failed to load: " + text);
                _problem(id, _msg("plugins.problem.mainFailed", "Main file failed to load: {error}", { "error": text }));
            }
        }
        _register(id);
        _syncWindows(id);
        ctx.translationsChanged.connect(() => root._register(id));
        _revision++;
        if (rec.main) {
            try { rec.main.loaded(); } catch (e) { ctx.log.error("loaded handler failed: " + e); }
        }
    }

    function _unload(id) {
        let rec = _loaded[id];
        if (!rec) return;
        if (rec.main) {
            try { rec.main.unloading(); } catch (e) { rec.ctx.log.error("unloading handler failed: " + e); }
        }
        if (windowsHost) windowsHost.removePlugin(id);
        for (let key of rec.bar) BarModuleRegistry.unregisterModule(key);
        for (let key of rec.widgets) WidgetRegistry.unregisterType(key);
        if (rec.main) rec.main.destroy();
        delete _loaded[id];
        _revision++;
        let ctx = rec.ctx;
        Qt.callLater(() => Qt.callLater(() => {
            ctx.shutdown();
            ctx.destroy();
        }));
    }

    function _syncWindows(id) {
        let rec = _loaded[id];
        if (!rec || !windowsHost) return;
        let entry = _entries[id];
        windowsHost.setPlugin(id, entry.contributes.windows.map(w => ({
            "windowId": w.id,
            "url": Util.fileUrl(entry.dir + "/" + w.file),
            "perScreen": w.perScreen,
            "autostart": w.autostart
        })));
    }

    function _register(id) {
        let rec = _loaded[id];
        if (!rec) return;
        let entry = _entries[id];
        let ctx = rec.ctx;
        let c = entry.contributes;
        let fallbackIcon = typeof entry.manifest.icon === "string" ? entry.manifest.icon : "󰏗";
        let categories = WidgetRegistry.categories.map(x => x.id);

        for (let bm of c.barModules) {
            let key = "p:" + id + "/" + bm.id;
            let variants = {};
            for (let vk in bm.variants) {
                let v = bm.variants[vk];
                variants[vk] = {
                    "id": vk,
                    "name": ctx._resolve(v.name, vk),
                    "desc": "",
                    "icon": typeof v.icon === "string" ? v.icon : fallbackIcon,
                    "face": Util.fileUrl(entry.dir + "/" + v.face)
                };
            }
            let defaultVariant = (bm.defaultVariant && variants[bm.defaultVariant]) ? bm.defaultVariant : (Object.keys(variants)[0] || "default");
            BarModuleRegistry.registerModule(key, {
                "name": ctx._resolve(bm.name, bm.id),
                "icon": typeof bm.icon === "string" ? bm.icon : fallbackIcon,
                "defaultVariant": defaultVariant,
                "face": bm.face !== "" ? Util.fileUrl(entry.dir + "/" + bm.face) : "",
                "variants": variants,
                "pluginId": id
            });
            if (rec.bar.indexOf(key) < 0) rec.bar.push(key);
        }

        for (let wd of c.widgets) {
            let key = "p:" + id + "/" + wd.id;
            let variants = {};
            let index = 0;
            for (let vk in wd.variants) {
                let v = wd.variants[vk];
                index++;
                variants[vk] = {
                    "file": Util.fileUrl(entry.dir + "/" + v.file),
                    "icon": typeof v.icon === "string" && v.icon !== "" ? v.icon : String(index),
                    "label": ctx._resolve(v.label, vk)
                };
            }
            let defaultVariant = (wd.defaultVariant && variants[wd.defaultVariant]) ? wd.defaultVariant : Object.keys(variants)[0];
            WidgetRegistry.registerType(key, {
                "name": ctx._resolve(wd.name, wd.id),
                "icon": typeof wd.icon === "string" ? wd.icon : fallbackIcon,
                "category": categories.indexOf(wd.category) >= 0 ? wd.category : "plugins",
                "defaultWidth": wd.defaultWidth,
                "defaultHeight": wd.defaultHeight,
                "defaultVariant": defaultVariant,
                "variants": variants,
                "pluginId": id
            });
            if (rec.widgets.indexOf(key) < 0) rec.widgets.push(key);
        }
    }

    onWindowsHostChanged: {
        if (!windowsHost) return;
        for (let id of Object.keys(_loaded)) _syncWindows(id);
    }

    function ipcExcluded() {
        if (_ipcExcluded) return _ipcExcluded;
        let ex = { "destroy": true, "deleteLater": true, "toString": true, "toLocaleString": true, "valueOf": true, "hasOwnProperty": true, "isPrototypeOf": true, "propertyIsEnumerable": true };
        let comp = Qt.createComponent("../sdk/Ipc.qml");
        if (comp.status === Component.Ready) {
            let blank = comp.createObject(host);
            if (blank) {
                for (let k in blank) {
                    try { if (typeof blank[k] === "function") ex[k] = true; } catch (e) {}
                }
                blank.destroy();
            }
        }
        _ipcExcluded = ex;
        return ex;
    }

    function ipcMethodNames(obj) {
        let ex = ipcExcluded();
        let names = [];
        for (let k in obj) {
            try {
                if (typeof obj[k] === "function" && !ex[k] && k.charAt(0) !== "_" && !/Changed$/.test(k) && !/^on[A-Z]/.test(k)) names.push(k);
            } catch (e) {}
        }
        return names;
    }

    function ipcParseArgs(args) {
        let text = String(args).trim();
        if (text === "") return [];
        let parseOne = value => {
            if (typeof value !== "string") return value;
            try { return JSON.parse(value); } catch (e) { return value; }
        };
        if (text.charAt(0) === "{") {
            let parsed = JSON.parse(text);
            if (!parsed || !Array.isArray(parsed.args)) throw new Error("args must be an object with an args array");
            return parsed.args.map(parseOne);
        }
        return [parseOne(text)];
    }

    function ipcMethods(ctx) {
        let names = [];
        for (let obj of ctx.ipcObjects) {
            for (let n of ipcMethodNames(obj)) {
                if (names.indexOf(n) < 0) names.push(n);
            }
        }
        return names;
    }

    function _coreArgs(sub, extra) {
        let args = [Caching.coreBinary, "plugins", sub].concat(extra || []);
        args = args.concat(["--plugins-dir", Caching.pluginsDir, "--lock", Caching.pluginsLock, "--staging-dir", Caching.pluginsStaging, "--data-dir", Caching.pluginDataRoot, "--cache-dir", Caching.pluginCacheRoot]);
        if (_version !== "") args = args.concat(["--serpantinum-version", _version]);
        return args;
    }

    function _core(sub, extra, handler) {
        _queue = _queue.concat([{ "sub": sub, "extra": extra, "handler": handler }]);
        _busy = true;
        _pump();
    }

    function _pump() {
        if (_job !== null || _queue.length === 0) return;
        _job = _queue[0];
        _queue = _queue.slice(1);
        _out = "";
        _err = "";
        _code = -1;
        _exited = false;
        _streams = 0;
        _lastError = "";
        coreProc.command = _coreArgs(_job.sub, _job.extra);
        coreProc.running = true;
    }

    function _tryFinish() {
        if (_job === null || !_exited || _streams < 2) return;
        _finishJob();
    }

    function _finishJob() {
        let job = _job;
        startFailureTimer.stop();
        _job = null;
        let ok = _code === 0;
        let json = null;
        let err = _err.trim();
        if (ok) {
            try { json = JSON.parse(_out.trim()); } catch (e) { ok = false; err = String(e); }
        }
        if (!ok && err === "") err = _msg("plugins.error.core", "Could not run serpantinum-core");
        if (!ok) _lastError = err;
        job.handler(ok, json, err);
        _busy = _job !== null || _queue.length > 0;
        _pump();
    }

    function _badArgument(value) {
        return typeof value !== "string" || value === "" || value.charAt(0) === "-";
    }

    function _reject(op, id, cb, args) {
        let text = _msg("plugins.error.badArgument", "Invalid argument");
        _lastError = text;
        if (cb) cb.apply(null, args.concat([text]));
        operationFinished(op, id, false, text);
    }

    function inspect(source, cb) {
        if (_badArgument(source)) {
            _reject("inspect", "", cb, [null]);
            return;
        }
        _core("inspect", [source], (ok, json, err) => {
            if (cb) cb(ok ? json : null, ok ? "" : err);
            operationFinished("inspect", ok && json && json.id ? String(json.id) : "", ok, ok ? "" : err);
        });
    }

    function install(source, revoked, cb) {
        if (_badArgument(source)) {
            _reject("install", "", cb, [false]);
            return;
        }
        _core("install", [source], (ok, json, err) => {
            let id = ok && json && json.installed ? String(json.installed.id) : "";
            if (ok && id !== "") {
                let revokedList = Util.toArray(revoked);
                _writePlugins(all => { all[id] = Object.assign({}, all[id] || {}, { "enabled": true, "revoked": revokedList }); });
                discover();
                _refreshRegistryAfterChange();
            } else if (ok) {
                ok = false;
                err = _msg("plugins.error.core", "Could not run serpantinum-core");
                _lastError = err;
            }
            if (cb) cb(ok, ok ? "" : err);
            operationFinished("install", id, ok, ok ? "" : err);
        });
    }

    function _registryList() {
        let list = _cfg().registries;
        return Util.toArray(list).filter(r => typeof r === "string" && r !== "");
    }

    function refreshRegistry(force, cb) {
        let extra = ["--registry", Caching.serpantinumDir + "/plugins/registry.json"];
        for (let source of _registryList()) extra = extra.concat(["--registry", source]);
        if (force) extra.push("--refresh");
        _registryLoading = true;
        _core("registry", extra, (ok, json, err) => {
            _registryLoading = false;
            if (ok && json) {
                _registry = Array.isArray(json.plugins) ? json.plugins : [];
                _registrySources = Array.isArray(json.sources) ? json.sources : [];
            }
            if (cb) cb(ok, ok ? "" : err);
            operationFinished("registry", "", ok, ok ? "" : err);
        });
    }

    function addRegistry(source) {
        if (_badArgument(source)) {
            _reject("registry", "", null, []);
            return;
        }
        _writePlugins(all => {
            let list = Util.toArray(all.registries).filter(r => typeof r === "string");
            if (list.indexOf(source) < 0) list.push(source);
            all.registries = list;
        });
        refreshRegistry(true);
    }

    function removeRegistry(source) {
        _writePlugins(all => {
            all.registries = Util.toArray(all.registries).filter(r => r !== source);
        });
        refreshRegistry(true);
    }

    function _refreshRegistryAfterChange() {
        if (_registry.length > 0) refreshRegistry(false);
    }

    function checkUpdates(cb) {
        _core("update", ["--check"], (ok, json, err) => {
            if (cb) cb(ok && json && Array.isArray(json.updates) ? json.updates : null, ok ? "" : err);
            operationFinished("checkUpdates", "", ok, ok ? "" : err);
        });
    }

    function update(id, cb) {
        if (id !== "" && _badArgument(id)) {
            _reject("update", String(id), cb, [false]);
            return;
        }
        _core("update", id ? [id] : [], (ok, json, err) => {
            if (ok && json && Array.isArray(json.failed) && json.failed.length > 0) {
                ok = false;
                err = json.failed.map(f => f.id + ": " + f.error).join("; ");
                _lastError = err;
            }
            discover();
            if (ok) _refreshRegistryAfterChange();
            if (cb) cb(ok, ok ? "" : err);
            operationFinished("update", id ? String(id) : "", ok, ok ? "" : err);
        });
    }

    function remove(id, purge, cb) {
        if (_badArgument(id)) {
            _reject("remove", "", cb, [false]);
            return;
        }
        _core("remove", purge ? [id, "--purge"] : [id], (ok, json, err) => {
            if (ok) {
                _writePlugins(all => { delete all[id]; });
                discover();
                _refreshRegistryAfterChange();
            }
            if (cb) cb(ok, ok ? "" : err);
            operationFinished("remove", id, ok, ok ? "" : err);
        });
    }

    Item {
        id: host
        visible: false
    }

    Process {
        id: discoverProc
        stdout: StdioCollector {
            onStreamFinished: root._onDiscovered(text)
        }
        onExited: {
            if (root._rediscover) {
                root._rediscover = false;
                root.discover();
            }
        }
    }

    Process {
        id: coreProc
        stdout: StdioCollector {
            onStreamFinished: {
                root._out = text;
                root._streams++;
                root._tryFinish();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                root._err = text;
                root._streams++;
                root._tryFinish();
            }
        }
        onExited: (exitCode) => {
            root._code = exitCode;
            root._exited = true;
            root._tryFinish();
        }
        onRunningChanged: {
            if (!running && root._job !== null && !root._exited) startFailureTimer.restart();
        }
    }

    Timer {
        id: startFailureTimer
        interval: 750
        repeat: false
        onTriggered: {
            if (root._job !== null && !root._exited) {
                root._exited = true;
                root._streams = 2;
                root._finishJob();
            }
        }
    }

    Timer {
        interval: 3000
        running: root._started && !Config.dataReady && !root._gateForced
        repeat: false
        onTriggered: {
            root._gateForced = true;
            root._reconcile();
        }
    }

    FileView {
        id: versionFile
        path: Caching.serpantinumDir ? Caching.serpantinumDir + "/version.txt" : ""
        printErrors: false
        onLoaded: {
            try { root._version = String(text()).trim(); } catch (e) { root._version = ""; }
        }
    }

    FileView {
        path: Caching.pluginsLock
        watchChanges: true
        printErrors: false
        onFileChanged: root.discover()
    }

    Connections {
        target: Config
        function onRawSettingsChanged() { root._onSettings(); }
        function onDataReadyChanged() {
            root._onSettings();
            root._reconcile();
        }
    }

    Connections {
        target: I18n
        function onLanguageChanged() { root._rebuildPlugins(); }
    }
}
