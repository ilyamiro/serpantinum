pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"
import "../../lock/redactor"
import "CommunityPresetSafety.js" as Safety
import "PresetLayout.js" as Layout

Item {
    id: root

    readonly property string apiBase: (Quickshell.env("SERPANTINUM_PRESETS_API") || "https://api.serpantinum.dev").replace(/\/+$/, "")
    readonly property string siteBase: (Quickshell.env("SERPANTINUM_SITE") || "https://serpantinum.dev").replace(/\/+$/, "")
    readonly property string siteOrigin: (root.siteBase.match(/^https?:\/\/[^\/]+/) || [root.siteBase])[0]
    readonly property string uploadUrl: root.siteBase + "/presets/upload"
    readonly property string browseUrl: root.siteBase + "/presets"
    readonly property bool devApi: /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(root.apiBase)

    readonly property string assetsDir: Caching.serpantinumDir ? (Caching.serpantinumDir + "/assets") : (Caching.qsDir ? (Caching.qsDir + "/../assets") : "")
    readonly property string communityDir: Caching.dataDir + "/community-presets"
    readonly property string starredFile: root.communityDir + "/starred.txt"
    readonly property string handlerScript: Caching.serpantinumDir ? (Caching.serpantinumDir + "/scripts/preset_url.sh") : ""
    readonly property string versionFile: Caching.serpantinumDir ? (Caching.serpantinumDir + "/version.txt") : ""

    readonly property var urlPrefixes: {
        let list = [
            "https://raw.githubusercontent.com/ilyamiro/serpantinum-presets/",
            "https://github.com/ilyamiro/serpantinum-presets/releases/download/"
        ];
        if (root.devApi) list.push(root.apiBase + "/dev-files/");
        return list;
    }

    readonly property var machineSpecificPaths: [["general", "location"], ["general", "avatarPath"], ["notifications", "soundFile"], ["notifications", "emptyGraphicPath"], ["wallpaperDir"], ["wallpaper_dir"], ["screenshotDir"]]

    property var allowlist: null
    readonly property bool ready: root.allowlist !== null
    property string shellVersion: ""

    property var installed: []
    property var starred: ({})
    property string installingId: ""
    property string pendingApplyId: ""
    property string lastError: ""
    readonly property int maxSharedImages: 10
    readonly property int maxSharedClips: 10

    property bool popupOpen: false
    property string popupId: ""
    property var popupDetail: null
    property string popupState: "loading"
    property var popupRequest: null
    property string popupMode: "remote"
    property var popupFile: null

    readonly property string extractRoot: Caching.cacheDir + "/preset-files"
    readonly property string widgetImagesDir: Caching.dataDir + "/widget-images"
    readonly property string userFontsDir: Caching.stateDir + "/fonts"
    readonly property var fontExtensions: ["ttf", "otf", "ttc"]

    property real installProgress: -1

    signal installFinished(string id, bool ok)

    function validId(id) {
        return /^[a-z0-9]{6,32}$/.test(String(id || ""));
    }

    function allowedUrl(url) {
        let value = String(url || "");
        for (let i = 0; i < root.urlPrefixes.length; i++) {
            if (value.indexOf(root.urlPrefixes[i]) === 0 && value.indexOf("..") === -1) return true;
        }
        return false;
    }

    function safeImage(url) {
        return root.allowedUrl(url) ? url : "";
    }

    function safeAvatar(url) {
        let value = String(url || "");
        return /^https:\/\/avatars\.githubusercontent\.com\/[A-Za-z0-9\/?=&._-]+$/.test(value) && value.indexOf("..") === -1 ? value : "";
    }

    function plain(value) {
        try {
            return JSON.parse(JSON.stringify(value === undefined ? null : value));
        } catch (e) {
            return null;
        }
    }

    function sanitize(settings, plugins) {
        let clean = Safety.sanitize(root.allowlist, root.keepPlugins(settings, plugins));
        if (Object.keys(clean).length === 0) return clean;
        if (!clean.theme || typeof clean.theme !== "object") clean.theme = {};
        if (clean.theme.christmasDecorations === undefined) clean.theme.christmasDecorations = false;
        return clean;
    }

    function sanitizeWidgets(list, plugins) {
        return Safety.sanitizeWidgets(root.allowlist, root.keepPlugins(list, plugins));
    }

    function keepPlugins(value, ids) {
        return Safety.keepPlugins(root.plain(value), ids);
    }

    function missingPlugins(preset) {
        let used = preset ? root.plain(preset.plugins) : null;
        if (Array.isArray(used)) {
            return Safety.pluginList(used).filter(p => !PluginManager.pluginInfo(p.id) || !PluginManager.isActive(p.id));
        }
        return Object.keys(used || {}).filter(id => used[id].enabled && (!PluginManager.pluginInfo(id) || !PluginManager.canRun(id))).map(id => ({ id: id, name: used[id].name }));
    }

    function notifyMissing(plugins) {
        if (plugins.length === 0) return;
        SysNotif.send({
            app: "Serpantinum",
            title: I18n.t("guide.general.presets.missing_plugins.title", "Some plugins are missing"),
            body: I18n.t("guide.general.presets.missing_plugins.body", { names: plugins.map(p => p.name).join(", ") }),
            icon: "dialog-information"
        });
    }

    function sanitizeLockscreen(data, plugins) {
        return Safety.sanitizeLockscreen(root.allowlist, root.keepPlugins(data, plugins));
    }

    function applyLockscreen(data) {
        if (!data || !LockLayoutStore.applyData(data)) return;
        LockLayoutStore.setReference(LockLayoutStore.screenW, LockLayoutStore.screenH);
        LockLayoutStore.saveNow();
    }

    function getJson(path, callback) {
        let xhr = new XMLHttpRequest();
        xhr.timeout = 15000;
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (xhr.status === 0) {
                callback("offline", null);
            } else if (xhr.status < 200 || xhr.status >= 300) {
                callback(xhr.status === 404 ? "notfound" : "error", null);
            } else {
                try {
                    callback("", JSON.parse(xhr.responseText));
                } catch (e) {
                    callback("error", null);
                }
            }
        };
        xhr.open("GET", root.apiBase + path);
        xhr.setRequestHeader("Accept", "application/json");
        xhr.send();
        return xhr;
    }

    function pingDownload(id) {
        let xhr = new XMLHttpRequest();
        xhr.open("POST", root.apiBase + "/v1/presets/" + id + "/download");
        xhr.send();
    }

    function desktopEntryExists(id) {
        id = String(id || "");
        return id !== "" && !!(DesktopEntries.byId(id) || DesktopEntries.byId(id.replace(/\.desktop$/, "")));
    }

    function withInstalledDockApps(settings) {
        let entries = DesktopEntries.applications ? DesktopEntries.applications.values : [];
        if (!settings.dock || !Array.isArray(settings.dock.apps) || !entries || entries.length === 0) return settings;
        let result = JSON.parse(JSON.stringify(settings));
        result.dock.apps = result.dock.apps.filter(app => app && root.desktopEntryExists(app.desktop_id || app.id));
        return result;
    }

    function withLocalMachineSettings(settings) {
        let result = JSON.parse(JSON.stringify(settings));
        let current = Config.rawSettings || {};
        for (let i = 0; i < root.machineSpecificPaths.length; i++) {
            let path = root.machineSpecificPaths[i];
            let key = path[path.length - 1];
            let src = path.length > 1 ? current[path[0]] : current;
            if (!src || src[key] === undefined) continue;
            let dst = result;
            if (path.length > 1) {
                if (!dst[path[0]] || typeof dst[path[0]] !== "object") dst[path[0]] = {};
                dst = dst[path[0]];
            }
            if (dst[key] === undefined) dst[key] = src[key];
        }
        if (result.bar && Array.isArray(result.bar.sysmonStats) && result.bar.sysmonStats.indexOf("gpu") === -1) {
            let curStats = (current.bar && Array.isArray(current.bar.sysmonStats)) ? current.bar.sysmonStats : ["cpu", "gpu", "ram", "temp"];
            if (curStats.indexOf("gpu") !== -1) {
                let cpuIdx = result.bar.sysmonStats.indexOf("cpu");
                if (cpuIdx !== -1) result.bar.sysmonStats.splice(cpuIdx + 1, 0, "gpu");
                else result.bar.sysmonStats.unshift("gpu");
            }
        }
        delete result.plugins;
        if (current.plugins !== undefined) result.plugins = JSON.parse(JSON.stringify(current.plugins));
        return result;
    }

    function mergeSettings(base, patch) {
        let result = JSON.parse(JSON.stringify(base));
        for (let key in patch) {
            let value = patch[key];
            let current = result[key];
            let bothObjects = value && typeof value === "object" && !Array.isArray(value) && current && typeof current === "object" && !Array.isArray(current);
            result[key] = bothObjects ? root.mergeSettings(current, value) : JSON.parse(JSON.stringify(value));
        }
        return result;
    }

    function fitWidgets(widgets, source, settings, screen) {
        let bar = (settings && Object.keys(settings).length > 0) ? settings : Config.rawSettings;
        return Layout.fit(widgets, Layout.sourceCanvas(source), { width: screen.width, height: screen.height }, Layout.barInsets(bar));
    }

    property var _applyQueue: []

    Timer {
        id: applyStageTimer
        interval: 35
        repeat: false
        onTriggered: {
            if (root._applyQueue.length === 0) return;
            let fn = root._applyQueue[0];
            root._applyQueue = root._applyQueue.slice(1);
            if (typeof fn === "function") fn();
            if (root._applyQueue.length > 0) applyStageTimer.restart();
        }
    }

    function runStaged(stages) {
        applyStageTimer.stop();
        Matugen.suppressAutoGenerate = false;
        if (!Array.isArray(stages) || stages.length === 0) {
            root._applyQueue = [];
            return;
        }
        let first = stages[0];
        root._applyQueue = stages.slice(1);
        if (typeof first === "function") first();
        if (root._applyQueue.length > 0) applyStageTimer.restart();
    }

    function applyWidgets(mon, widgets) {
        let list = (Array.isArray(widgets) ? widgets : []).map((w, i) => Object.assign({}, w, {
            wId: "w_" + Date.now() + "_" + i + "_" + Math.floor(Math.random() * 1000)
        }));
        let activeScreen = Quickshell.screens.some(s => WidgetSync.matchesMonitor(mon, s.name));
        if (!activeScreen) {
            Quickshell.execDetached(["bash", "-c",
                "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/layout.json\"",
                "_", Caching.getStateDir("widgets/" + mon), JSON.stringify(list)]);
            return;
        }
        if (list.length > 0) {
            WidgetSync.applyPreset(mon, list, true);
        } else {
            WidgetSync.clearWidgets(mon);
        }
    }

    function widgetImagePath(id, file) {
        return root.widgetImagesDir + "/" + id + "-" + file;
    }

    function withWidgetImages(list, preset) {
        let images = (preset.images && typeof preset.images === "object") ? preset.images : {};
        let out = [];
        let clips = (preset.clips && typeof preset.clips === "object") ? preset.clips : {};
        list.forEach(function(entry) {
            if (entry.type !== "image") {
                let clip = String(entry.wClip || "");
                let clipFile = clips[clip] ? String(clips[clip].file || "") : "";
                delete entry.wImage;
                delete entry.wClip;
                if (entry.type === "video" && /^clip-[0-9]$/.test(clip) && /^clip-[0-9]\.(mp4|webm|mkv|mov)$/.test(clipFile) && clipFile.indexOf(clip + ".") === 0)
                    entry.wImagePath = root.widgetImagePath(preset.id, clipFile);
                out.push(entry);
                return;
            }
            let name = String(entry.wImage || "");
            let file = images[name] ? String(images[name].file || "") : "";
            if (!/^image-[0-9]$/.test(name) || !/^image-[0-9]\.(jpg|png)$/.test(file) || file.indexOf(name + ".") !== 0) return;
            delete entry.wImage;
            entry.wImagePath = root.widgetImagePath(preset.id, file);
            out.push(entry);
        });
        return out;
    }

    function withLockImages(lock, preset) {
        if (!lock) return null;
        let images = (preset.images && typeof preset.images === "object") ? preset.images : {};
        let resolve = function(list) {
            return list.filter(function(entry) {
                let name = entry.iimage;
                if (name === "") return true;
                let file = images[name] ? String(images[name].file || "") : "";
                if (!/^image-[0-9]\.(jpg|png)$/.test(file) || file.indexOf(name + ".") !== 0) return false;
                entry.iimage = root.widgetImagePath(preset.id, file);
                return true;
            });
        };
        lock.screen = resolve(lock.screen);
        lock.items = resolve(lock.items);
        return lock;
    }

    function presetDir(id) {
        return root.communityDir + "/" + id;
    }

    function previewFile(id) {
        return "file://" + root.presetDir(id) + "/preview.jpg";
    }

    function wallpaperCopyPath(id) {
        return Wallpaper.wallpaperDir + "/serpantinum-" + id + ".jpg";
    }

    readonly property var videoExtensions: ["mp4", "webm", "mkv", "mov"]

    function videoCopyPath(id, file) {
        return Wallpaper.wallpaperDir + "/serpantinum-" + id + "." + String(file).split(".").pop();
    }

    function videoFile(preset) {
        let file = (preset && preset.video && typeof preset.video === "object") ? String(preset.video.file || "") : "";
        return /^video\.(mp4|webm|mkv|mov)$/.test(file) ? file : "";
    }

    function fontFile(preset) {
        let file = (preset && preset.font && typeof preset.font === "object") ? String(preset.font.file || "") : "";
        return /^font\.(ttf|otf|ttc)$/.test(file) ? file : "";
    }

    function fontCopyPath(id, ext) {
        return root.userFontsDir + "/preset-" + id + "." + ext;
    }

    function isInstalled(id) {
        return root.installed.some(p => p.id === id);
    }

    function reloadInstalled() {
        if (installedProc.running) {
            installedProc.reloadAgain = true;
            return;
        }
        installedProc.command = ["bash", "-c",
            "for f in \"$1\"/*/preset.json; do [[ -f \"$f\" && \"$f\" != *.part/preset.json ]] && jq -c . \"$f\" 2>/dev/null; done | jq -s .",
            "_", root.communityDir];
        installedProc.running = true;
    }

    function pathGet(obj, parts) {
        let node = obj;
        for (let i = 0; i < parts.length; i++) {
            if (!node || typeof node !== "object") return undefined;
            node = node[parts[i]];
        }
        return node;
    }

    function pathSet(obj, parts, value) {
        let node = obj;
        for (let i = 0; i < parts.length - 1; i++) {
            if (!node[parts[i]] || typeof node[parts[i]] !== "object" || Array.isArray(node[parts[i]])) node[parts[i]] = {};
            node = node[parts[i]];
        }
        node[parts[parts.length - 1]] = JSON.parse(JSON.stringify(value));
    }

    function pathDelete(obj, parts) {
        let parent = root.pathGet(obj, parts.slice(0, -1));
        if (parent && typeof parent === "object") delete parent[parts[parts.length - 1]];
    }

    function keepProtected(result, current, value, parts, pattern) {
        if (!value || typeof value !== "object" || Array.isArray(value)) return;
        for (let key in value) {
            let next = parts.concat([key]);
            if (pattern.test(key)) root.pathSet(result, next, value[key]);
            else root.keepProtected(result, current, value[key], next, pattern);
        }
    }

    function withPresetVisuals(clean) {
        let current = Config.rawSettings || {};
        let rules = root.allowlist.settings || {};
        let result = JSON.parse(JSON.stringify(current));
        let allow = rules.allow || [];
        for (let i = 0; i < allow.length; i++) root.pathDelete(result, allow[i].split("."));
        result = root.mergeSettings(result, clean);
        let pattern = new RegExp(root.allowlist.denyKeyPattern || "$^", "i");
        for (let i = 0; i < allow.length; i++) {
            let parts = allow[i].split(".");
            root.keepProtected(result, current, root.pathGet(current, parts), parts, pattern);
        }
        let deny = rules.deny || [];
        for (let i = 0; i < deny.length; i++) {
            let parts = deny[i].split(".");
            let value = root.pathGet(current, parts);
            if (value !== undefined) root.pathSet(result, parts, value);
        }
        return root.withLocalMachineSettings(result);
    }

    function apply(preset) {
        if (!root.ready || !preset || !root.validId(preset.id)) return false;
        let missing = root.missingPlugins(preset);
        let ready = Safety.pluginList(root.plain(preset.plugins)).map(p => p.id).filter(id => !missing.some(p => p.id === id));
        let settings = root.sanitize(preset.settings, ready);
        let finalSettings = Object.keys(settings).length > 0 ? root.withInstalledDockApps(root.withPresetVisuals(settings)) : null;
        let widgets = root.withWidgetImages(root.sanitizeWidgets(preset.widgets, ready), preset);
        let screen = Compositor.focusedScreen();
        let monKey = screen ? screen.name.replace(/[^a-zA-Z0-9_-]/g, "_") : "";
        let fittedWidgets = screen ? root.fitWidgets(widgets, preset, settings, screen) : null;
        let lockData = root.withLockImages(root.sanitizeLockscreen(preset.lockscreen, ready), preset);
        let hasFont = root.fontFile(preset) !== "";
        let video = root.videoFile(preset);
        let hasWall = !(preset.wallpaper === null && video === "");
        let presetId = preset.id;

        let settingsChanged = finalSettings !== null && !Config.areEqual(Config.rawSettings, finalSettings);
        let stages = [];
        if (hasWall) {
            stages.push(function() {
                if (settingsChanged) Matugen.suppressAutoGenerate = true;
                wallpaperProc.command = ["bash", "-c",
                    "if [ -n \"$4\" ] && [ -f \"$4\" ]; then src=\"$4\"; dst=\"$5\"; elif [ -f \"$1\" ]; then src=\"$1\"; dst=\"$3\"; else exit 1; fi\n"
                    + "mkdir -p \"$2\" && cp -f \"$src\" \"$dst\" && printf '%s' \"$dst\"",
                    "_", root.presetDir(presetId) + "/wallpaper.jpg", Wallpaper.wallpaperDir, root.wallpaperCopyPath(presetId),
                    video !== "" ? root.presetDir(presetId) + "/" + video : "", video !== "" ? root.videoCopyPath(presetId, video) : ""];
                wallpaperProc.running = false;
                wallpaperProc.running = true;
            });
        }
        if (settingsChanged) {
            stages.push(function() {
                Matugen.suppressAutoGenerate = false;
                Config.replaceSettings(finalSettings);
                if (hasFont) ThemeBackend.scanFonts();
            });
        } else if (hasFont) {
            stages.push(function() { ThemeBackend.scanFonts(); });
        }
        if (screen) {
            stages.push(function() {
                root.applyWidgets(monKey, fittedWidgets);
            });
        }
        if (lockData) {
            stages.push(function() {
                root.applyLockscreen(lockData);
            });
        }
        stages.push(function() { root.notifyMissing(missing); });
        root.runStaged(stages);
        return true;
    }

    function install(detail, applyAfter) {
        if (root.installingId !== "" || !detail || !root.validId(detail.id)) return false;
        let urls = [detail.presetUrl, detail.previewUrl, detail.wallpaperUrl];
        let videoUrl = String(detail.videoUrl || "");
        let video = (videoUrl.match(/\/(video\.(mp4|webm|mkv|mov))$/) || ["", ""])[1];
        if (videoUrl !== "") urls.push(videoUrl);
        let badVideo = videoUrl !== "" && (video === "" || !/^[0-9a-f]{64}$/.test(String(detail.videoSha256 || "")));
        if (badVideo || !urls.every(u => root.allowedUrl(u)) || !/^[0-9a-f]{64}$/.test(String(detail.wallpaperSha256 || ""))) {
            root.lastError = "invalid";
            root.installFinished(detail.id, false);
            return false;
        }
        let dev = root.devApi && urls.every(u => String(u).indexOf(root.apiBase + "/") === 0);
        root.lastError = "";
        root.installingId = detail.id;
        root.installProgress = -1;
        root.pendingApplyId = applyAfter ? detail.id : "";
        installProc.local = false;
        installProc.command = ["bash", "-c", root.installScript, "_",
            root.presetDir(detail.id), detail.id, detail.presetUrl, detail.previewUrl, detail.wallpaperUrl,
            detail.wallpaperSha256, dev ? "=http,https" : "=https", root.wallpaperCopyPath(detail.id), root.widgetImagesDir,
            videoUrl, video !== "" ? String(detail.videoSha256) : "", video !== "" ? root.videoCopyPath(detail.id, video) : "",
            root.userFontsDir];
        installProc.running = true;
        return true;
    }

    function toggleStar(id) {
        if (!root.validId(id)) return;
        let next = Object.assign({}, root.starred);
        if (next[id]) delete next[id];
        else next[id] = true;
        root.starred = next;
        Quickshell.execDetached(["bash", "-c", "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
            "_", root.starredFile, Object.keys(next).join("\n") + "\n"]);
    }

    function remove(id) {
        if (!root.validId(id)) return;
        if (root.starred[id]) root.toggleStar(id);
        let used = Object.values(Wallpaper.screenWallpaperPaths || {});
        let copies = [root.wallpaperCopyPath(id)].concat(root.videoExtensions.map(ext => root.videoCopyPath(id, "video." + ext)));
        let fontPreset = root.installed.find(p => p.id === id);
        let fonts = root.fontFile(fontPreset) === "" ? [] : root.fontExtensions.map(ext => root.fontCopyPath(id, ext)).filter(path => path !== ThemeBackend.activeFontPath);
        removeProc.removesFont = fonts.length > 0;
        removeProc.command = ["bash", "-c", "dir=\"$1\"; shift; rm -rf -- \"$dir\"; [ $# -gt 0 ] && rm -f -- \"$@\"; true",
            "_", root.presetDir(id)].concat(copies.filter(copy => used.indexOf(copy) === -1), fonts);
        removeProc.running = true;
    }

    function installById(id, applyAfter) {
        if (!root.validId(id) || root.installingId !== "") return;
        root.installingId = id;
        root.lastError = "";
        root.getJson("/v1/presets/" + id, function(err, data) {
            root.installingId = "";
            if (err !== "" || !data || data.id !== id) {
                root.lastError = err !== "" ? err : "error";
                root.installFinished(id, false);
                return;
            }
            root.install(data, applyAfter);
        });
    }

    function errorFor(code) {
        if (code === "offline") return I18n.t("guide.general.presets.community.offline", "Can't reach the preset store. Check your connection");
        if (code === "notfound") return I18n.t("guide.general.presets.community.notfound", "This preset no longer exists");
        if (code === "error") return I18n.t("guide.general.presets.community.error", "The preset store returned an error");
        if (code === "invalid") return I18n.t("guide.general.presets.community.file_invalid", "This file is not a valid preset");
        if (code === "toolarge") return I18n.t("guide.general.presets.community.file_toolarge", "This preset file is too large");
        if (code === "verify") return I18n.t("guide.general.presets.community.verify_failed", "The downloaded files failed verification");
        if (code !== "") return I18n.t("guide.general.presets.community.install_failed", "Could not install the preset");
        return "";
    }

    function openInstall(id) {
        if (!root.validId(id)) return false;
        if (root.popupRequest) root.popupRequest.abort();
        root.popupMode = "remote";
        root.popupFile = null;
        root.popupId = id;
        root.popupDetail = null;
        root.popupState = "loading";
        root.popupOpen = true;
        root.popupRequest = root.getJson("/v1/presets/" + id, function(err, data) {
            root.popupRequest = null;
            if (err !== "") {
                root.popupState = err;
            } else if (!data || data.id !== id) {
                root.popupState = "error";
            } else {
                root.popupDetail = data;
                root.popupState = "ready";
            }
        });
        return true;
    }

    function closePopup() {
        if (root.popupRequest) root.popupRequest.abort();
        root.popupRequest = null;
        root.popupOpen = false;
        root.popupDetail = null;
        root.installProgress = -1;
        if (root.popupMode === "file") {
            extractProc.queued = "";
            extractProc.running = false;
            root.popupFile = null;
            if (/\/preset-files$/.test(root.extractRoot)) Quickshell.execDetached(["rm", "-rf", "--", root.extractRoot]);
        }
    }

    function startExtract(path) {
        extractProc.command = ["python3", "-I", "-c", root.extractScript, path, root.extractRoot];
        extractProc.running = true;
    }

    function openInstallFile(path) {
        path = String(path || "");
        if (!root.ready || root.installingId !== "" || path.charAt(0) !== "/" || !/\.serp\.zip$/i.test(path)) return false;
        if (root.popupRequest) root.popupRequest.abort();
        root.popupRequest = null;
        root.popupMode = "file";
        root.popupFile = null;
        root.popupId = "";
        root.popupDetail = null;
        root.popupState = "loading";
        root.popupOpen = true;
        if (extractProc.running) {
            extractProc.queued = path;
            extractProc.running = false;
        } else {
            root.startExtract(path);
        }
        return true;
    }

    function installLocal(applyAfter) {
        let file = root.popupFile;
        if (root.installingId !== "" || !file || !root.validId(file.id)) return false;
        let doc = file.doc;
        let plugins = Safety.pluginList(root.plain(doc.plugins));
        let pluginIds = plugins.map(p => p.id);
        let settings = root.sanitize(doc.settings, pluginIds);
        let source = (doc.palette && typeof doc.palette === "object") ? doc.palette : ((settings.theme || {}).colors || {});
        let palette = {};
        for (let key in source) {
            if (/^[a-z0-9_]{1,24}$/.test(key) && /^#[0-9a-fA-F]{6}$/.test(String(source[key]))) palette[key] = source[key];
        }
        let images = {};
        let imageSpec = [];
        let bundled = file.images || {};
        for (let name in bundled) {
            let source = String(bundled[name]);
            if (!/^image-[0-9]$/.test(name) || !/^images\/image-[0-9]\.(jpg|jpeg|png|webp)$/.test(source)) continue;
            images[name] = { file: name + (/\.jpe?g$/.test(source) ? ".jpg" : ".png") };
            imageSpec.push(name + " " + source);
        }
        let clips = {};
        let clipSpec = [];
        let bundledClips = file.clips || {};
        for (let name in bundledClips) {
            let source = String(bundledClips[name]);
            if (!/^clip-[0-9]$/.test(name) || !/^clips\/clip-[0-9]\.(mp4|webm|mkv|mov)$/.test(source) || source.indexOf("clips/" + name + ".") !== 0) continue;
            clips[name] = { file: source.slice(6) };
            clipSpec.push(name + " " + source);
        }
        let widgets = root.sanitizeWidgets(doc.widgets, pluginIds).filter(w => w.type !== "image" || !!images[w.wImage]);
        widgets.forEach(function(w) {
            if (w.wClip !== undefined && !clips[w.wClip]) delete w.wClip;
        });
        let lockscreen = root.sanitizeLockscreen(doc.lockscreen, pluginIds);
        if (lockscreen) {
            let hasImage = entry => entry.iimage === "" || !!images[entry.iimage];
            lockscreen.screen = lockscreen.screen.filter(hasImage);
            lockscreen.items = lockscreen.items.filter(hasImage);
        }
        let font = /^fonts\/font\.(ttf|otf|ttc)$/.test(String(file.font || "")) ? String(file.font) : "";
        let wallVideo = /\.(mp4|webm|mkv|mov)$/.test(file.wallpaper);
        let video = wallVideo ? "video." + file.wallpaper.split(".").pop() : "";
        let stored = {
            format: 1,
            kind: "serpantinum-preset",
            id: file.id,
            name: String(doc.name || "").trim().slice(0, 40) || file.id,
            description: "",
            tags: [],
            author: { login: "" },
            created: Date.now(),
            shellVersion: String(doc.shellVersion || "").slice(0, 40),
            palette: palette,
            settings: settings,
            widgets: widgets,
            plugins: plugins,
            canvas: Layout.sourceCanvas(doc),
            lockscreen: lockscreen || undefined,
            images: images,
            clips: clips,
            source: "file",
            wallpaper: file.wallpaper !== "" ? { file: "wallpaper.jpg" } : null,
            video: wallVideo ? { file: video } : undefined,
            font: font !== "" ? { file: font.slice(6) } : undefined
        };
        let previewWidth = 1600;
        let scale = previewWidth / file.snapshot.width;
        let previewHeight = Math.max(1, Math.round(file.snapshot.height * scale));
        let args = [];
        let signed = v => (v >= 0 ? "+" : "-") + Math.abs(v);
        file.snapshot.layers.forEach(function(layer) {
            args.push(layer.file,
                Math.max(1, Math.round(layer.w * scale)) + "x" + Math.max(1, Math.round(layer.h * scale)),
                signed(Math.round(layer.x * scale)) + signed(Math.round(layer.y * scale)));
        });
        root.lastError = "";
        root.installingId = file.id;
        root.installProgress = -1;
        root.pendingApplyId = applyAfter ? file.id : "";
        installProc.local = true;
        installProc.command = ["bash", "-c", root.installFileScript, "_", file.dir, root.presetDir(file.id), file.wallpaper,
            wallVideo ? root.videoCopyPath(file.id, video) : root.wallpaperCopyPath(file.id), String(previewWidth), String(previewHeight), String(palette.base || "#1e1e2e"),
            JSON.stringify(stored), imageSpec.join("\n"), root.widgetImagesDir, file.id, font, root.userFontsDir, clipSpec.join("\n")].concat(args);
        installProc.running = true;
        return true;
    }

    property bool sharing: false
    property string shareLeftOut: ""

    function shareBundle(preset, dir, widgetsLayer) {
        if (!root.ready || !preset || shareProc.running || root.sharing) return;
        let saved = preset.plugins || {};
        let placed = Safety.pluginsIn(root.plain([(preset.settings || {}).bar, preset.widgets, preset.lockscreen]));
        let ids = placed.concat(Object.keys(saved).filter(id => saved[id].enabled)).filter((id, i, all) => all.indexOf(id) === i);
        if (ids.length === 0) {
            root.shareLeftOut = "";
            root.bundle(preset, dir, widgetsLayer, []);
            return;
        }
        root.sharing = true;
        PluginManager.marketplace(function(listed) {
            root.sharing = false;
            if (!listed) {
                root.notifyShareFailed();
                return;
            }
            let entry = id => listed.find(p => p.id === id);
            let plugins = ids.filter(id => entry(id) && (placed.indexOf(id) !== -1 || (entry(id).contributes || []).indexOf("windows") !== -1))
                .map(id => ({ id: id, name: entry(id).name }));
            root.shareLeftOut = placed.filter((id, i) => !entry(id) && placed.indexOf(id) === i).map(id => saved[id] ? saved[id].name : id).join(", ");
            root.bundle(preset, dir, widgetsLayer, plugins);
        });
    }

    function notifyShareFailed() {
        SysNotif.send({
            app: "Serpantinum",
            title: I18n.t("guide.general.presets.share.failed", "Could not export preset"),
            icon: "dialog-error",
            urgency: "critical"
        });
    }

    function bundle(preset, dir, widgetsLayer, plugins) {
        let pluginIds = plugins.map(p => p.id);
        shareServerProc.opened = true;
        shareServerProc.running = false;
        let snapshot = preset.snapshot || null;
        let screen = Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
        let screenKey = snapshot ? snapshot.screen : "";
        let walls = preset.wallpapers || {};
        let wall = String(walls[screenKey] || walls[Object.keys(walls)[0]] || "").replace(/^file:\/\//, "");
        if (wall.indexOf("://") !== -1 || !/\.(jpe?g|png|webp|mp4|webm|mkv|mov)$/i.test(wall)) wall = "";
        let widgetMap = preset.widgets || {};
        let widgetList = widgetMap[screenKey.replace(/[^a-zA-Z0-9_-]/g, "_")] || widgetMap[screenKey] || widgetMap[Object.keys(widgetMap)[0]] || [];
        let files = {};
        let entries = root.plain(widgetList) || [];
        let imageCount = 0;
        entries.forEach(function(entry) {
            if (!entry || entry.type !== "image") return;
            let path = String(entry.wImagePath || entry.imagePath || entry.path || "");
            if (path.indexOf("file://") === 0) path = decodeURIComponent(path.slice(7));
            let ext = (path.match(/\.(jpe?g|png|webp)$/i) || [""])[0].toLowerCase();
            if (path.charAt(0) !== "/" || ext === "") return;
            if (imageCount < root.maxSharedImages) {
                entry.wImage = "image-" + imageCount;
                files["images/" + entry.wImage + ext] = path;
            }
            imageCount++;
        });
        let clipCount = 0;
        entries.forEach(function(entry) {
            if (!entry || entry.type !== "video" || clipCount >= root.maxSharedClips) return;
            let path = String(entry.wImagePath || entry.imagePath || "");
            if (path.indexOf("file://") === 0) path = decodeURIComponent(path.slice(7));
            let ext = (path.match(/\.(mp4|webm|mkv|mov)$/i) || [""])[0].toLowerCase();
            if (path.charAt(0) !== "/" || ext === "") return;
            entry.wClip = "clip-" + clipCount;
            files["clips/" + entry.wClip + ext] = path;
            clipCount++;
        });
        let lockscreen = root.plain(preset.lockscreen);
        if (lockscreen && typeof lockscreen === "object") {
            ["screen", "items"].forEach(function(key) {
                if (!Array.isArray(lockscreen[key])) return;
                lockscreen[key] = lockscreen[key].filter(function(entry) {
                    if (!entry || typeof entry !== "object") return false;
                    let path = String(entry.iimage || "");
                    if (path === "") return true;
                    if (path.indexOf("file://") === 0) path = decodeURIComponent(path.slice(7));
                    let ext = (path.match(/\.(jpe?g|png|webp)$/i) || [""])[0].toLowerCase();
                    if (path.charAt(0) !== "/" || ext === "") return false;
                    if (imageCount < root.maxSharedImages) {
                        entry.iimage = "image-" + imageCount;
                        files["images/" + entry.iimage + ext] = path;
                    }
                    imageCount++;
                    return true;
                });
            });
        }
        if (imageCount > root.maxSharedImages) {
            SysNotif.send({
                app: "Serpantinum",
                title: I18n.t("guide.general.presets.share.failed", "Could not export preset"),
                body: I18n.t("guide.general.presets.share.too_many_images", { max: root.maxSharedImages, count: imageCount }),
                icon: "dialog-error",
                urgency: "critical"
            });
            return;
        }
        let layout = {
            width: snapshot ? snapshot.width : (screen ? screen.width : 1920),
            height: snapshot ? snapshot.height : (screen ? screen.height : 1080)
        };
        let layers = { bar: snapshot ? snapshot.bar : null, dock: snapshot ? snapshot.dock : null, widgets: (snapshot && snapshot.widgets) ? snapshot.widgets : widgetsLayer };
        for (let name in layers) {
            let layer = layers[name];
            if (!layer || !layer.file) continue;
            files[name + ".png"] = dir + "/" + layer.file;
            layout[name] = { file: name + ".png", x: layer.x, y: layer.y, w: layer.w, h: layer.h };
        }
        let doc = {
            format: 1,
            kind: "serpantinum-preset",
            name: String(preset.name || preset.id || ""),
            shellVersion: root.shellVersion,
            palette: preset.palette || ((preset.settings || {}).theme || {}).colors || {},
            settings: root.sanitize(preset.settings, pluginIds),
            widgets: root.sanitizeWidgets(entries, pluginIds),
            plugins: plugins,
            canvas: { width: layout.width, height: layout.height },
            snapshot: layout
        };
        let cleanLock = root.sanitizeLockscreen(lockscreen, pluginIds);
        if (cleanLock) {
            doc.lockscreen = cleanLock;
            ["lockscreen", "lockpanel"].forEach(function(key, index) {
                let layer = snapshot ? snapshot[key] : null;
                if (layer && layer.file) files["lock-" + index + ".png"] = dir + "/" + layer.file;
            });
        }
        let base = doc.name.replace(/[\/\\:*?"<>|\x00-\x1f\x7f]/g, "").replace(/^[\s.]+/, "").trim().replace(/\s+/g, "_").slice(0, 80) || String(preset.id);
        let fontFamily = String(((preset.settings || {}).theme || {}).fontFamily || "");
        let fontPath = fontFamily !== "" ? String((ThemeBackend.availableFontPaths || {})[fontFamily.toLowerCase()] || "") : "";
        let bundledFonts = Caching.serpantinumDir ? (Caching.serpantinumDir + "/assets/fonts") : "";
        shareProc.command = ["python3", "-I", "-c", root.bundleScript, base, JSON.stringify(doc), JSON.stringify(files), wall, fontFamily, fontPath, bundledFonts];
        shareProc.running = true;
    }

    readonly property string installScript: "dir=\"$1\"; tmp=\"$1.part\"\n"
        + "rm -rf \"$tmp\"; mkdir -p \"$tmp\" || exit 1\n"
        + "fail() { rm -rf \"$tmp\"; exit \"$1\"; }\n"
        + "proto=\"$7\"; base=\"${5%/*}\"\n"
        + "dl() { curl -fsSL --max-filesize \"$3\" --connect-timeout 15 --speed-limit 1024 --speed-time 30 --proto \"$proto\" --proto-redir =https -o \"$tmp/$2\" \"$1\"; }\n"
        + "dl \"$3\" preset.json 1M || fail 10\n"
        + "jq -e --arg id \"$2\" '.kind == \"serpantinum-preset\" and .format == 1 and .id == $id' \"$tmp/preset.json\" >/dev/null 2>&1 || fail 13\n"
        + "imgs=$(jq -r '(.images // {}) | to_entries[] | .key as $k | (.value.file // \"\") as $f | select(($k | test(\"^image-[0-9]$\")) and ($f | test(\"^image-[0-9][.](jpg|png)$\")) and ($f | startswith($k + \".\")) and ((.value.sha256 // \"\") | test(\"^[0-9a-f]{64}$\"))) | $f + \" \" + .value.sha256' \"$tmp/preset.json\") || fail 13\n"
        + "clips=$(jq -r '(.clips // {}) | to_entries[] | .key as $k | (.value.file // \"\") as $f | select(($k | test(\"^clip-[0-9]$\")) and ($f | test(\"^clip-[0-9][.](mp4|webm|mkv|mov)$\")) and ($f | startswith($k + \".\")) and ((.value.sha256 // \"\") | test(\"^[0-9a-f]{64}$\"))) | $f + \" \" + .value.sha256' \"$tmp/preset.json\") || fail 13\n"
        + "font=$(jq -r '(.font.file // \"\") as $f | (.font.sha256 // \"\") as $s | select(($f | test(\"^font[.](ttf|otf|ttc)$\")) and ($s | test(\"^[0-9a-f]{64}$\"))) | $f + \" \" + $s' \"$tmp/preset.json\") || fail 13\n"
        + "urls=(\"$3\" \"$4\" \"$5\")\n"
        + "[ -n \"${10}\" ] && urls+=(\"${10}\")\n"
        + "while read -r f sum; do [ -n \"$f\" ] && urls+=(\"$base/$f\"); done <<< \"$imgs\"$'\\n'\"$clips\"$'\\n'\"$font\"\n"
        + "size() { curl -fsSIL --connect-timeout 15 --max-time 20 --proto \"$proto\" --proto-redir =https \"$1\" | awk '/^HTTP/ { ok = $2 == 200; n = 0 } ok && tolower($1) == \"content-length:\" { n = $2 + 0 } END { if (n > 0) print n }'; }\n"
        + "progress() {\n"
        + "    local total\n"
        + "    total=$(for u in \"${urls[@]}\"; do size \"$u\" & done | awk '{ s += $1 } END { print NR, s + 0 }')\n"
        + "    [ \"${total% *}\" = \"${#urls[@]}\" ] || return\n"
        + "    while [ -d \"$tmp\" ] && kill -0 $$ 2>/dev/null; do\n"
        + "        stat -c %s \"$tmp\"/* 2>/dev/null | awk -v total=\"${total#* }\" '{ s += $1 } END { print s + 0, total }'\n"
        + "        sleep 0.2\n"
        + "    done\n"
        + "}\n"
        + "progress &\n"
        + "dl \"$4\" preview.jpg 2M || fail 11\n"
        + "dl \"$5\" wallpaper.jpg 15M || fail 12\n"
        + "[ \"$(sha256sum \"$tmp/wallpaper.jpg\" | cut -d' ' -f1)\" = \"$6\" ] || fail 14\n"
        + "for f in preview.jpg wallpaper.jpg; do [ \"$(file -b --mime-type \"$tmp/$f\")\" = image/jpeg ] || fail 15; done\n"
        + "while read -r f sum; do\n"
        + "    [ -n \"$f\" ] || continue\n"
        + "    dl \"$base/$f\" \"$f\" 3M || fail 12\n"
        + "    [ \"$(sha256sum \"$tmp/$f\" | cut -d' ' -f1)\" = \"$sum\" ] || fail 14\n"
        + "    case \"$f\" in *.png) want=image/png ;; *) want=image/jpeg ;; esac\n"
        + "    [ \"$(file -b --mime-type \"$tmp/$f\")\" = \"$want\" ] || fail 15\n"
        + "done <<< \"$imgs\"\n"
        + "while read -r f sum; do\n"
        + "    [ -n \"$f\" ] || continue\n"
        + "    dl \"$base/$f\" \"$f\" 10M || fail 12\n"
        + "    [ \"$(sha256sum \"$tmp/$f\" | cut -d' ' -f1)\" = \"$sum\" ] || fail 14\n"
        + "    case \"$(file -b --mime-type \"$tmp/$f\")\" in video/*) ;; *) fail 15 ;; esac\n"
        + "done <<< \"$clips\"\n"
        + "if [ -n \"$font\" ]; then\n"
        + "    read -r f sum <<< \"$font\"\n"
        + "    dl \"$base/$f\" \"$f\" 11M || fail 12\n"
        + "    [ \"$(sha256sum \"$tmp/$f\" | cut -d' ' -f1)\" = \"$sum\" ] || fail 14\n"
        + "    case \"$(head -c 4 \"$tmp/$f\" | od -An -tx1 | tr -d ' \\n')\" in 00010000|74727565|4f54544f|74746366) ;; *) fail 15 ;; esac\n"
        + "fi\n"
        + "video=\"${10##*/}\"\n"
        + "if [ -n \"${10}\" ]; then\n"
        + "    dl \"${10}\" \"$video\" 52M || fail 12\n"
        + "    [ \"$(sha256sum \"$tmp/$video\" | cut -d' ' -f1)\" = \"${11}\" ] || fail 14\n"
        + "    case \"$(file -b --mime-type \"$tmp/$video\")\" in video/*) ;; *) fail 15 ;; esac\n"
        + "fi\n"
        + "rm -rf \"$dir\" && mv \"$tmp\" \"$dir\" || fail 16\n"
        + "if [ -n \"${10}\" ]; then\n"
        + "    mkdir -p \"$(dirname \"${12}\")\" && cp -f \"$dir/$video\" \"${12}\" || exit 17\n"
        + "else\n"
        + "    mkdir -p \"$(dirname \"$8\")\" && cp -f \"$dir/wallpaper.jpg\" \"$8\" || exit 17\n"
        + "fi\n"
        + "mkdir -p \"$9\" || exit 17\n"
        + "for f in \"$dir\"/image-* \"$dir\"/clip-*; do [ -f \"$f\" ] && { cp -f \"$f\" \"$9/$2-${f##*/}\" || exit 17; }; done\n"
        + "for f in \"$dir\"/font.*; do [ -f \"$f\" ] && { mkdir -p \"${13}\" && cp -f \"$f\" \"${13}/preset-$2.${f##*.}\" || exit 17; }; done\n"
        + "exit 0\n"

    readonly property string bundleScript: "import json, os, shlex, subprocess, sys, zipfile\n"
        + "base, doc, files, wall, family, fontpath, bundled = sys.argv[1:8]\n"
        + "home = os.path.expanduser('~')\n"
        + "out = os.environ.get('XDG_DOWNLOAD_DIR', '')\n"
        + "if not out:\n"
        + "    conf = os.path.join(os.environ.get('XDG_CONFIG_HOME') or os.path.join(home, '.config'), 'user-dirs.dirs')\n"
        + "    try:\n"
        + "        for line in open(conf, encoding='utf-8'):\n"
        + "            if line.startswith('XDG_DOWNLOAD_DIR='):\n"
        + "                value = shlex.split(line.split('=', 1)[1])\n"
        + "                out = value[0] if value else ''\n"
        + "    except OSError:\n"
        + "        pass\n"
        + "out = out.replace('$HOME', home)\n"
        + "if not out or os.path.abspath(out) == os.path.abspath(home):\n"
        + "    out = os.path.join(home, 'Downloads')\n"
        + "doc = json.loads(doc)\n"
        + "files = {k: v for k, v in json.loads(files).items() if os.path.isfile(v)}\n"
        + "names = {os.path.splitext(k.split('/', 1)[1])[0] for k in files if k.startswith(('images/', 'clips/'))}\n"
        + "doc['widgets'] = [w for w in doc.get('widgets', []) if w.get('type') != 'image' or w.get('wImage') in names]\n"
        + "for w in doc['widgets']:\n"
        + "    if w.get('wClip') not in names:\n"
        + "        w.pop('wClip', None)\n"
        + "lock = doc.get('lockscreen')\n"
        + "if isinstance(lock, dict):\n"
        + "    for key in ('screen', 'items'):\n"
        + "        lock[key] = [i for i in lock.get(key, []) if not i.get('iimage') or i.get('iimage') in names]\n"
        + "for key in ('bar', 'dock', 'widgets'):\n"
        + "    if key in doc['snapshot'] and key + '.png' not in files:\n"
        + "        del doc['snapshot'][key]\n"
        + "if family and not fontpath:\n"
        + "    try:\n"
        + "        found, names = subprocess.run(['fc-match', '-f', '%{file}\\t%{family}', family], capture_output=True, text=True, timeout=10).stdout.split('\\t', 1)\n"
        + "        if family.lower() in [n.strip().lower() for n in names.split(',')]:\n"
        + "            fontpath = found\n"
        + "    except (OSError, ValueError, subprocess.SubprocessError):\n"
        + "        pass\n"
        + "ext = os.path.splitext(fontpath)[1].lower()\n"
        + "real = os.path.realpath(fontpath) if fontpath else ''\n"
        + "shipped = bool(bundled) and real.startswith(os.path.realpath(bundled) + os.sep)\n"
        + "if real and ext in ('.ttf', '.otf', '.ttc') and not shipped and os.path.isfile(real) and os.path.getsize(real) <= 10 * 1024 * 1024:\n"
        + "    files['fonts/font' + ext] = real\n"
        + "if wall and os.path.isfile(wall):\n"
        + "    name = 'wallpaper' + os.path.splitext(wall)[1].lower()\n"
        + "    files[name] = wall\n"
        + "    doc['wallpaper'] = name\n"
        + "still = b''\n"
        + "if doc.get('wallpaper', '').endswith(('.mp4', '.webm', '.mkv', '.mov')):\n"
        + "    def run(*cmd):\n"
        + "        try:\n"
        + "            return subprocess.run(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=30).stdout\n"
        + "        except (OSError, subprocess.SubprocessError):\n"
        + "            return b''\n"
        + "    info = dict(l.split('=', 1) for l in run('ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=height,color_space', '-of', 'default=nw=1', wall).decode().split() if '=' in l)\n"
        + "    matrix = 'bt709' if info.get('color_space') == 'unknown' and int(info.get('height', 0)) > 576 else 'auto'\n"
        + "    for seek in (['-ss', '0.5'], []):\n"
        + "        still = still or run('ffmpeg', '-nostdin', '-v', 'error', *seek, '-i', wall, '-map', '0:v:0', '-frames:v', '1', '-vf', 'scale=in_color_matrix=' + matrix + ':out_color_matrix=bt601:out_range=pc,format=yuvj444p', '-c:v', 'mjpeg', '-q:v', '2', '-f', 'image2pipe', '-')\n"
        + "os.makedirs(out, exist_ok=True)\n"
        + "target = os.path.join(out, base + '.serp.zip')\n"
        + "with zipfile.ZipFile(target + '.part', 'w', zipfile.ZIP_DEFLATED, strict_timestamps=False) as z:\n"
        + "    z.writestr('preset.json', json.dumps(doc, ensure_ascii=False))\n"
        + "    for name, src in files.items():\n"
        + "        z.write(src, name)\n"
        + "    if still:\n"
        + "        z.writestr('wallpaper-still.jpg', still)\n"
        + "os.replace(target + '.part', target)\n"
        + "print(target)\n"

    readonly property string shareServerScript: "import os, secrets, sys, threading\n"
        + "from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer\n"
        + "from urllib.parse import quote\n"
        + "path, origin = sys.argv[1:3]\n"
        + "lifetime = float(sys.argv[3]) if len(sys.argv) > 3 else 600\n"
        + "token = secrets.token_urlsafe(24)\n"
        + "name = os.path.basename(path)\n"
        + "class Handler(BaseHTTPRequestHandler):\n"
        + "    def cors(self):\n"
        + "        if self.headers.get('Origin') == origin:\n"
        + "            self.send_header('Access-Control-Allow-Origin', origin)\n"
        + "            self.send_header('Vary', 'Origin')\n"
        + "            self.send_header('Access-Control-Expose-Headers', 'Content-Disposition')\n"
        + "    def do_OPTIONS(self):\n"
        + "        self.send_response(204)\n"
        + "        self.cors()\n"
        + "        if self.headers.get('Origin') == origin:\n"
        + "            self.send_header('Access-Control-Allow-Methods', 'GET')\n"
        + "            self.send_header('Access-Control-Allow-Headers', '*')\n"
        + "            self.send_header('Access-Control-Allow-Private-Network', 'true')\n"
        + "        self.send_header('Content-Length', '0')\n"
        + "        self.end_headers()\n"
        + "    def do_GET(self):\n"
        + "        if not secrets.compare_digest(self.path, '/' + token):\n"
        + "            self.send_response(404)\n"
        + "            self.cors()\n"
        + "            self.send_header('Content-Length', '0')\n"
        + "            self.end_headers()\n"
        + "            return\n"
        + "        try:\n"
        + "            with open(path, 'rb') as f:\n"
        + "                data = f.read()\n"
        + "        except OSError:\n"
        + "            self.send_response(404)\n"
        + "            self.send_header('Content-Length', '0')\n"
        + "            self.end_headers()\n"
        + "            return\n"
        + "        self.send_response(200)\n"
        + "        self.cors()\n"
        + "        self.send_header('Content-Type', 'application/zip')\n"
        + "        self.send_header('Content-Length', str(len(data)))\n"
        + "        self.send_header('Cache-Control', 'no-store')\n"
        + "        self.send_header('Content-Disposition', \"attachment; filename*=UTF-8''\" + quote(name, safe=''))\n"
        + "        self.end_headers()\n"
        + "        self.wfile.write(data)\n"
        + "        self.wfile.flush()\n"
        + "        threading.Timer(1, lambda: os._exit(0)).start()\n"
        + "    def log_message(self, *args):\n"
        + "        pass\n"
        + "server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)\n"
        + "print(server.server_address[1], token, flush=True)\n"
        + "threading.Timer(lifetime, lambda: os._exit(0)).start()\n"
        + "server.serve_forever()\n"

    readonly property string handlerRegisterScript: "data=\"${XDG_DATA_HOME:-$HOME/.local/share}\"\n"
        + "f=\"$data/applications/serpantinum-url.desktop\"\n"
        + "mime=\"$data/mime/packages/serpantinum-preset.xml\"\n"
        + "qs=\"$(command -v quickshell 2>/dev/null)\"\n"
        + "arg() { case \"$1\" in *[!A-Za-z0-9._/+=:,-]*|'') printf '\"%s\"' \"$1\" ;; *) printf '%s' \"$1\" ;; esac; }\n"
        + "want=\"Exec=bash $(arg \"$1\") %u\"\n"
        + "[ -n \"$qs\" ] && want=\"Exec=env $(arg \"SERPANTINUM_QUICKSHELL=$qs\") bash $(arg \"$1\") %u\"\n"
        + "types=\"MimeType=x-scheme-handler/serpantinum;application/x-serpantinum-preset;\"\n"
        + "if ! printf '%s\\n' \"$2\" | cmp -s - \"$mime\" 2>/dev/null; then\n"
        + "    mkdir -p \"$(dirname \"$mime\")\" && printf '%s\\n' \"$2\" > \"$mime\" && command -v update-mime-database >/dev/null 2>&1 && update-mime-database \"$data/mime\"\n"
        + "fi\n"
        + "if ! { grep -qxF -- \"$want\" \"$f\" && grep -qxF -- \"$types\" \"$f\"; } 2>/dev/null; then\n"
        + "    mkdir -p \"$(dirname \"$f\")\" || exit 1\n"
        + "    printf '[Desktop Entry]\\nType=Application\\nName=Serpantinum\\nNoDisplay=true\\nTerminal=false\\n%s\\n%s\\n' \"$want\" \"$types\" > \"$f\" || exit 1\n"
        + "fi\n"
        + "apps=\"${XDG_CONFIG_HOME:-$HOME/.config}/mimeapps.list\"\n"
        + "for t in x-scheme-handler/serpantinum application/x-serpantinum-preset; do\n"
        + "    if command -v gio >/dev/null 2>&1; then\n"
        + "        gio mime \"$t\" 2>/dev/null | head -n 1 | grep -qF serpantinum-url.desktop || gio mime \"$t\" serpantinum-url.desktop >/dev/null 2>&1\n"
        + "    elif command -v xdg-mime >/dev/null 2>&1; then\n"
        + "        grep -qxF -- \"$t=serpantinum-url.desktop\" \"$apps\" 2>/dev/null || xdg-mime default serpantinum-url.desktop \"$t\"\n"
        + "    fi\n"
        + "    if [ -f \"$apps\" ] && awk -v key=\"$t\" -v app=\"serpantinum-url.desktop\" '\n"
        + "        /^\\[/ { inside = ($0 == \"[Added Associations]\"); next }\n"
        + "        inside && index($0, key \"=\") == 1 {\n"
        + "            v = substr($0, length(key) + 2)\n"
        + "            if (v != \"\" && substr(v, length(v)) != \";\") v = v \";\"\n"
        + "            if (index(\";\" v, \";\" app \";\") > 0) found = 1\n"
        + "        }\n"
        + "        END { exit (found ? 0 : 1) }\n"
        + "    ' \"$apps\"; then\n"
        + "        continue\n"
        + "    fi\n"
        + "    mkdir -p \"$(dirname \"$apps\")\" && touch \"$apps\" || continue\n"
        + "    awk -v key=\"$t\" -v app=\"serpantinum-url.desktop\" '\n"
        + "        function add() { if (!done) print key \"=\" app \";\"; done = 1 }\n"
        + "        /^\\[/ { if (inside) add(); inside = ($0 == \"[Added Associations]\"); if (inside) seen = 1; print; next }\n"
        + "        inside && index($0, key \"=\") == 1 {\n"
        + "            v = substr($0, length(key) + 2)\n"
        + "            if (index(\";\" v, \";\" app \";\") == 0) { if (v != \"\" && substr(v, length(v)) != \";\") v = v \";\"; v = app \";\" v }\n"
        + "            print key \"=\" v; done = 1; next\n"
        + "        }\n"
        + "        { print }\n"
        + "        END { if (inside) add(); if (!seen) { print \"\"; print \"[Added Associations]\"; print key \"=\" app \";\" } }\n"
        + "    ' \"$apps\" > \"$apps.serp\" && { cmp -s \"$apps\" \"$apps.serp\" && rm -f \"$apps.serp\" || mv -f \"$apps.serp\" \"$apps\"; }\n"
        + "done\n"
        + "exit 0\n"

    readonly property string presetMimeXml: "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        + "<mime-info xmlns=\"http://www.freedesktop.org/standards/shared-mime-info\">\n"
        + "  <mime-type type=\"application/x-serpantinum-preset\">\n"
        + "    <comment>Serpantinum preset</comment>\n"
        + "    <sub-class-of type=\"application/zip\"/>\n"
        + "    <glob pattern=\"*.serp.zip\" weight=\"60\"/>\n"
        + "  </mime-type>\n"
        + "</mime-info>"

    readonly property string extractScript: "import hashlib, json, os, re, shutil, sys, tempfile, zipfile\n"
        + "src, root = sys.argv[1:3]\n"
        + "LIMIT = 110 * 1024 * 1024\n"
        + "NAME = re.compile(r'^(preset\\.json|bar\\.png|dock\\.png|widgets\\.png|wallpaper\\.(jpg|jpeg|png|webp|mp4|webm|mkv|mov)|images/image-[0-9]\\.(jpg|jpeg|png|webp)|clips/clip-[0-9]\\.(mp4|webm|mkv|mov)|fonts/font\\.(ttf|otf|ttc))$')\n"
        + "CLIP_LIMIT = 10 * 1024 * 1024\n"
        + "if os.path.getsize(src) > LIMIT:\n"
        + "    sys.exit(3)\n"
        + "with open(src, 'rb') as f:\n"
        + "    digest = hashlib.sha256(f.read()).hexdigest()\n"
        + "shutil.rmtree(root, ignore_errors=True)\n"
        + "os.makedirs(root, mode=0o700)\n"
        + "dest = tempfile.mkdtemp(dir=root)\n"
        + "try:\n"
        + "    z = zipfile.ZipFile(src)\n"
        + "    infos = z.infolist()\n"
        + "    total = 0\n"
        + "    for info in infos:\n"
        + "        name = info.filename\n"
        + "        if name.startswith('/') or '\\\\' in name or '..' in name.split('/'):\n"
        + "            sys.exit(4)\n"
        + "        total += info.file_size\n"
        + "        if name.startswith('clips/') and NAME.match(name) and info.file_size > CLIP_LIMIT:\n"
        + "            sys.exit(3)\n"
        + "    if total > LIMIT:\n"
        + "        sys.exit(3)\n"
        + "    present = set()\n"
        + "    budget = LIMIT\n"
        + "    for info in infos:\n"
        + "        if info.is_dir() or not NAME.match(info.filename):\n"
        + "            continue\n"
        + "        os.makedirs(os.path.dirname(os.path.join(dest, info.filename)), exist_ok=True)\n"
        + "        with z.open(info) as r, open(os.path.join(dest, info.filename), 'wb') as w:\n"
        + "            data = r.read(budget + 1)\n"
        + "            if len(data) > budget:\n"
        + "                sys.exit(3)\n"
        + "            budget -= len(data)\n"
        + "            w.write(data)\n"
        + "        present.add(info.filename)\n"
        + "    if 'preset.json' not in present:\n"
        + "        sys.exit(5)\n"
        + "    with open(os.path.join(dest, 'preset.json'), encoding='utf-8') as f:\n"
        + "        doc = json.load(f)\n"
        + "    if not isinstance(doc, dict) or doc.get('kind') != 'serpantinum-preset' or doc.get('format') != 1:\n"
        + "        sys.exit(5)\n"
        + "    snap = doc.get('snapshot') if isinstance(doc.get('snapshot'), dict) else {}\n"
        + "\n"
        + "    def num(v, lo, hi):\n"
        + "        return isinstance(v, (int, float)) and not isinstance(v, bool) and lo <= v <= hi\n"
        + "\n"
        + "    width = snap.get('width') if num(snap.get('width'), 100, 16384) else 1920\n"
        + "    height = snap.get('height') if num(snap.get('height'), 100, 16384) else 1080\n"
        + "    layers = []\n"
        + "    for key in ('widgets', 'dock', 'bar'):\n"
        + "        layer = snap.get(key)\n"
        + "        if not isinstance(layer, dict) or key + '.png' not in present:\n"
        + "            continue\n"
        + "        if not (num(layer.get('x'), -16384, 16384) and num(layer.get('y'), -16384, 16384) and num(layer.get('w'), 1, 16384) and num(layer.get('h'), 1, 16384)):\n"
        + "            continue\n"
        + "        layers.append({'file': key + '.png', 'x': layer['x'], 'y': layer['y'], 'w': layer['w'], 'h': layer['h']})\n"
        + "    walls = sorted(n for n in present if n.startswith('wallpaper.'))\n"
        + "    fonts = sorted(n for n in present if n.startswith('fonts/'))\n"
        + "    print(json.dumps({\n"
        + "        'id': 'f' + digest[:15],\n"
        + "        'dir': dest,\n"
        + "        'doc': doc,\n"
        + "        'wallpaper': walls[0] if walls else '',\n"
        + "        'font': fonts[0] if fonts else '',\n"
        + "        'images': {os.path.splitext(n[7:])[0]: n for n in sorted(present) if n.startswith('images/')},\n"
        + "        'clips': {os.path.splitext(n[6:])[0]: n for n in sorted(present) if n.startswith('clips/')},\n"
        + "        'snapshot': {'width': width, 'height': height, 'layers': layers}\n"
        + "    }))\n"
        + "except SystemExit:\n"
        + "    shutil.rmtree(dest, ignore_errors=True)\n"
        + "    raise\n"
        + "except Exception:\n"
        + "    shutil.rmtree(dest, ignore_errors=True)\n"
        + "    sys.exit(5)\n"

    readonly property string installFileScript: "src=\"$1\"; tmp=\"$2.part\"; dir=\"$2\"; wall=\"$3\"; copy=\"$4\"; pw=\"$5\"; ph=\"$6\"; bg=\"$7\"; doc=\"$8\"\n"
        + "imgs=\"$9\"; imgdir=\"${10}\"; id=\"${11}\"; font=\"${12}\"; fontdir=\"${13}\"; clips=\"${14}\"\n"
        + "shift 14\n"
        + "fail() { rm -rf \"$tmp\"; exit \"$1\"; }\n"
        + "rm -rf \"$tmp\"; mkdir -p \"$tmp\" || exit 20\n"
        + "limits=(-limit area 400MP -limit memory 1GiB -limit map 1GiB -limit disk 2GiB)\n"
        + "cmd=(magick \"${limits[@]}\")\n"
        + "video=\"\"\n"
        + "if [ -n \"$wall\" ]; then\n"
        + "    case \"${wall##*.}\" in\n"
        + "        jpg|jpeg) fmt=JPEG ;;\n"
        + "        png) fmt=PNG ;;\n"
        + "        webp) fmt=WEBP ;;\n"
        + "        mp4|webm|mkv|mov) fmt=PNG; video=\"video.${wall##*.}\" ;;\n"
        + "        *) fail 21 ;;\n"
        + "    esac\n"
        + "    still=\"$src/$wall\"\n"
        + "    if [ -n \"$video\" ]; then\n"
        + "        cp -f \"$src/$wall\" \"$tmp/$video\" || fail 22\n"
        + "        still=\"$tmp/frame.png\"\n"
        + "        ffmpeg -y -hide_banner -loglevel error -ss 0.5 -i \"$src/$wall\" -frames:v 1 \"$still\" 2>/dev/null\n"
        + "        [ -s \"$still\" ] || ffmpeg -y -hide_banner -loglevel error -i \"$src/$wall\" -frames:v 1 \"$still\" 2>/dev/null\n"
        + "    fi\n"
        + "    if [ -s \"$still\" ]; then\n"
        + "        magick \"${limits[@]}\" \"$fmt:$still[0]\" -auto-orient -strip -background black -alpha remove -alpha off -resize '3840x3840>' -quality 92 \"$tmp/wallpaper.jpg\" || fail 22\n"
        + "        cmd+=(\"$tmp/wallpaper.jpg\" -resize \"${pw}x${ph}^\" -gravity center -extent \"${pw}x${ph}\")\n"
        + "    else\n"
        + "        cmd+=(-size \"${pw}x${ph}\" \"xc:$bg\")\n"
        + "    fi\n"
        + "    rm -f \"$tmp/frame.png\"\n"
        + "else\n"
        + "    cmd+=(-size \"${pw}x${ph}\" \"xc:$bg\")\n"
        + "fi\n"
        + "while [ $# -ge 3 ]; do\n"
        + "    cmd+=(\"(\" \"PNG:$src/$1\" -resize \"$2!\" \")\" -gravity NorthWest -geometry \"$3\" -composite)\n"
        + "    shift 3\n"
        + "done\n"
        + "while read -r name f; do\n"
        + "    [ -n \"$name\" ] || continue\n"
        + "    case \"${f##*.}\" in\n"
        + "        jpg|jpeg) fmt=JPEG; out=jpg ;;\n"
        + "        png) fmt=PNG; out=png ;;\n"
        + "        webp) fmt=WEBP; out=png ;;\n"
        + "        *) fail 21 ;;\n"
        + "    esac\n"
        + "    magick \"${limits[@]}\" \"$fmt:$src/$f[0]\" -auto-orient -strip -resize '2048x2048>' \"$tmp/$name.$out\" || fail 22\n"
        + "done <<< \"$imgs\"\n"
        + "while read -r name f; do\n"
        + "    [ -n \"$name\" ] || continue\n"
        + "    case \"${f##*.}\" in mp4|webm|mkv|mov) ;; *) fail 21 ;; esac\n"
        + "    cp -f \"$src/$f\" \"$tmp/$name.${f##*.}\" || fail 22\n"
        + "done <<< \"$clips\"\n"
        + "if [ -n \"$font\" ]; then\n"
        + "    case \"$(head -c 4 \"$src/$font\" | od -An -tx1 | tr -d ' \\n')\" in\n"
        + "        00010000|74727565|4f54544f|74746366) cp -f \"$src/$font\" \"$tmp/${font#fonts/}\" || fail 22 ;;\n"
        + "    esac\n"
        + "fi\n"
        + "cmd+=(-strip -quality 85 \"$tmp/preview.jpg\")\n"
        + "\"${cmd[@]}\" || fail 23\n"
        + "printf '%s' \"$doc\" > \"$tmp/preset.json\" || fail 24\n"
        + "rm -rf \"$dir\" && mv \"$tmp\" \"$dir\" || fail 25\n"
        + "if [ -n \"$video\" ]; then\n"
        + "    mkdir -p \"$(dirname \"$copy\")\" && cp -f \"$dir/$video\" \"$copy\" || exit 26\n"
        + "elif [ -n \"$wall\" ]; then\n"
        + "    mkdir -p \"$(dirname \"$copy\")\" && cp -f \"$dir/wallpaper.jpg\" \"$copy\" || exit 26\n"
        + "fi\n"
        + "mkdir -p \"$imgdir\" || exit 26\n"
        + "for f in \"$dir\"/image-* \"$dir\"/clip-*; do [ -f \"$f\" ] && { cp -f \"$f\" \"$imgdir/$id-${f##*/}\" || exit 26; }; done\n"
        + "for f in \"$dir\"/font.*; do [ -f \"$f\" ] && { mkdir -p \"$fontdir\" && cp -f \"$f\" \"$fontdir/preset-$id.${f##*.}\" || exit 26; }; done\n"
        + "exit 0\n"

    function registerUrlHandler() {
        if (root.handlerScript === "") return;
        Quickshell.execDetached(["bash", "-c", root.handlerRegisterScript, "_", root.handlerScript, root.presetMimeXml]);
    }

    FileView {
        path: root.assetsDir !== "" ? (root.assetsDir + "/community/allowlist.json") : ""
        printErrors: false
        onLoaded: {
            try {
                let parsed = JSON.parse(text());
                root.allowlist = (parsed && typeof parsed === "object") ? parsed : null;
            } catch (e) {
                root.allowlist = null;
            }
        }
    }

    FileView {
        path: root.starredFile
        printErrors: false
        onLoaded: {
            let map = {};
            text().split("\n").map(l => l.trim()).filter(l => root.validId(l)).forEach(l => { map[l] = true; });
            root.starred = map;
        }
    }

    FileView {
        path: root.versionFile
        printErrors: false
        onLoaded: root.shellVersion = text().trim()
    }

    Process {
        id: installedProc
        property bool reloadAgain: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let list = JSON.parse(this.text.trim() || "[]");
                    list = (Array.isArray(list) ? list : []).filter(p => p && root.validId(p.id));
                    list.sort((a, b) => String(a.name || "").localeCompare(String(b.name || "")));
                    root.installed = list;
                } catch (e) { console.warn("CommunityPresets: parsing installed presets failed", e); }
                if (root.pendingApplyId !== "" && root.installingId === "") {
                    let target = root.installed.find(p => p.id === root.pendingApplyId);
                    root.pendingApplyId = "";
                    if (target) root.apply(target);
                }
            }
        }
        onExited: {
            if (!reloadAgain) return;
            reloadAgain = false;
            root.reloadInstalled();
        }
    }

    Process {
        id: extractProc
        property string queued: ""
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = this.text.trim();
                if (raw === "" || !root.popupOpen || root.popupMode !== "file") return;
                try {
                    let info = JSON.parse(raw);
                    if (!info || !root.validId(info.id) || typeof info.dir !== "string" || !info.doc) throw new Error("invalid");
                    root.popupFile = info;
                    root.popupId = info.id;
                    root.popupDetail = { id: info.id, name: String(info.doc.name || "").trim().slice(0, 40) || info.id };
                    root.popupState = "ready";
                } catch (e) {
                    root.popupState = "invalid";
                }
            }
        }
        onExited: function(exitCode) {
            if (queued !== "") {
                let next = queued;
                queued = "";
                root.startExtract(next);
                return;
            }
            if (exitCode !== 0 && root.popupOpen && root.popupMode === "file" && root.popupState === "loading") {
                root.popupState = exitCode === 3 ? "toolarge" : "invalid";
            }
        }
    }

    Process {
        id: installProc
        property bool local: false
        stdout: SplitParser {
            onRead: function(line) {
                let match = /^(\d+) (\d+)$/.exec(line);
                if (match && root.installingId !== "" && Number(match[2]) > 0) root.installProgress = Math.min(1, Number(match[1]) / Number(match[2]));
            }
        }
        onExited: function(exitCode) {
            let id = root.installingId;
            root.installingId = "";
            if (exitCode === 0) {
                if (root.installProgress >= 0) root.installProgress = 1;
                if (!installProc.local) root.pingDownload(id);
                root.reloadInstalled();
            } else {
                root.pendingApplyId = "";
                root.lastError = (exitCode >= 13 && exitCode <= 15) ? "verify" : "download";
            }
            root.installFinished(id, exitCode === 0);
        }
    }

    Process {
        id: removeProc
        property bool removesFont: false
        onExited: {
            root.reloadInstalled();
            if (removesFont) ThemeBackend.scanFonts();
        }
    }

    Process {
        id: wallpaperProc
        stdout: StdioCollector {
            onStreamFinished: {
                let target = this.text.trim();
                if (target === "") return;
                Quickshell.screens.forEach(function(screen) {
                    if (Wallpaper.getWallpaperPath(screen.name) !== target) {
                        Wallpaper.setWallpaper(screen.name, target, "fade");
                    }
                });
            }
        }
    }

    Process {
        id: shareProc
        stdout: StdioCollector {
            onStreamFinished: {
                let path = this.text.trim();
                if (path === "") return;
                SysNotif.send({
                    app: "Serpantinum",
                    title: I18n.t("guide.general.presets.share.done", "Preset exported"),
                    body: I18n.t("guide.general.presets.share.saved", { path: path }),
                    icon: "document-save"
                });
                if (root.shareLeftOut !== "") {
                    SysNotif.send({
                        app: "Serpantinum",
                        title: I18n.t("guide.general.presets.share.left_out.title", "Some plugins were left out"),
                        body: I18n.t("guide.general.presets.share.left_out.body", { names: root.shareLeftOut }),
                        icon: "dialog-information"
                    });
                }
                shareServerProc.opened = false;
                shareServerProc.command = ["python3", "-I", "-c", root.shareServerScript, path, root.siteOrigin];
                shareServerProc.running = true;
            }
        }
        onExited: function(exitCode) {
            if (exitCode !== 0) root.notifyShareFailed();
        }
    }

    Process {
        id: shareServerProc
        property bool opened: false
        stdout: SplitParser {
            onRead: function(line) {
                let match = /^(\d{1,5}) ([A-Za-z0-9_-]{20,64})$/.exec(line.trim());
                if (!match || shareServerProc.opened) return;
                shareServerProc.opened = true;
                Qt.openUrlExternally(root.uploadUrl + "?local=" + match[1] + "." + match[2]);
            }
        }
        onExited: {
            if (shareServerProc.opened) return;
            shareServerProc.opened = true;
            Qt.openUrlExternally(root.uploadUrl);
        }
    }

    IpcHandler {
        target: "presets"

        function install(id: string): bool {
            return root.openInstall(id);
        }

        function installFile(path: string): bool {
            return root.openInstallFile(path);
        }
    }

    Component.onCompleted: {
        Quickshell.execDetached(["bash", "-c", "rm -rf -- \"$1\"/*.part", "_", root.communityDir]);
        root.reloadInstalled();
    }
}
