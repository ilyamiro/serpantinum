import QtQuick
import Quickshell.Io
import "../"

IpcHandler {
    id: root
    target: "plugins"

    function call(plugin: string, method: string, args: string): string {
        try {
            let ctx = PluginManager.contextFor(plugin);
            if (!ctx) return "error: plugin not loaded";
            let ex = PluginManager.ipcExcluded();
            if (ex[method] || method.charAt(0) === "_") return "error: unknown method";
            let handler = ctx.ipcObjects.find(o => typeof o[method] === "function");
            if (!handler) return "error: unknown method";
            let result = handler[method].apply(handler, PluginManager.ipcParseArgs(args));
            if (result === undefined || result === null) return "";
            return typeof result === "string" ? result : JSON.stringify(result);
        } catch (e) {
            return "error: " + (e && e.message ? e.message : String(e));
        }
    }

    function list(plugin: string): string {
        try {
            if (plugin !== "") {
                let ctx = PluginManager.contextFor(plugin);
                return JSON.stringify(ctx ? PluginManager.ipcMethods(ctx) : []);
            }
            let all = {};
            for (let info of PluginManager.plugins) {
                let ctx = PluginManager.contextFor(info.id);
                if (ctx) all[info.id] = PluginManager.ipcMethods(ctx);
            }
            return JSON.stringify(all);
        } catch (e) {
            return "error: " + (e && e.message ? e.message : String(e));
        }
    }

    function install(id: string): string {
        return PluginInstaller.open(id) ? "ok" : "error: not a plugin id";
    }

    function enable(id: string, on: bool): string {
        if (!Config.dataReady) return "error: not ready";
        PluginManager.setEnabled(id, on);
        Config.flushWrite();
        return "ok";
    }

    function allow(id: string, permission: string, on: bool): string {
        if (!Config.dataReady) return "error: not ready";
        PluginManager.setPermission(id, permission, on);
        Config.flushWrite();
        return "ok";
    }

    function forget(id: string): string {
        if (!Config.dataReady) return "error: not ready";
        PluginManager.forget(id);
        Config.flushWrite();
        return "ok";
    }

    function log(plugin: string): string {
        let ctx = PluginManager.contextFor(plugin);
        if (ctx) ctx.flushLog();
        return PluginManager.shellLog;
    }

    function rescan(): string {
        PluginManager.discover();
        return "ok";
    }

    function popup(plugin: string, popup: string, action: string): string {
        if (["open", "close", "toggle"].indexOf(action) < 0) return "error: unknown action";
        if (!PluginManager.contextFor(plugin)) return "error: plugin not loaded";
        return PluginManager.popupAction(plugin, popup, action) ? "ok" : "error: unknown popup";
    }

    function window(plugin: string, win: string, action: string): string {
        if (["open", "close", "toggle"].indexOf(action) < 0) return "error: unknown action";
        if (!PluginManager.contextFor(plugin)) return "error: plugin not loaded";
        return PluginManager.windowAction(plugin, win, action) ? "ok" : "error: unknown window";
    }
}
