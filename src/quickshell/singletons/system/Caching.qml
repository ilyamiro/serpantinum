pragma Singleton
import QtQuick
import Quickshell

QtObject {
    id: root

    readonly property string serpantinumDir: Quickshell.env("SERPANTINUM_DIR")
    readonly property string qsDir: Quickshell.env("QS_DIR")

    readonly property string home: Quickshell.env("HOME")
    readonly property string xdgRuntimeDir: Quickshell.env("XDG_RUNTIME_DIR")

    readonly property string cacheDir: Quickshell.env("QS_CACHE_DIR") ? Quickshell.env("QS_CACHE_DIR") : (home + "/.cache/serpantinum")
    readonly property string stateDir: Quickshell.env("QS_STATE_DIR") ? Quickshell.env("QS_STATE_DIR") : (home + "/.local/state/serpantinum")
    readonly property string runDir: Quickshell.env("QS_RUN_DIR") ? Quickshell.env("QS_RUN_DIR") : ((xdgRuntimeDir !== "" ? xdgRuntimeDir : "/tmp") + "/serpantinum")
    readonly property string logDir: Quickshell.env("QS_LOG_DIR") ? Quickshell.env("QS_LOG_DIR") : (runDir + "/logs")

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
        if (!widgetName || widgetName === "serpantinum" || cacheDir.endsWith("/" + widgetName)) {
            Quickshell.execDetached(["mkdir", "-p", cacheDir]);
            return cacheDir;
        }
        var envPath = Quickshell.env("QS_CACHE_" + widgetName.toUpperCase());
        var finalPath = envPath ? envPath : (cacheDir + "/" + widgetName);
        Quickshell.execDetached(["mkdir", "-p", finalPath]);
        return finalPath;
    }

    function getStateDir(widgetName) {
        if (!widgetName || widgetName === "serpantinum" || stateDir.endsWith("/" + widgetName)) {
            Quickshell.execDetached(["mkdir", "-p", stateDir]);
            return stateDir;
        }
        var envPath = Quickshell.env("QS_STATE_" + widgetName.toUpperCase());
        var finalPath = envPath ? envPath : (stateDir + "/" + widgetName);
        Quickshell.execDetached(["mkdir", "-p", finalPath]);
        return finalPath;
    }

    function getRunDir(widgetName) {
        if (!widgetName || widgetName === "serpantinum" || runDir.endsWith("/" + widgetName)) {
            Quickshell.execDetached(["mkdir", "-p", runDir]);
            return runDir;
        }
        var envPath = Quickshell.env("QS_RUN_" + widgetName.toUpperCase());
        var finalPath = envPath ? envPath : (runDir + "/" + widgetName);
        Quickshell.execDetached(["mkdir", "-p", finalPath]);
        return finalPath;
    }

    function getLogDir(widgetName) {
        if (!widgetName || widgetName === "serpantinum" || logDir.endsWith("/" + widgetName)) {
            Quickshell.execDetached(["mkdir", "-p", logDir]);
            return logDir;
        }
        var envPath = Quickshell.env("QS_LOG_" + widgetName.toUpperCase());
        var finalPath = envPath ? envPath : (logDir + "/" + widgetName);
        Quickshell.execDetached(["mkdir", "-p", finalPath]);
        return finalPath;
    }
}
