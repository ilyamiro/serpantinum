pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Singleton {
    id: root

    property bool isChecking: false
    property string localVersion: "2.0.0"
    property string remoteVersion: ""
    property bool updateAvailable: false
    property string lastNotifiedVersion: ""

    property string stateVersion: ""
    property string packageVersion: ""

    property string state: "idle"
    property string kind: "dev"
    property string tier: ""
    property var reasons: []
    property real progress: 0.0
    property int filesDone: 0
    property int filesTotal: 0
    property string errorCode: ""
    property string errorMessage: ""
    property string logPath: ""
    property string rolledBackFrom: ""
    property string rolledBackTo: ""
    property string rollbackReason: ""
    property bool rollbackDismissed: false
    property bool terminalMissing: false

    property bool _started: false
    property string _lastNotifiedKey: ""

    readonly property string engineScript: (typeof Caching !== "undefined" && Caching.serpantinumDir)
        ? (Caching.serpantinumDir + "/scripts/update/engine.py")
        : ""
    readonly property string terminalScript: (typeof Caching !== "undefined" && Caching.serpantinumDir)
        ? (Caching.serpantinumDir + "/scripts/update/open_terminal.sh")
        : ""
    readonly property string cliPath: (typeof Caching !== "undefined" && Caching.serpantinumDir)
        ? (Caching.serpantinumDir + "/../bin/serpantinum")
        : "serpantinum"
    readonly property string updateStateDir: (typeof Caching !== "undefined")
        ? (Caching.stateDir + "/update")
        : ""
    readonly property int checkIntervalMs: {
        let raw = Quickshell.env("SERPANTINUM_UPDATE_CHECK_INTERVAL");
        let secs = raw ? parseFloat(raw) : 3600;
        if (isNaN(secs) || secs < 5) secs = 3600;
        return Math.round(secs * 1000);
    }
    readonly property int confirmDelayMs: {
        let raw = Quickshell.env("SERPANTINUM_UPDATE_CONFIRM_DELAY");
        let secs = raw ? parseFloat(raw) : 20;
        if (isNaN(secs) || secs < 1) secs = 20;
        return Math.round(secs * 1000);
    }

    function start() {
        if (root._started) return;
        root._started = true;
        if (root.updateStateDir) {
            root.logPath = root.updateStateDir + "/update.log";
        }
        statusFileView.reload();
        notifiedFileView.reload();
        if (root.engineScript) {
            statusProc.running = true;
            confirmTimer.interval = root.confirmDelayMs;
            confirmTimer.restart();
            startupTimer.restart();
        }
    }

    function syncLocalVersion() {
        if (root.stateVersion !== "") {
            root.localVersion = root.stateVersion;
        } else if (root.packageVersion !== "") {
            root.localVersion = root.packageVersion;
        }
    }

    function formatReason(reason) {
        if (!reason) return "";
        if (reason === "system_rev") return I18n.t("updater.reasons.system_rev") || "System packages or configuration";
        if (reason === "quickshell") return I18n.t("updater.reasons.quickshell") || "Newer Quickshell version";
        if (reason === "ski") return I18n.t("updater.reasons.ski") || "Newer Ski version";
        if (reason.indexOf("migration:") === 0) {
            return I18n.t("updater.reasons.migration", { id: reason.substring("migration:".length) }) || "System migration";
        }
        if (reason.indexOf("build:") === 0) {
            return I18n.t("updater.reasons.build", { name: reason.substring("build:".length) }) || "Building daemon from source";
        }
        return reason;
    }

    function _openAboutTab() {
        let serpDir = (typeof Caching !== "undefined" && Caching.serpantinumDir) ? Caching.serpantinumDir : "";
        if (serpDir) {
            Quickshell.execDetached(["bash", "-c", "[ -f \"$1/scripts/settings.sh\" ] && exec bash \"$1/scripts/settings.sh\" open about", "_", serpDir]);
        }
    }

    function _saveNotifiedKey(key) {
        root._lastNotifiedKey = key;
        if (root.remoteVersion) root.lastNotifiedVersion = root.remoteVersion;
        if (notifiedFileView.path) {
            Quickshell.execDetached(["bash", "-c", "mkdir -p \"$(dirname \"$1\")\" && printf '%s\\n' \"$2\" > \"$1\"", "_", notifiedFileView.path, key]);
        }
    }

    function _maybeNotify() {
        let st = root.state;
        if (st === "idle" || st === "checking" || st === "downloading" || st === "dev") return;
        if (st === "external" && !root.updateAvailable) return;

        let ver = st === "rolled_back" ? root.rolledBackFrom : root.remoteVersion;
        if (st === "rolled_back" && (!root.rolledBackFrom || !root.rolledBackTo)) return;
        let errTag = st === "error" ? (":" + root.errorCode) : "";
        let key = st + ":" + ver + errTag;
        if (!key || key === root._lastNotifiedKey) return;
        root._saveNotifiedKey(key);

        let appName = I18n.t("updater.notification.app_name") || "Update";

        if (st === "available") {
            SysNotif.send({
                app: appName,
                title: I18n.t("updater.notification.update_available_title") || "Update available",
                body: I18n.t("updater.notification.available_body", { version: ver }) || ("Serpantinum " + ver + " is available. Run serpantinum update to install it."),
                icon: "software-update-available",
                onAction: function() {
                    root._openAboutTab();
                }
            });
        } else if (st === "ready") {
            SysNotif.send({
                app: appName,
                title: I18n.t("updater.notification.update_available_title") || "Update available",
                body: I18n.t("updater.notification.ready_body", { version: ver }) || ("Serpantinum " + ver + " is ready. Restart to update."),
                icon: "software-update-available",
                action: "restart=" + (I18n.t("updater.notification.action_restart") || "Restart now"),
                onAction: function(act) {
                    if (act === "restart") root.restartToUpdate();
                    else root._openAboutTab();
                }
            });
        } else if (st === "needs_system") {
            SysNotif.send({
                app: appName,
                title: I18n.t("updater.notification.update_available_title") || "Update available",
                body: I18n.t("updater.notification.needs_system_body", { version: ver }) || ("Serpantinum " + ver + " needs your password to finish installing."),
                icon: "software-update-available",
                action: "update=" + (I18n.t("updater.notification.action_update") || "Update"),
                onAction: function(act) {
                    if (act === "update") root.openTerminalUpdate();
                    else root._openAboutTab();
                }
            });
        } else if (st === "error") {
            let reason = root.errorMessage || root.errorCode || "";
            SysNotif.send({
                app: appName,
                title: I18n.t("updater.notification.failed_title") || "Update failed",
                body: reason,
                icon: "dialog-error",
                action: "details=" + (I18n.t("updater.notification.action_details") || "Show details"),
                onAction: function() {
                    root._openAboutTab();
                }
            });
        } else if (st === "rolled_back") {
            SysNotif.send({
                app: appName,
                title: I18n.t("updater.notification.failed_title") || "Update failed",
                body: I18n.t("updater.about.rolled_back", { version: root.rolledBackFrom, old: root.rolledBackTo }) || ("Version " + root.rolledBackFrom + " didn't start, so Serpantinum went back to " + root.rolledBackTo + "."),
                icon: "dialog-warning",
                action: "details=" + (I18n.t("updater.notification.action_details") || "Show details"),
                onAction: function() {
                    root._openAboutTab();
                }
            });
        } else if (st === "external") {
            let hintKey = root.kind === "nix" ? "updater.about.external_nix" : "updater.about.external_package";
            let fallback = root.kind === "nix"
                ? ("Version " + ver + " is available. Update your flake input to install it.")
                : ("Version " + ver + " is available. Update it through your package manager.");
            SysNotif.send({
                app: appName,
                title: I18n.t("updater.notification.update_available_title") || "Update available",
                body: I18n.t(hintKey, { version: ver }) || fallback,
                icon: "software-update-available"
            });
        }
    }

    function applyStatusObject(data) {
        if (!data || typeof data !== "object") return;
        if (data.kind) root.kind = String(data.kind);
        if (data.current) root.localVersion = String(data.current);
        if (data.log_path) root.logPath = String(data.log_path);

        let target = data.target || data.available || "";
        root.remoteVersion = target ? String(target) : "";
        root.tier = data.tier ? String(data.tier) : "";
        root.reasons = Array.isArray(data.reasons) ? data.reasons : [];
        if ("error_code" in data) root.errorCode = data.error_code ? String(data.error_code) : "";
        if ("error_message" in data) root.errorMessage = data.error_message ? String(data.error_message) : "";
        if ("rolled_back_from" in data) root.rolledBackFrom = data.rolled_back_from ? String(data.rolled_back_from) : "";
        if ("rolled_back_to" in data) root.rolledBackTo = data.rolled_back_to ? String(data.rolled_back_to) : "";
        if ("rollback_reason" in data) root.rollbackReason = data.rollback_reason ? String(data.rollback_reason) : "";

        if (data.progress && typeof data.progress === "object") {
            let fd = Number(data.progress.files_done || 0);
            let ft = Number(data.progress.files_total || 0);
            let bd = Number(data.progress.bytes_done || 0);
            let bt = Number(data.progress.bytes_total || 0);
            root.filesDone = fd;
            root.filesTotal = ft;
            if (bt > 0) root.progress = Math.max(0.0, Math.min(1.0, bd / bt));
            else if (ft > 0) root.progress = Math.max(0.0, Math.min(1.0, fd / ft));
            else root.progress = 0.0;
        }

        let engState = data.state ? String(data.state) : "idle";
        let nextState = "idle";

        if (root.kind === "dev") {
            nextState = "dev";
        } else if (root.kind === "nix" || root.kind === "package") {
            nextState = "external";
        } else if (engState === "downloading") {
            nextState = "downloading";
        } else if (engState === "ready") {
            nextState = root.tier === "system" ? "needs_system" : "ready";
            root.progress = 1.0;
        } else if (engState === "available") {
            nextState = "available";
        } else if (engState === "error") {
            nextState = "error";
        } else if (engState === "needs_installer") {
            nextState = "error";
            let reasonList = Array.isArray(data.reasons) ? data.reasons : [];
            if (reasonList.indexOf("broken_links") >= 0 || (data.links_ok === false && root.kind === "script")) {
                root.errorCode = "broken_links";
                root.errorMessage = I18n.t("updater.about.broken_links") || "Some Serpantinum commands still point to an old version. Click Repair to fix them.";
            } else {
                if (!root.errorCode) root.errorCode = "needs_installer";
                if (!root.errorMessage) root.errorMessage = I18n.t("updater.about.needs_installer") || "Re-run the installer once to enable self-updates.";
            }
        } else if (engState === "rolled_back") {
            nextState = root.rollbackDismissed ? "idle" : "rolled_back";
        } else {
            nextState = "idle";
        }

        root.state = nextState;
        root.updateAvailable = (
            nextState === "available"
            || nextState === "downloading"
            || nextState === "ready"
            || nextState === "needs_system"
            || nextState === "error"
            || (nextState === "external" && root.remoteVersion !== "" && root.remoteVersion !== root.localVersion)
        );
        root._maybeNotify();
    }

    function checkUpdate() {
        if (!root.engineScript) return;
        if (checkProc.running || stageProc.running) return;
        root.isChecking = true;
        if (root.state === "idle") root.state = "checking";
        checkProc.running = true;
    }

    function download() {
        if (!root.engineScript) return;
        if (stageProc.running) return;
        root.progress = 0.0;
        root.state = "downloading";
        stageProc.running = true;
    }

    function restartToUpdate() {
        if (!root.engineScript) return;
        Quickshell.execDetached(["python3", "-I", root.engineScript, "apply"]);
    }

    function launcherTerminalCommand() {
        let launcher = (typeof Config !== "undefined" && Config.rawSettings) ? Config.rawSettings.launcher : null;
        if (launcher && launcher.terminalCommand !== undefined && launcher.terminalCommand !== null) {
            return String(launcher.terminalCommand);
        }
        return "kitty -e";
    }

    function openTerminalUpdate() {
        if (!root.terminalScript || terminalProc.running) return;
        root.terminalMissing = false;
        terminalProc.environment = AppMatcher.launchEnvironment;
        terminalProc.command = [
            "bash",
            root.terminalScript,
            root.launcherTerminalCommand(),
            I18n.t("updater.terminal.close_prompt") || "Press Enter to close this window.",
            root.cliPath,
            "update"
        ];
        terminalProc.running = true;
    }

    function retry() {
        root.download();
    }

    function openLog() {
        if (root.logPath) {
            AppMatcher.execDetached(["xdg-open", root.logPath]);
        }
    }

    function dismissRollback() {
        root.rollbackDismissed = true;
        if (root.state === "rolled_back") {
            root.state = "idle";
            root.updateAvailable = false;
        }
    }

    function _scheduleDelayFromTimestamp(rawText) {
        let txt = rawText ? String(rawText).trim() : "";
        let lastTs = txt !== "" ? parseFloat(txt) : NaN;
        if (isNaN(lastTs) || lastTs <= 0) {
            initialDelayTimer.interval = 1500;
        } else {
            let remaining = Math.max(0, root.checkIntervalMs - (Date.now() - lastTs * 1000));
            initialDelayTimer.interval = Math.max(1500, Math.round(remaining));
        }
        initialDelayTimer.running = true;
    }

    function scheduleInitialCheck() {
        if (!root.engineScript) return;
        if (!root.updateStateDir) {
            initialDelayTimer.interval = 1500;
            initialDelayTimer.running = true;
            return;
        }
        lastCheckFileView.reload();
        lastCheckFileView.text();
    }

    Component.onCompleted: root.start()

    FileView {
        id: pkgVersionFileView
        path: (typeof Caching !== "undefined" && Caching.serpantinumDir ? Caching.serpantinumDir : "") + "/version.txt"
        onFileChanged: pkgVersionFileView.reload()
        onLoaded: {
            let content = this.text();
            if (!content) return;
            let v = content.trim();
            if (v) {
                root.packageVersion = v;
                root.syncLocalVersion();
            }
        }
    }

    FileView {
        id: versionFileView
        path: (typeof Caching !== "undefined" ? Caching.stateDir : "") + "/version"
        onFileChanged: versionFileView.reload()
        onLoaded: {
            let content = this.text();
            if (!content) return;
            let lines = content.split("\n");
            for (let i = 0; i < lines.length; i++) {
                let line = lines[i].trim();
                if (line.indexOf("SERPANTINUM_VERSION=") === 0) {
                    let v = line.substring("SERPANTINUM_VERSION=".length).replace(/["']/g, "").trim();
                    if (v) {
                        root.stateVersion = v;
                        root.syncLocalVersion();
                    }
                    break;
                }
            }
        }
    }

    FileView {
        id: statusFileView
        path: root.updateStateDir ? (root.updateStateDir + "/status.json") : ""
        printErrors: false
        watchChanges: true
        onFileChanged: statusFileView.reload()
        onLoaded: {
            let raw = this.text();
            if (!raw) return;
            try {
                let parsed = JSON.parse(raw);
                root.applyStatusObject(parsed);
            } catch (e) {}
        }
    }

    FileView {
        id: notifiedFileView
        path: root.updateStateDir ? (root.updateStateDir + "/last_notified") : ""
        printErrors: false
        onLoaded: {
            let raw = this.text();
            if (raw) root._lastNotifiedKey = raw.trim();
        }
    }

    FileView {
        id: activationFileView
        path: root.updateStateDir ? (root.updateStateDir + "/activation.json") : ""
        preload: false
        printErrors: false
        onLoaded: {
            if (root.engineScript) {
                confirmProc.running = true;
            }
        }
    }

    FileView {
        id: lastCheckFileView
        path: root.updateStateDir ? (root.updateStateDir + "/last_check") : ""
        preload: false
        printErrors: false
        onLoaded: root._scheduleDelayFromTimestamp(this.text())
        onLoadFailed: root._scheduleDelayFromTimestamp("")
    }

    Timer {
        id: confirmTimer
        interval: 20000
        repeat: false
        running: false
        onTriggered: {
            if (root.engineScript && root.updateStateDir) {
                activationFileView.reload();
                activationFileView.text();
            }
        }
    }

    Timer {
        id: startupTimer
        interval: 500
        repeat: false
        running: false
        onTriggered: root.scheduleInitialCheck()
    }

    Timer {
        id: initialDelayTimer
        interval: 1500
        repeat: false
        running: false
        onTriggered: {
            root.checkUpdate();
            periodicTimer.interval = root.checkIntervalMs;
            periodicTimer.restart();
        }
    }

    Timer {
        id: periodicTimer
        interval: root.checkIntervalMs
        repeat: true
        running: false
        onTriggered: root.checkUpdate()
    }

    Process {
        id: confirmProc
        running: false
        command: ["python3", "-I", root.engineScript, "confirm"]
        onExited: function(code, status) {
            if (code !== 0) confirmTimer.restart();
            statusFileView.reload();
        }
    }

    Process {
        id: statusProc
        running: false
        command: ["python3", "-I", root.engineScript, "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let out = this.text ? this.text.trim() : "";
                if (!out) return;
                try {
                    root.applyStatusObject(JSON.parse(out));
                } catch (e) {}
            }
        }
    }

    Process {
        id: checkProc
        running: false
        command: ["python3", "-I", root.engineScript, "check", "--json", "--stage-if-auto"]
        stdout: StdioCollector {
            onStreamFinished: {
                let out = this.text ? this.text.trim() : "";
                if (!out) return;
                try {
                    root.applyStatusObject(JSON.parse(out));
                } catch (e) {}
            }
        }
        onExited: function(code, status) {
            root.isChecking = false;
            statusFileView.reload();
        }
    }

    Process {
        id: terminalProc
        running: false
        onExited: function(code, status) {
            if (code === 0) return;
            root.terminalMissing = true;
            SysNotif.send({
                app: I18n.t("updater.notification.app_name") || "Update",
                title: I18n.t("updater.notification.failed_title") || "Update failed",
                body: I18n.t("updater.terminal.not_found") || "No terminal app was found. Open a terminal and run serpantinum update.",
                icon: "dialog-error"
            });
        }
    }

    Process {
        id: stageProc
        running: false
        command: ["python3", "-I", root.engineScript, "stage", "--origin", "self"]
        onExited: function(code, status) {
            statusFileView.reload();
        }
    }

    IpcHandler {
        target: "updater"

        function check(): bool {
            root.checkUpdate();
            return true;
        }

        function download(): bool {
            root.download();
            return true;
        }

        function apply(): bool {
            root.restartToUpdate();
            return true;
        }

        function status(): string {
            return JSON.stringify({
                state: root.state,
                kind: root.kind,
                localVersion: root.localVersion,
                remoteVersion: root.remoteVersion,
                tier: root.tier,
                reasons: root.reasons,
                progress: root.progress,
                errorCode: root.errorCode,
                errorMessage: root.errorMessage,
                rolledBackFrom: root.rolledBackFrom,
                rolledBackTo: root.rolledBackTo
            });
        }
    }
}
