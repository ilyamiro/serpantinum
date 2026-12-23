pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "DirState.js" as DirState

QtObject {
    id: root

    readonly property string serpantinumDir: Quickshell.env("SERPANTINUM_DIR") || ""
    readonly property string qsDir: Quickshell.env("QS_DIR") || ""

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string xdgRuntimeDir: Quickshell.env("XDG_RUNTIME_DIR") || ""
    readonly property string xdgConfigHome: Quickshell.env("XDG_CONFIG_HOME") || (home + "/.config")
    readonly property string xdgDataHome: Quickshell.env("XDG_DATA_HOME") || (home + "/.local/share")
    readonly property string xdgStateHome: Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")
    readonly property string xdgCacheHome: Quickshell.env("XDG_CACHE_HOME") || (home + "/.cache")
    readonly property string xdgPicturesDir: xdgUserDir("PICTURES", "Pictures")
    readonly property string xdgVideosDir: xdgUserDir("VIDEOS", "Videos")

    readonly property string configDir: Quickshell.env("QS_CONFIG_DIR") || (xdgConfigHome + "/serpantinum")
    readonly property string dataDir: Quickshell.env("QS_DATA_DIR") || (xdgDataHome + "/serpantinum")
    readonly property string stateDir: Quickshell.env("QS_STATE_DIR") || (xdgStateHome + "/serpantinum")
    readonly property string cacheDir: Quickshell.env("QS_CACHE_DIR") || (xdgCacheHome + "/serpantinum")
    readonly property string runDir: Quickshell.env("QS_RUN_DIR") || ((xdgRuntimeDir !== "" ? xdgRuntimeDir : "/tmp") + "/serpantinum")
    readonly property string logDir: Quickshell.env("QS_LOG_DIR") || (runDir + "/logs")

    property FileView _userDirsFile: FileView {
        path: root.xdgConfigHome + "/user-dirs.dirs"
        blockLoading: true
        printErrors: false
    }

    function fileUrl(path) {
        let p = String(path || "");
        if (p === "" || /^[a-z]+:/.test(p)) return p;
        return "file://" + p.split("/").map(encodeURIComponent).join("/");
    }

    function xdgUserDir(kind, fallback) {
        let name = "XDG_" + kind + "_DIR";
        let dir = Quickshell.env(name) || "";
        if (!dir && _userDirsFile) {
            let match = (_userDirsFile.text() || "").match(new RegExp("^\\s*" + name + "\\s*=\\s*\"?([^\"\\n]*)\"?", "m"));
            if (match) dir = match[1].replace(/\$\{HOME\}|\$HOME/g, home);
        }
        dir = dir.replace(/\/+$/, "");
        return (!dir || dir === home) ? (home + "/" + fallback) : dir;
    }

    function _flushPendingDirs() {
        let batch = DirState.drain();
        if (batch.length > 0) Quickshell.execDetached(["mkdir", "-p"].concat(batch));
    }

    function _ensureDir(dirPath) {
        if (DirState.claim(dirPath)) Qt.callLater(root._flushPendingDirs);
    }

    function _ensureSubdir(base, envName, sub) {
        if (!sub || sub === "serpantinum" || base.endsWith("/" + sub)) {
            _ensureDir(base);
            return base;
        }
        let envPath = Quickshell.env(envName + "_" + sub.toUpperCase());
        let finalPath = envPath ? envPath : (base + "/" + sub);
        _ensureDir(finalPath);
        return finalPath;
    }

    function getConfigDir(widgetName) {
        return _ensureSubdir(configDir, "QS_CONFIG", widgetName);
    }

    function getDataDir(widgetName) {
        return _ensureSubdir(dataDir, "QS_DATA", widgetName);
    }

    readonly property string xdgDataHome: Quickshell.env("XDG_DATA_HOME") ? Quickshell.env("XDG_DATA_HOME") : (home + "/.local/share")
    readonly property string xdgCacheHome: Quickshell.env("XDG_CACHE_HOME") ? Quickshell.env("XDG_CACHE_HOME") : (home + "/.cache")
    readonly property string xdgConfigHome: Quickshell.env("XDG_CONFIG_HOME") ? Quickshell.env("XDG_CONFIG_HOME") : (home + "/.config")
    readonly property string xdgStateHome: Quickshell.env("XDG_STATE_HOME") ? Quickshell.env("XDG_STATE_HOME") : (home + "/.local/state")

    readonly property string pluginsDir: xdgDataHome + "/serpantinum/plugins"
    readonly property string pluginsLock: xdgStateHome + "/serpantinum/plugins.lock.json"
    readonly property string pluginsNixLock: xdgConfigHome + "/serpantinum/plugins.nix.json"
    readonly property string pluginsStaging: xdgCacheHome + "/serpantinum/plugin-staging"
    readonly property string pluginDataRoot: xdgDataHome + "/serpantinum/plugin-data"
    readonly property string pluginCacheRoot: xdgCacheHome + "/serpantinum/plugins"
    readonly property string pluginRunRoot: runDir + "/plugins"
    readonly property string coreBinary: Quickshell.env("SERPANTINUM_CORE") ? Quickshell.env("SERPANTINUM_CORE") : "serpantinum-core"

    function getCacheDir(widgetName) {
        return _ensureSubdir(cacheDir, "QS_CACHE", widgetName);
    }

    function getStateDir(widgetName) {
        return _ensureSubdir(stateDir, "QS_STATE", widgetName);
    }

    function getRunDir(widgetName) {
        return _ensureSubdir(runDir, "QS_RUN", widgetName);
    }

    function getLogDir(widgetName) {
        return _ensureSubdir(logDir, "QS_LOG", widgetName);
    }
}
