pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import "../"
import "../bar"
import "../widgets"
import "../WindowRegistry.js" as WindowRegistry
import "Permissions.js" as Permissions
import "PluginAdditions.js" as Additions
import "PluginPlaces.js" as Places
import "PluginUtil.js" as Util

Singleton {
    id: root

    readonly property int apiVersion: 1
    readonly property bool safeMode: Quickshell.env("SERPANTINUM_NO_PLUGINS") === "1"
    readonly property bool globallyDisabled: safeMode || afterCrash || _cfg().disabled === true
    readonly property var plugins: _plugins
    readonly property bool busy: _busy
    readonly property string lastError: _lastError
    readonly property var updates: _updates
    readonly property string shellLog: Caching.xdgRuntimeDir + "/quickshell/by-id/" + Quickshell.instanceId + "/log.log"
    readonly property string registrySource: Quickshell.env("SERPANTINUM_PLUGIN_REGISTRY") ? Quickshell.env("SERPANTINUM_PLUGIN_REGISTRY") : "https://raw.githubusercontent.com/ilyamiro/serpantinum-plugins/HEAD/registry.json"

    signal operationFinished(string op, string id, bool ok, string message)

    property bool afterCrash: false
    property var windowsHost: null
    property var popupHost: null
    property var popupAnchor: null
    property var launcherProviders: []
    property var quickActionTabs: []
    property var settingsTabs: []
    property var settingsCards: []
    property var additions: []
    readonly property var settingsPages: ["general", "weather", "display", "lockscreen", "appearance", "wallpapers", "bar", "dock", "launcher", "osd", "notifications", "idle", "presets", "widgets", "app-themes", "bar-modules", "screenshot", "notification-styles", "wellbeing", "about"]

    property var _plugins: []
    property var _updates: ({})
    property var _revokedList: []
    property bool _busy: false
    property string _lastError: ""
    property var _entries: ({})
    property var _loaded: ({})
    property var _runtimeProblems: ({})
    property int _revision: 0
    property bool _started: false
    property bool _rediscover: false
    property bool _discovered: false
    property var _reloadNote: null
    property int _crashes: 0
    property bool _startMarked: false
    property bool _crashNotice: false
    property string _widgetPlacesSig: ""
    property string _updateError: ""
    property bool _reconciling: false
    property bool _reconcileAgain: false
    property string _settingsSig: ""
    property string _version: ""
    property var _ipcExcluded: null
    property var _ctxComponent: null
    property bool _nixLockExists: false
    property var _pending: ({})
    property var _forceReload: ({})
    property var _justReloaded: ({})
    property var _revNext: ({})
    property var _watched: []

    readonly property bool _online: Networking.devices.values.some(d => d.connected)
    readonly property bool _followsRegistry: _started && !globallyDisabled && _plugins.some(p => p.source === "github" || p.source === "url")

    property var _queue: []
    property var _job: null
    property bool _exited: false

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
        _readLastStart();
        _started = true;
        discover();
    }

    function _readLastStart() {
        let last = null;
        try { last = JSON.parse(startFile.text()); } catch (e) { return; }
        let same = last.instance === Quickshell.instanceId;
        let crashed = !same && (last.crashed === true || last.pid === Quickshell.processId);
        if (!same && !crashed) return;
        if (Date.now() - last.time < 60000) _crashes = last.crashes + (crashed ? 1 : 0);
        afterCrash = last.safe || _crashes > 1;
        if (!afterCrash) return;
        _crashNotice = !last.safe;
        _markStart();
    }

    function _markStart() {
        _startMarked = true;
        startFile.setText(JSON.stringify({ "instance": Quickshell.instanceId, "pid": Quickshell.processId, "time": Date.now(), "crashes": _crashes, "safe": afterCrash }));
    }

    function stop() {
        _started = false;
        for (let id of Object.keys(_loaded)) _notifyUnloading(_loaded[id]);
    }

    function _notifyUnloading(rec) {
        if (!rec.main) return;
        try { rec.main.unloading(); } catch (e) { rec.ctx.log.error("unloading handler failed: " + e); }
    }

    function _mutating() {
        return _queue.concat(_job ? [_job] : []).some(j => j.sub === "install" || j.sub === "remove" || (j.sub === "update" && j.extra.indexOf("--check") < 0));
    }

    function _noteReload(before, after) {
        let changed = Object.keys(after).filter(id => after[id].source !== "link" && (!before[id] || before[id].code !== after[id].code));
        if (changed.length === 0) return;
        let updated = changed.some(id => before[id] !== undefined);
        let title = !updated ? _msg("guide.plugins.popup.done", "Plugin installed")
            : (changed.length > 1 ? _msg("guide.plugins.popup.updated_many", "Plugins updated") : _msg("guide.plugins.popup.updated", "Plugin updated"));
        let names = changed.map(id => _resolveText(after[id], null, (after[id].manifest || {}).name, id)).join(", ");
        _reloadNote = { "title": title, "body": names };
    }

    function _reloadShell() {
        if (!_reloadNote || _mutating()) return;
        Config.flushWrite();
        if (Config.isWriting) return;
        reloadFile.setText(JSON.stringify({
            "title": _reloadNote.title,
            "body": _reloadNote.body + (_updateError !== "" ? "\n" + _updateError : ""),
            "settings": ShellRouter.settingsOpen
        }));
        _reloadNote = null;
        ShellRouter.reload();
    }

    function _finishReload() {
        let note = null;
        try { note = JSON.parse(reloadFile.text()); } catch (e) { return; }
        reloadFile.setText("");
        SysNotif.send({ "app": "Serpantinum", "title": note.title, "body": note.body });
        if (note.settings) ShellRouter.open("guide", "plugins");
    }

    function contextFor(id) {
        let rev = _revision;
        return _loaded[id] ? _loaded[id].ctx : null;
    }

    function faceProps(key) {
        let match = /^p:([^/]+)\//.exec(String(key));
        let ctx = match ? contextFor(match[1]) : null;
        return ctx ? { "plugin": ctx } : null;
    }

    function _readRevoked() {
        try { _applyRevoked(JSON.parse(revokedFile.text())); } catch (e) { return; }
    }

    function _applyRevoked(list) {
        list = Util.toArray(list);
        if (JSON.stringify(list) === JSON.stringify(_revokedList)) return;
        _revokedList = list;
        _reconcile();
    }

    function _revocation(entry) {
        if (entry.source === "link" || entry.source === "bundled") return null;
        for (let r of _revokedList) {
            if (r && r.id === entry.id && (!r.commit || r.commit === entry.commit)) return r;
        }
        return null;
    }

    function _revokedReason(entry) {
        let found = _revocation(entry);
        if (!found) return "";
        return typeof found.reason === "string" && found.reason !== "" ? found.reason : _msg("plugins.problem.revoked", "Removed from the marketplace");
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
        let path = Caching.logDir + "/plugins/" + id;
        if (_loaded[id]) _loaded[id].ctx.flushLog();
        Quickshell.execDetached(["bash", "-c", 'python3 -I "$1" "$2" "$3.log" "$4" > "$3.txt"; xdg-open "$3.txt"', "_", Caching.serpantinumDir + "/scripts/plugin_log.py", id, path, shellLog]);
    }

    function pressNotice(action) {
        Object.keys(_loaded).some(id => _loaded[id].ctx.pressNotice(action));
    }

    function missingPrograms(names, cb) {
        _run(["bash", "-c", 'for name; do type -P "$name" >/dev/null || echo "$name"; done', "_"].concat(names), (code, out) => cb(out.split("\n")));
    }

    function windowAction(pluginId, win, action) {
        if (!windowsHost || !windowsHost.hasWindow(pluginId, String(win))) return false;
        windowsHost[action](pluginId, String(win));
        return true;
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

    function _hidden(id) {
        let entry = _cfg()[id];
        return entry ? Util.toArray(entry.hidden) : [];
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

    function setAdditionShown(id, addition, shown) {
        _writePlugins(all => {
            let hidden = _hidden(id).filter(x => x !== addition);
            if (!shown) hidden.push(addition);
            all[id] = Object.assign({}, all[id] || {}, { "hidden": hidden });
        });
    }

    function forget(id) {
        _unload(id);
        delete _entries[id];
        _rebuildPlugins();
        _writePlugins(all => { delete all[id]; });
    }

    function setGloballyDisabled(disabled) {
        if (!disabled && afterCrash) {
            _crashes = 0;
            _startMarked = false;
            afterCrash = false;
            _reconcile();
        }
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
        discoverProc.command = ["bash", Util.localPath(Qt.resolvedUrl("discover.sh")), Caching.serpantinumDir ? Caching.serpantinumDir + "/plugins" : "", Caching.pluginsDir, Caching.pluginsLock, Caching.pluginsNixLock, Caching.pluginRegistryCache, Caching.logDir + "/plugins", Caching.pluginDataRoot, Caching.pluginCacheRoot, Caching.pluginRunRoot];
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
        if (revokedFile.path === "") {
            revokedFile.path = Caching.pluginRegistryCache + "/revoked.json";
            _readRevoked();
        }
        if (_discovered) _noteReload(_entries, map);
        _discovered = true;
        if (_reloadNote) {
            _reloadShell();
            return;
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
            "realDir": item.realDir ? String(item.realDir) : String(item.dir),
            "source": item.source ? String(item.source) : "url",
            "repo": item.repo || "",
            "ref": item.ref || "",
            "commit": item.commit || "",
            "code": JSON.stringify([item.dir, item.commit, item.updatedAt]),
            "approved": item.approved === true,
            "preview": item.preview ? Util.fileUrl(item.dir + "/" + item.preview) : "",
            "manifest": manifest,
            "catalogue": item.catalogue || null,
            "missing": Util.toArray(item.missing),
            "problems": result.problems,
            "blocking": result.blocking,
            "contributes": result.contributes
        };
    }

    function _emptyContributes() {
        return { "barModules": [], "widgets": [], "windows": [], "popups": [], "launcher": [], "quickActions": [], "settingsTabs": [], "settingsCards": [], "menuItems": [], "additions": [], "settings": "", "settingsSchema": [] };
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
        return typeof value === "string" && /^[a-z0-9_-]+$/.test(value);
    }

    function _qmlFile(value) {
        return Util.safeRelative(value) && /\.qml$/.test(value);
    }

    function _skip(problems, section, index) {
        problems.push(_msg("plugins.problem.badEntry", "Skipped invalid {section} entry {index}", { "section": section, "index": index + 1 }));
    }

    function _isThemeColor(value) {
        let color = ThemeBackend[value];
        return !!color && color.hslHue !== undefined;
    }

    function _normalizeSettings(raw, problems) {
        let out = [];
        let seen = {};
        for (let i = 0; i < raw.length; i++) {
            let e = raw[i];
            let options = e ? Util.toArray(e.options).filter(o => o && o.value !== undefined) : [];
            if (!e || typeof e.key !== "string" || !/^[a-zA-Z][a-zA-Z0-9_]*$/.test(e.key) || seen[e.key] || ["switch", "number", "text", "select"].indexOf(e.type) < 0 || (e.type === "select" && options.length === 0)) {
                _skip(problems, "settings", i);
                continue;
            }
            seen[e.key] = true;
            out.push(Object.assign({}, e, { "options": options, "swatches": e.type === "select" && e.swatches === true && options.every(o => _isThemeColor(o.value)) }));
        }
        return out;
    }

    function _translateSettings(entry, ctx, list) {
        return list.map(e => Object.assign({}, e, {
            "label": _resolveText(entry, ctx, e.label, e.key),
            "description": _resolveText(entry, ctx, e.description, ""),
            "suffix": _resolveText(entry, ctx, e.suffix, ""),
            "options": e.options.map(o => ({ "value": o.value, "label": _resolveText(entry, ctx, o.label, String(o.value)) }))
        }));
    }

    function _editorSettings(list) {
        let types = { "switch": "toggle", "select": "dropdown", "number": "number", "text": "text" };
        return list.map(e => {
            let out = { "id": e.key, "type": e.swatches ? "swatches" : types[e.type], "property": e.key, "label": e.label, "row": "bottom", "defaultValue": e.default };
            for (let key of ["min", "max", "step", "decimals", "suffix", "variants", "width"]) {
                if (e[key] !== undefined && e[key] !== "") out[key] = e[key];
            }
            if (e.type === "select") out.options = e.options;
            if (e.type === "text") out.placeholder = e.label;
            return out;
        });
    }

    function _normalizeAction(raw) {
        let kinds = raw && typeof raw === "object" ? ["ipc", "window", "popup"].filter(k => typeof raw[k] === "string" && raw[k] !== "") : [];
        if (kinds.length !== 1) return null;
        let action = {};
        action[kinds[0]] = raw[kinds[0]];
        if (kinds[0] === "ipc") action.args = Util.toArray(raw.args);
        return action;
    }

    function _normalizeAddition(raw) {
        let place = Additions.find(raw.place);
        if (!place) return null;
        let out = { "id": raw.id, "place": raw.place, "window": place.window, "name": raw.name, "icon": raw.icon, "file": "", "action": null, "bands": null, "targets": [] };
        if (place.kind === "file") {
            if (!_qmlFile(raw.file)) return null;
            out.file = raw.file;
        } else if (place.kind === "button") {
            out.action = _normalizeAction(raw.action);
            if (!out.action) return null;
        } else {
            out.bands = Additions.bands(raw.bands);
            if (!out.bands) return null;
        }
        if (raw.for !== undefined) {
            out.targets = Util.toArray(raw.for);
            if (!place.targets || out.targets.length === 0 || out.targets.some(t => place.targets.indexOf(t) < 0)) return null;
        }
        return out;
    }

    function _normalizeContributes(raw, problems) {
        let out = _emptyContributes();
        if (raw === undefined || raw === null) return out;
        if (typeof raw !== "object" || Array.isArray(raw)) {
            _skip(problems, "contributes", 0);
            return out;
        }
        for (let key in raw) {
            if (["barModules", "widgets", "windows", "popups", "launcher", "quickActions", "settingsTabs", "settingsCards", "menuItems", "additions", "settings"].indexOf(key) < 0) {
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
                "defaultVariant": e.defaultVariant,
                "settings": Array.isArray(e.settings) ? _normalizeSettings(e.settings, problems) : []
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
        seen = {};
        list = Util.toArray(raw.popups);
        for (let i = 0; i < list.length; i++) {
            let e = list[i];
            if (!e || !_validId(e.id) || seen[e.id] || !_qmlFile(e.file)) {
                _skip(problems, "popups", i);
                continue;
            }
            seen[e.id] = true;
            out.popups.push({
                "id": e.id,
                "file": e.file,
                "width": Number(e.width) > 0 ? Number(e.width) : 420,
                "height": Number(e.height) > 0 ? Number(e.height) : 360,
                "anchor": e.anchor === "center" ? "center" : "bar"
            });
        }
        seen = {};
        list = Util.toArray(raw.launcher);
        for (let i = 0; i < list.length; i++) {
            let e = list[i];
            if (!e || !_validId(e.id) || seen[e.id] || !_qmlFile(e.file)) {
                _skip(problems, "launcher", i);
                continue;
            }
            seen[e.id] = true;
            out.launcher.push({ "id": e.id, "file": e.file, "name": e.name, "icon": e.icon, "prefix": typeof e.prefix === "string" ? e.prefix : "", "global": e.global === true, "tab": e.tab === true, "placeholder": e.placeholder });
        }
        seen = {};
        list = Util.toArray(raw.quickActions);
        for (let i = 0; i < list.length; i++) {
            let e = list[i];
            if (!e || !_validId(e.id) || seen[e.id] || !_qmlFile(e.file)) {
                _skip(problems, "quickActions", i);
                continue;
            }
            seen[e.id] = true;
            out.quickActions.push({ "id": e.id, "file": e.file, "name": e.name, "icon": e.icon });
        }
        seen = {};
        list = Util.toArray(raw.settingsTabs);
        for (let i = 0; i < list.length; i++) {
            let e = list[i];
            if (!e || !_validId(e.id) || seen[e.id] || !_qmlFile(e.file)) {
                _skip(problems, "settingsTabs", i);
                continue;
            }
            seen[e.id] = true;
            out.settingsTabs.push({ "id": e.id, "file": e.file, "name": e.name, "icon": e.icon, "keywords": e.keywords });
        }
        seen = {};
        list = Util.toArray(raw.settingsCards);
        for (let i = 0; i < list.length; i++) {
            let e = list[i];
            if (!e || !_validId(e.id) || seen[e.id] || !_qmlFile(e.file) || settingsPages.indexOf(e.page) < 0) {
                _skip(problems, "settingsCards", i);
                continue;
            }
            seen[e.id] = true;
            out.settingsCards.push({ "id": e.id, "file": e.file, "name": e.name, "page": e.page, "barModule": e.page === "bar-modules" ? _ownBarModule(out, e.barModule) : "" });
        }
        seen = {};
        list = Util.toArray(raw.menuItems);
        for (let i = 0; i < list.length; i++) {
            let e = list[i];
            let action = e ? _normalizeAction(e.action) : null;
            if (!e || !_validId(e.id) || seen[e.id] || !action) {
                _skip(problems, "menuItems", i);
                continue;
            }
            seen[e.id] = true;
            out.menuItems.push({ "id": e.id, "name": e.name, "icon": e.icon, "action": action });
        }
        seen = {};
        list = Util.toArray(raw.additions);
        for (let i = 0; i < list.length; i++) {
            let e = list[i];
            let part = e && _validId(e.id) && !seen[e.id] ? _normalizeAddition(e) : null;
            if (!part) {
                _skip(problems, "additions", i);
                continue;
            }
            seen[e.id] = true;
            out.additions.push(part);
        }
        if (raw.settings !== undefined) {
            if (_qmlFile(raw.settings)) out.settings = raw.settings;
            else if (Array.isArray(raw.settings)) out.settingsSchema = _normalizeSettings(raw.settings, problems).map(x => Object.assign(x, { "barModule": _ownBarModule(out, x.barModule) }));
            else _skip(problems, "settings", 0);
        }
        return out;
    }

    function _ownBarModule(contributes, moduleId) {
        return contributes.barModules.some(m => m.id === moduleId) ? moduleId : "";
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
        let programs = Util.programs(m).map(p => Object.assign(p, { "installed": entry.missing.indexOf(p.name) < 0 }));
        let missing = programs.filter(p => !p.optional && !p.installed).map(p => _msg("plugins.problem.programMissing", "{name} is not installed", { "name": p.name }));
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
            "approved": entry.approved,
            "revokedReason": _revokedReason(entry),
            "dir": entry.dir,
            "preview": entry.preview,
            "enabled": _isEnabled(id),
            "loaded": !!rec,
            "problems": entry.problems.concat(missing, _runtimeProblems[id] || []),
            "permissions": perms,
            "programs": programs,
            "contributions": {
                "barModules": c.barModules.map(x => _resolveText(entry, ctx, x.name, x.id)),
                "widgets": c.widgets.map(x => _resolveText(entry, ctx, x.name, x.id)),
                "windows": c.windows.map(x => x.id),
                "popups": c.popups.map(x => x.id),
                "launcher": c.launcher.map(x => _resolveText(entry, ctx, x.name, x.id)),
                "quickActions": c.quickActions.map(x => _resolveText(entry, ctx, x.name, x.id)),
                "settingsTabs": c.settingsTabs.map(x => _resolveText(entry, ctx, x.name, x.id)),
                "settingsCards": c.settingsCards.map(x => _resolveText(entry, ctx, x.name, _resolveText(entry, ctx, m.name, id))),
                "menuItems": c.menuItems.map(x => _resolveText(entry, ctx, x.name, x.id)),
                "ipc": ipcNames
            },
            "additions": c.additions.map(x => ({
                "id": x.id,
                "window": x.window,
                "name": _resolveText(entry, ctx, x.name, _resolveText(entry, ctx, m.name, id)),
                "icon": _glyph([x.icon, m.icon]),
                "shown": _hidden(id).indexOf(x.id) < 0
            })),
            "settingsUrl": c.settings !== "" ? Util.fileUrl(_rootOf(id) + "/" + c.settings) : "",
            "settingsSchema": _translateSettings(entry, ctx, c.settingsSchema.filter(x => x.barModule === ""))
        };
    }

    function _rebuildPlugins() {
        _plugins = Object.keys(_entries).sort().map(id => _buildInfo(_entries[id]));
        _rebuildSettingsTabs();
        _rebuildSettingsCards();
        _rebuildAdditions();
    }

    function _glyph(icons) {
        return icons.find(icon => typeof icon === "string" && icon !== "" && !/[.\/]/.test(icon)) || "󰏗";
    }

    function _rebuildSettingsTabs() {
        let tabs = [];
        for (let id of Object.keys(_entries).sort().filter(isActive)) {
            let entry = _entries[id];
            let rec = _loaded[id];
            let ctx = rec ? rec.ctx : null;
            let pluginName = _resolveText(entry, ctx, entry.manifest.name, id);
            for (let st of entry.contributes.settingsTabs) {
                tabs.push({
                    "key": id + "/" + st.id,
                    "pluginId": id,
                    "id": st.id,
                    "name": _resolveText(entry, ctx, st.name, pluginName),
                    "pluginName": pluginName,
                    "icon": _glyph([st.icon, entry.manifest.icon]),
                    "keywords": _resolveText(entry, ctx, st.keywords, ""),
                    "url": rec ? Util.fileUrl(rec.root + "/" + st.file) : "",
                    "context": ctx
                });
            }
        }
        if (!_sameEntries(tabs, settingsTabs)) settingsTabs = tabs;
    }

    function _rebuildSettingsCards() {
        let cards = [];
        for (let id of Object.keys(_entries).sort().filter(isActive)) {
            let rec = _loaded[id];
            for (let card of _entries[id].contributes.settingsCards) {
                cards.push({
                    "key": id + "/" + card.id,
                    "id": card.id,
                    "page": card.page,
                    "barModule": card.barModule !== "" ? "p:" + id + "/" + card.barModule : "",
                    "version": String(_entries[id].manifest.version),
                    "url": rec ? Util.fileUrl(rec.root + "/" + card.file) : "",
                    "context": rec ? rec.ctx : null
                });
            }
        }
        if (!_sameEntries(cards, settingsCards)) settingsCards = cards;
    }

    function _rebuildAdditions() {
        let list = [];
        for (let id of Object.keys(_loaded).filter(id => _entries[id]).sort()) {
            let rec = _loaded[id];
            let hidden = _hidden(id);
            for (let part of _entries[id].contributes.additions.filter(x => hidden.indexOf(x.id) < 0)) {
                list.push({
                    "key": "p:" + id + "/" + part.id,
                    "pluginId": id,
                    "id": part.id,
                    "place": part.place,
                    "name": rec.ctx._resolve(part.name, rec.ctx.name),
                    "icon": _glyph([part.icon, _entries[id].manifest.icon]),
                    "url": part.file !== "" ? Util.fileUrl(rec.root + "/" + part.file) : "",
                    "action": JSON.stringify(part.action),
                    "bands": JSON.stringify(part.bands),
                    "targets": part.targets.join(" "),
                    "context": rec.ctx
                });
            }
        }
        if (!_sameEntries(list, additions)) additions = list;
    }

    function additionsFor(place, target) {
        return additions.filter(x => x.place === place && (!target || x.targets === "" || x.targets.split(" ").indexOf(target) >= 0));
    }

    function runAddition(entry, item) {
        _runAction(entry.context, JSON.parse(entry.action), item === undefined ? [] : [item]);
    }

    function _sameEntries(a, b) {
        return a.length === b.length && a.every((entry, i) => Object.keys(entry).every(k => entry[k] === b[i][k]));
    }

    function openSettingsTab(pluginId, tabId) {
        let entry = _entries[pluginId];
        if (!entry || !isActive(pluginId) || !entry.contributes.settingsTabs.some(t => t.id === tabId)) return false;
        ShellRouter.open("guide", "plugins:" + pluginId + "/" + tabId);
        return true;
    }

    function _rootOf(id) {
        return _loaded[id] ? _loaded[id].root : _entries[id].dir;
    }

    function _entrySig(entry) {
        return JSON.stringify([entry.source, entry.dir, entry.manifest]);
    }

    function canRun(id) {
        let entry = _entries[id];
        return !!entry && !entry.blocking && _revocation(entry) === null && _started && Config.dataReady && !globallyDisabled;
    }

    function isActive(id) {
        return canRun(id) && _isEnabled(id);
    }

    function _onSettings() {
        let sig = JSON.stringify(_cfg());
        if (sig === _settingsSig) return;
        _settingsSig = sig;
        for (let id in _cfg()) {
            if (id !== "disabled" && !_entries[id]) {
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
                let forced = _forceReload[id] === true;
                if (!isActive(id) || _loaded[id].sig !== _entrySig(_entries[id]) || forced) {
                    if (forced) {
                        let marks = Object.assign({}, _justReloaded);
                        marks[id] = true;
                        _justReloaded = marks;
                    }
                    _unload(id);
                }
            }
            for (let id of Object.keys(_entries)) {
                if (isActive(id) && !_loaded[id] && !_pending[id]) _load(id);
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
        _syncWatcher();
        _reconciling = false;
        Qt.callLater(_syncPlaces);
    }

    function _activeParts(kind) {
        let parts = [];
        for (let id of Object.keys(_entries).sort()) {
            if (isActive(id)) parts = parts.concat(_entries[id].contributes[kind].map(x => "p:" + id + "/" + x.id));
        }
        return parts;
    }

    function cleanWidgets(types) {
        let known = _activeParts("widgets");
        if (!types.some(type => WidgetRegistry.isPluginType(type) && known.indexOf(type) < 0)) return;
        _widgetPlacesSig = "";
        _syncPlaces();
    }

    function _syncPlaces() {
        if (!_discovered || !Config.dataReady) return;
        let places = {};
        try { places = JSON.parse(placesFile.text()); } catch (e) {}
        let bar = Config.getSetting("bar", {});
        let synced = Places.sync(bar, places, _activeParts("barModules").concat(_activeParts("menuItems")));
        if (JSON.stringify(synced.places) !== JSON.stringify(places)) placesFile.setText(JSON.stringify(synced.places));
        if (JSON.stringify(synced.bar) !== JSON.stringify(bar)) Config.setSetting("bar", synced.bar);

        let sig = JSON.stringify(_activeParts("widgets"));
        if (sig === _widgetPlacesSig || widgetPlacesProc.running) return;
        _widgetPlacesSig = sig;
        widgetPlacesProc.command = ["bash", Util.localPath(Qt.resolvedUrl("widget_places.sh")), Caching.getStateDir("widgets"), Caching.pluginWidgetPlaces, sig];
        widgetPlacesProc.running = true;
    }

    function _problem(id, text) {
        let map = Object.assign({}, _runtimeProblems);
        map[id] = (map[id] || []).concat([text]);
        _runtimeProblems = map;
    }

    function _load(id) {
        let entry = _entries[id];
        if (!entry) return;
        if (entry.source !== "link") {
            delete _forceReload[id];
            _loadFrom(id, entry.dir);
            return;
        }
        let n = _revNext[id] || 0;
        _revNext[id] = n + 1;
        let dest = Caching.pluginRunRoot + "/" + id + "/rev-" + n;
        let sig = _entrySig(entry);
        _pending[id] = true;
        delete _forceReload[id];
        _run(["bash", "-c", 'rm -rf "$2" && mkdir -p "$(dirname "$2")" && cp -r "$1" "$2"', "_", entry.realDir, dest], (code, out, err) => {
            delete _pending[id];
            let current = _entries[id];
            if (code !== 0) {
                _problem(id, _msg("plugins.problem.copyFailed", "Could not prepare the plugin for live reload: {error}", { "error": err.trim() }));
                _rebuildPlugins();
                return;
            }
            if (!current || !isActive(id) || _loaded[id] || _entrySig(current) !== sig || _forceReload[id]) {
                _reconcile();
                return;
            }
            _loadFrom(id, dest);
            _rebuildPlugins();
            _run(["bash", "-c", 'for d in "$1"/rev-*; do [ "$d" = "$2" ] || rm -rf "$d"; done', "_", Caching.pluginRunRoot + "/" + id, dest], null);
        });
    }

    function _loadFrom(id, rootPath) {
        let entry = _entries[id];
        let settings = _entrySettings(id);
        if (!_ctxComponent) _ctxComponent = Qt.createComponent("PluginContext.qml");
        if (_ctxComponent.status !== Component.Ready) {
            console.warn("[plugins] context failed to load: " + _ctxComponent.errorString());
            return;
        }
        if (!_startMarked) _markStart();
        let ctx = _ctxComponent.createObject(host, {
            "pluginId": id,
            "manifest": entry.manifest,
            "rootPath": rootPath,
            "revoked": _revoked(id)
        });
        if (!ctx) return;
        ctx.settingsData = settings;
        let rec = { "ctx": ctx, "root": rootPath, "main": null, "bar": [], "widgets": [], "popups": [], "menu": [], "providers": [], "tabs": [], "sig": _entrySig(entry), "settingsJson": JSON.stringify(settings) };
        _loaded[id] = rec;
        _revision++;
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
        _createProviders(id);
        _checkFiles(id);
        ctx.translationsChanged.connect(() => root._register(id));
        _rebuildLists();
        _revision++;
        if (_justReloaded[id]) {
            ctx.log.info("Reloaded after file change");
            let marks = Object.assign({}, _justReloaded);
            delete marks[id];
            _justReloaded = marks;
        }
        if (rec.main) {
            try { rec.main.loaded(); } catch (e) { ctx.log.error("loaded handler failed: " + e); }
        }
    }

    function _checkFiles(id) {
        let rec = _loaded[id];
        let c = _entries[id].contributes;
        let files = c.windows.concat(c.popups, c.launcher, c.quickActions, c.settingsTabs, c.settingsCards, c.additions).map(x => x.file);
        for (let x of c.barModules) files = files.concat([x.face], Object.keys(x.variants).map(v => x.variants[v].face));
        for (let x of c.widgets) files = files.concat(Object.keys(x.variants).map(v => x.variants[v].file));
        files.push(c.settings);
        for (let file of files.filter((f, i) => f && files.indexOf(f) === i)) {
            let comp = Qt.createComponent(Util.fileUrl(rec.root + "/" + file), Component.Asynchronous, host);
            let check = () => {
                if (comp.status === Component.Loading) return;
                if (comp.status === Component.Error && _loaded[id] === rec) {
                    let text = comp.errorString().trim();
                    rec.ctx.log.error(file + " failed to load: " + text);
                    _problem(id, _msg("plugins.problem.partFailed", "{file} failed to load: {error}", { "file": file, "error": text }));
                    _rebuildPlugins();
                }
                comp.destroy();
            };
            if (comp.status === Component.Loading) comp.statusChanged.connect(check);
            else check();
        }
    }

    function _unload(id) {
        let rec = _loaded[id];
        if (!rec) return;
        _notifyUnloading(rec);
        if (windowsHost) windowsHost.removePlugin(id);
        for (let key of rec.bar) BarModuleRegistry.unregisterModule(key);
        for (let key of rec.widgets) WidgetRegistry.unregisterType(key);
        for (let key of rec.popups) WindowRegistry.unregisterSurface(key);
        for (let key of rec.menu) BarModuleRegistry.unregisterMenuItem(key);
        if (popupHost) popupHost.dropPluginPopups(id);
        for (let provider of rec.providers) {
            if (provider.obj) provider.obj.destroy();
        }
        if (rec.main) rec.main.destroy();
        delete _loaded[id];
        _rebuildLists();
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
            "url": Util.fileUrl(rec.root + "/" + w.file),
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
                    "face": Util.fileUrl(rec.root + "/" + v.face)
                };
            }
            let defaultVariant = (bm.defaultVariant && variants[bm.defaultVariant]) ? bm.defaultVariant : (Object.keys(variants)[0] || "default");
            BarModuleRegistry.registerModule(key, {
                "name": ctx.name + ": " + ctx._resolve(bm.name, bm.id),
                "icon": typeof bm.icon === "string" ? bm.icon : fallbackIcon,
                "defaultVariant": defaultVariant,
                "face": bm.face !== "" ? Util.fileUrl(rec.root + "/" + bm.face) : "",
                "variants": variants,
                "settings": _translateSettings(entry, ctx, c.settingsSchema.filter(x => x.barModule === bm.id)),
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
                    "file": Util.fileUrl(rec.root + "/" + v.file),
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
                "additionalSettings": _editorSettings(_translateSettings(entry, ctx, wd.settings)),
                "pluginId": id
            });
            if (rec.widgets.indexOf(key) < 0) rec.widgets.push(key);
        }

        for (let pd of c.popups) {
            let key = "p:" + id + "/" + pd.id;
            WindowRegistry.registerSurface(key, { "w": pd.width, "h": pd.height, "comp": Util.fileUrl(rec.root + "/" + pd.file), "anchor": pd.anchor });
            if (rec.popups.indexOf(key) < 0) rec.popups.push(key);
        }

        let tabs = [];
        for (let qa of c.quickActions) {
            tabs.push({
                "key": "p:" + id + "/" + qa.id,
                "pluginId": id,
                "id": qa.id,
                "name": ctx._resolve(qa.name, qa.id),
                "icon": typeof qa.icon === "string" ? qa.icon : fallbackIcon,
                "url": Util.fileUrl(rec.root + "/" + qa.file)
            });
        }
        rec.tabs = tabs;

        for (let mi of c.menuItems) {
            let key = "p:" + id + "/" + mi.id;
            BarModuleRegistry.registerMenuItem(key, {
                "name": ctx._resolve(mi.name, mi.id),
                "icon": typeof mi.icon === "string" ? mi.icon : fallbackIcon,
                "pluginId": id,
                "pluginName": ctx.name,
                "action": mi.action
            });
            if (rec.menu.indexOf(key) < 0) rec.menu.push(key);
        }
        for (let provider of rec.providers) _nameProvider(provider, ctx);
        _rebuildLists();
    }

    function _nameProvider(provider, ctx) {
        provider.name = ctx._resolve(provider.def.name, provider.id);
        provider.placeholder = ctx._resolve(provider.def.placeholder, "");
    }

    function _createProviders(id) {
        let rec = _loaded[id];
        let entry = _entries[id];
        let ctx = rec.ctx;
        let fallbackIcon = typeof entry.manifest.icon === "string" ? entry.manifest.icon : "󰏗";
        for (let lp of entry.contributes.launcher) {
            let comp = Qt.createComponent(Util.fileUrl(rec.root + "/" + lp.file));
            let obj = comp.status === Component.Ready ? comp.createObject(host, { "plugin": ctx, "providerId": lp.id }) : null;
            if (!obj) {
                if (comp.status === Component.Ready) ctx.log.error("launcher provider " + lp.id + " could not be created");
                continue;
            }
            let provider = {
                "def": lp,
                "key": "p:" + id + "/" + lp.id,
                "pluginId": id,
                "id": lp.id,
                "icon": typeof lp.icon === "string" ? lp.icon : fallbackIcon,
                "prefix": lp.prefix,
                "global": lp.global,
                "tab": lp.tab,
                "obj": obj
            };
            _nameProvider(provider, ctx);
            rec.providers.push(provider);
        }
    }

    function _rebuildLists() {
        let providers = [];
        let tabs = [];
        for (let id of Object.keys(_loaded).sort()) {
            providers = providers.concat(_loaded[id].providers);
            tabs = tabs.concat(_loaded[id].tabs);
        }
        launcherProviders = providers;
        quickActionTabs = tabs;
        _rebuildAdditions();
    }

    function _barAnchor(pluginId, popupId) {
        let screen = Compositor.focusedScreen();
        let bar = screen ? SurfaceRegistry.windowOf("bars", screen.name) : null;
        if (!bar) return null;
        let ids = _entries[pluginId].contributes.barModules.map(m => m.id);
        for (let id of ids.filter(m => m === popupId).concat(ids.filter(m => m !== popupId))) {
            let module = bar.snapshotItem.getModuleItem("p:" + pluginId + "/" + id);
            if (module && module.effectiveVisible) return module.faceItem.screenAnchorFor(module.faceItem);
        }
        return null;
    }

    function popupAction(pluginId, popupId, action, anchor) {
        let entry = _entries[pluginId];
        if (!_loaded[pluginId] || ["open", "close", "toggle"].indexOf(action) < 0) return false;
        if (!entry.contributes.popups.some(p => p.id === popupId)) return false;
        if (anchor || action !== "close") popupAnchor = anchor || _barAnchor(pluginId, popupId);
        ShellRouter[action]("p:" + pluginId + "/" + popupId, "", anchor ? anchor.screen : null);
        return true;
    }

    function runMenuItem(key) {
        let def = BarModuleRegistry.pluginMenuItems[key];
        let ctx = def ? contextFor(def.pluginId) : null;
        if (ctx) _runAction(ctx, def.action, []);
    }

    function _runAction(ctx, action, extra) {
        try {
            if (action.ipc !== undefined) {
                let ex = ipcExcluded();
                let handler = ctx.ipcObjects.find(o => typeof o[action.ipc] === "function" && !ex[action.ipc]);
                if (handler) handler[action.ipc].apply(handler, Util.toArray(action.args).concat(extra));
                else ctx.log.warn("button ipc method not found: " + action.ipc);
            } else if (action.window !== undefined) {
                ctx.windows.toggle(action.window);
            } else if (action.popup !== undefined) {
                ctx.popups.toggle(action.popup);
            }
        } catch (e) {
            ctx.log.error("button failed: " + e);
        }
    }

    function _run(argv, cb) {
        let proc = runComp.createObject(host, { "command": argv, "callback": cb });
        proc.running = true;
    }

    function _syncWatcher() {
        let watched = [];
        if (!globallyDisabled) {
            for (let id of Object.keys(_entries).sort()) {
                if (_entries[id].source === "link" && _isEnabled(id)) watched.push(id + "=" + _entries[id].realDir);
            }
        }
        if (JSON.stringify(watched) === JSON.stringify(_watched)) return;
        _watched = watched;
        watchProc.running = false;
        if (watched.length === 0) return;
        watchProc.command = ["python3", "-I", Util.localPath(Qt.resolvedUrl("watch.py"))].concat(watched);
        watchProc.running = true;
    }

    function _onLinkedChange(id) {
        if (!_entries[id]) return;
        _forceReload[id] = true;
        discover();
    }

    on_OnlineChanged: if (_online && _followsRegistry) _refreshRevoked()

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
        args = args.concat(["--plugins-dir", Caching.pluginsDir, "--lock", Caching.pluginsLock, "--staging-dir", Caching.pluginsStaging, "--data-dir", Caching.pluginDataRoot, "--cache-dir", Caching.pluginCacheRoot, "--registry-cache", Caching.pluginRegistryCache]);
        if (["registry", "inspect", "install", "update"].indexOf(sub) >= 0) args = args.concat(["--registry", registrySource]);
        if (_version !== "") args = args.concat(["--serpantinum-version", _version]);
        if (_nixLockExists) args = args.concat(["--extra-lock", Caching.pluginsNixLock]);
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
        _exited = false;
        _lastError = "";
        coreProc.command = _coreArgs(_job.sub, _job.extra);
        coreProc.running = true;
    }

    function _finishJob(code, out, errText) {
        let job = _job;
        _job = null;
        let ok = code === 0;
        let json = null;
        let err = errText.trim().replace(/^serpantinum-core: /, "");
        if (ok) {
            try { json = JSON.parse(out.trim()); } catch (e) { ok = false; err = String(e); }
        }
        if (!ok && err === "") err = _msg("plugins.error.core", "Could not run serpantinum-core");
        if (!ok) _lastError = err;
        job.handler(ok, json, err);
        _busy = _job !== null || _queue.length > 0;
        _pump();
        _reloadShell();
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
        _core("inspect", [source, "--refresh"], (ok, json, err) => {
            if (cb) cb(ok ? json : null, ok ? "" : err);
            operationFinished("inspect", ok && json && json.id ? String(json.id) : "", ok, ok ? "" : err);
        });
    }

    function installApproved(id, commit, revoked, cb) {
        if (!/^[a-z0-9-]+(\.[a-z0-9-]+)+$/.test(String(id)) || !/^[0-9a-f]{40}$/.test(String(commit))) {
            _reject("install", "", cb, [false]);
            return;
        }
        _core("install", [id, "--commit", commit], (ok, json, err) => {
            if (ok && json && json.installed) {
                if (!Quickshell.env("SERPANTINUM_PLUGIN_REGISTRY")) Quickshell.execDetached(["curl", "-s", "-o", "/dev/null", "--max-time", "15", "-X", "POST", CommunityPresets.apiBase + "/v1/plugins/" + id + "/download"]);
                let revokedList = Util.toArray(revoked);
                _writePlugins(all => { all[id] = Object.assign({ "enabled": true }, all[id] || {}, { "revoked": revokedList }); });
                discover();
            } else if (ok) {
                ok = false;
                err = _msg("plugins.error.core", "Could not run serpantinum-core");
                _lastError = err;
            }
            if (cb) cb(ok, ok ? "" : err);
            operationFinished("install", id, ok, ok ? "" : err);
        });
    }

    function _refreshRevoked() {
        _core("registry", [], (ok, json) => {
            if (ok) _applyRevoked(json.revoked);
        });
    }

    function marketplace(cb) {
        _core("registry", [], (ok, json) => {
            if (ok) _applyRevoked(json.revoked);
            cb(ok && json.ok ? Util.toArray(json.plugins) : null);
        });
    }

    function checkUpdates(cb, refresh) {
        _core("update", refresh ? ["--check", "--refresh"] : ["--check"], (ok, json, err) => {
            if (ok) {
                let map = {};
                for (let u of Util.toArray(json.updates)) map[u.id] = u;
                _updates = map;
            }
            if (cb) cb(ok, ok ? "" : err);
            operationFinished("checkUpdates", "", ok, ok ? "" : err);
        });
    }

    function update(ids, cb) {
        if (ids.length === 0 || ids.some(_badArgument)) {
            _reject("update", ids.join(" "), cb, [false]);
            return;
        }
        _updateError = "";
        _core("update", ids.concat(["--approved"]), (ok, json, err) => {
            if (ok && json && Array.isArray(json.failed) && json.failed.length > 0) {
                ok = false;
                err = json.failed.map(f => f.id + ": " + f.error).join("; ");
                _lastError = err;
                _updateError = err;
            }
            discover();
            checkUpdates();
            if (cb) cb(ok, ok ? "" : err);
            operationFinished("update", ids.join(" "), ok, ok ? "" : err);
        });
    }

    function remove(id, purge, cb) {
        if (_badArgument(id)) {
            _reject("remove", "", cb, [false]);
            return;
        }
        _core("remove", purge ? [id, "--purge"] : [id], (ok, json, err) => {
            if (ok) {
                forget(id);
                discover();
            }
            if (cb) cb(ok, ok ? "" : err);
            operationFinished("remove", id, ok, ok ? "" : err);
        });
    }

    Item {
        id: host
        visible: false
    }

    Component {
        id: runComp
        Process {
            id: proc
            property var callback: null
            property bool exited: false

            function finish(code) {
                exited = true;
                if (callback) callback(code, outCollector.text, errCollector.text);
                destroy();
            }

            stdout: StdioCollector { id: outCollector }
            stderr: StdioCollector { id: errCollector }
            onExited: (exitCode) => proc.finish(exitCode)
            onRunningChanged: if (!running && !exited) finish(-1)
        }
    }

    Process {
        id: watchProc
        stdout: SplitParser {
            onRead: id => root._onLinkedChange(id)
        }
    }

    Timer {
        interval: 24 * 60 * 60 * 1000
        repeat: true
        triggeredOnStart: true
        running: root._followsRegistry
        onTriggered: root._refreshRevoked()
    }

    FileView {
        id: revokedFile
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root._readRevoked()
    }

    FileView {
        id: nixLockFile
        path: Caching.pluginsNixLock
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            root._nixLockExists = true;
            root.discover();
        }
        onLoadFailed: root._nixLockExists = false
    }

    Process {
        id: discoverProc
        stdout: StdioCollector { id: discoverOut }
        onExited: {
            if (root._rediscover) {
                root._rediscover = false;
                root.discover();
            } else {
                root._onDiscovered(discoverOut.text);
            }
        }
    }

    FileView {
        id: placesFile
        path: Caching.pluginPlaces
        blockLoading: true
        blockWrites: true
        printErrors: false
    }

    Process {
        id: widgetPlacesProc
        onExited: root._syncPlaces()
    }

    Process {
        id: coreProc
        stdout: StdioCollector { id: coreOut }
        stderr: StdioCollector { id: coreErr }
        onExited: (exitCode) => {
            root._exited = true;
            root._finishJob(exitCode, coreOut.text, coreErr.text);
        }
        onRunningChanged: if (!running && root._job !== null && !root._exited) root._finishJob(-1, "", "")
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
        id: reloadFile
        path: Caching.runDir + "/plugin_reload.json"
        preload: false
        blockLoading: true
        blockWrites: true
        printErrors: false
    }

    FileView {
        id: startFile
        path: Caching.runDir + "/plugin_start.json"
        preload: false
        blockLoading: true
        blockWrites: true
        printErrors: false
    }

    Connections {
        target: Config
        function onRawSettingsChanged() {
            root._onSettings();
            Qt.callLater(root._syncPlaces);
        }
        function onDataReadyChanged() {
            root._onSettings();
            root._reconcile();
        }
        function onSettingsLoaded() { root._reloadShell(); }
    }

    Connections {
        target: NotificationManager
        function onIsStartupChanged() {
            root._finishReload();
            if (root._crashNotice) ShellRouter.open("guide", "plugins");
            root._crashNotice = false;
        }
    }

    Connections {
        target: I18n
        function onLanguageChanged() {
            for (let id of Object.keys(root._loaded)) root._register(id);
            root._rebuildPlugins();
        }
    }
}
