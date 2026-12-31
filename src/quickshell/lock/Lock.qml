import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import "../"
import "LockIntro.js" as LockIntro

Scope {
    id: root

    property string freezeTimestamp: ""
    property bool capturing: false
    property string relockMode: ""
    readonly property bool unlockStarted: root.isUnlocking || fingerprintUnlockTimer.running
    property bool staticLock: false
    property bool recovered: false
    property string introAnimation: "wave"
    property bool isUnlocking: false
    property int resumeRevision: 0
    property int shownSurfaces: 0
    property int finishedIntros: 0

    property int connectedScreenCount: 1
    property bool fingerprintAvailable: false
    property bool fpUnsupported: false
    property bool fpHolding: false
    property bool fpGotInfo: false
    property bool fpAborting: false
    property bool pwAborting: false
    property string pendingPassword: ""
    property bool fpBlocked: false
    property int fpResumeRetries: 0
    property bool noFpPamReady: false
    property string defaultPamDir: ""
    property string defaultPamConfig: ""
    readonly property string noFpPamDir: Caching.getRunDir("lock") + "/pam"
    readonly property int passwordLockoutMs: 30000
    readonly property var lockscreenSettings: Config.peekSetting("lockscreen", { "fingerprintEnabled": true, "attemptLimitEnabled": false, "passwordMaxAttempts": 5, "fingerprintMaxAttempts": 5 })
    readonly property bool fingerprintEnabled: lockscreenSettings.fingerprintEnabled !== false
    readonly property bool attemptLimitEnabled: lockscreenSettings.attemptLimitEnabled === true
    readonly property int passwordMaxAttempts: Math.max(1, Math.round(Number(lockscreenSettings.passwordMaxAttempts) || 5))
    readonly property int fingerprintMaxAttempts: Math.max(1, Math.round(Number(lockscreenSettings.fingerprintMaxAttempts) || 5))

    readonly property bool isDesktop: SysData.isDesktop
    readonly property int batCap: SysData.batteryCapacity
    readonly property string batPercent: batCap + "%"
    readonly property string batStatus: SysData.batteryStatus === "Fully Charged" ? "Full" : SysData.batteryStatus
    readonly property bool isCharging: SysData.isCharging
    readonly property string batIcon: SysData.batteryIcon

    readonly property color batDynamicColor: {
        if (batCap <= 15 && !isCharging) return ThemeBackend.red;
        if (batCap <= 25 && !isCharging) return ThemeBackend.peach;
        if (isCharging) return ThemeBackend.green;
        return ThemeBackend.text;
    }

    onUnlockStartedChanged: {
        if (unlockStarted) Quickshell.execDetached(["rm", "-f", Caching.getRunDir("lock") + "/locked"]);
    }

    function updateScreenCount() {
        root.connectedScreenCount = Quickshell.screens ? Quickshell.screens.length : 1;
    }

    Component.onCompleted: {
        SystemInfo.fetch();
        root.updateScreenCount();
        root.removeFreezeFiles("*");
        root.defaultPamDir = pam.configDirectory;
        root.defaultPamConfig = pam.config;
        noFpPamBuilder.running = true;
        pamServiceProbe.running = true;
    }

    Component.onDestruction: {
        Quickshell.execDetached(["rm", "-f", Caching.getRunDir("lock") + "/locked"]);
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            root.updateScreenCount();
        }
    }

    Process {
        running: true
        command: ["bash", "-c", "s=\"$WAYLAND_DISPLAY\"; [ \"${s#/}\" != \"$s\" ] || s=\"$XDG_RUNTIME_DIR/$s\"; [ \"$1\" -nt \"$s\" ]; r=$?; rm -f \"$1\"; exit $r", "_", Caching.getRunDir("lock") + "/locked"]
        onExited: (exitCode) => {
            if (exitCode !== 0 || rootLock.locked) return;
            root.recovered = true;
            root.lockStatic();
        }
    }

    Process {
        id: grimLockSnapProcess
        property string timeStamp: ""
        property var screenNames: []

        command: {
            let script = "dir=\"$1\"; ts=\"$2\"; shift 2; mkdir -p \"$dir\"; " +
                "if [ $# -gt 0 ]; then " +
                "first=\"$1\"; " +
                "for m in \"$@\"; do timeout 3 grim -o \"$m\" -l 0 \"$dir/lock_freeze_${m}_$ts.png\" & done; " +
                "wait; " +
                "ln -sf \"$dir/lock_freeze_${first}_$ts.png\" \"$dir/lock_freeze_default_$ts.png\" 2>/dev/null || cp -f \"$dir/lock_freeze_${first}_$ts.png\" \"$dir/lock_freeze_default_$ts.png\" 2>/dev/null || true; " +
                "else timeout 3 grim -l 0 \"$dir/lock_freeze_default_$ts.png\" || exit 1; fi";
            let mons = screenNames ? Array.from(screenNames) : [];
            return ["bash", "-c", script, "_", Caching.getRunDir("screenshot"), timeStamp].concat(mons);
        }

        onExited: (exitCode) => {
            if (!root.capturing) {
                root.removeFreezeFiles(timeStamp);
                return;
            }
            if (exitCode === 0) {
                root.freezeTimestamp = timeStamp;
            } else {
                root.freezeTimestamp = "";
                root.removeFreezeFiles(timeStamp);
            }
            root.doLock();
        }
    }

    Timer {
        id: grimTimeoutTimer
        interval: 500
        repeat: false
        onTriggered: root.doLock()
    }

    Process {
        id: pamServiceProbe
        command: [
            "bash",
            "-c",
            "test -e \"${1:-/etc/pam.d}/serpantinum\"",
            "pam-probe",
            pam.configDirectory
        ]
        onExited: (exitCode) => {
            if (exitCode !== 0) return;
            pam.config = "serpantinum";
            fpPam.config = "serpantinum";
            root.defaultPamConfig = "serpantinum";
        }
    }

    Process {
        id: noFpPamBuilder
        command: ["bash", Caching.serpantinumDir + "/scripts/system/pam_without_fingerprint.sh", root.defaultPamDir, root.noFpPamDir, "serpantinum"]
        onExited: (exitCode) => root.noFpPamReady = exitCode === 0
    }

    Timer {
        id: fingerprintRestartTimer
        interval: 1000
        repeat: false
        onTriggered: root.startFingerprint()
    }

    Timer {
        id: fingerprintSettleTimer
        interval: 1700
        repeat: false
        onTriggered: {
            if (lockUI.fpState === "failed") lockUI.fpState = "ready";
        }
    }

    Timer {
        id: fingerprintUnlockTimer
        interval: 500
        repeat: false
        onTriggered: root.finishUnlock()
    }

    Timer {
        id: passwordStartTimer
        interval: 3000
        repeat: false
        onTriggered: root.startPassword(true)
    }

    Timer {
        id: passwordLockoutTimer
        interval: root.passwordLockoutMs
        repeat: false
        onTriggered: {
            lockUI.lockedOut = false;
            lockUI.pwFailures = 0;
            lockUI.failed = false;
            lockUI.statusText = I18n.t("lock.status.locked");
            root.startPassword(false);
        }
    }

    Timer {
        id: passwordRetryTimer
        interval: 350
        repeat: false
        onTriggered: root.startPassword(false)
    }

    function markFingerprintUnsupported() {
        if (root.fpResumeRetries > 0 && !root.fpGotInfo && root.fingerprintEnabled && !root.fpBlocked && rootLock.locked && !root.isUnlocking) {
            root.fpResumeRetries--;
            root.fpHolding = false;
            root.fpUnsupported = false;
            fingerprintRestartTimer.restart();
            return;
        }
        root.fpUnsupported = true;
        root.fpHolding = false;
        root.fingerprintAvailable = false;
        fingerprintRestartTimer.stop();
        root.startPassword(true);
    }

    function startFingerprint() {
        if (!root.fingerprintEnabled) {
            root.fpUnsupported = true;
            root.startPassword(true);
            return;
        }
        if (root.fpUnsupported || root.fpBlocked || !rootLock.locked || root.isUnlocking || fpPam.active) return;
        if (lockUI.fpState === "success") return;
        root.fpGotInfo = false;
        root.fpAborting = false;
        fpPam.start();
    }

    function usesNoFpPassword() {
        return (!root.fingerprintEnabled || root.fpBlocked || root.fpResumeRetries > 0) && root.noFpPamReady;
    }

    function applyPasswordConfig() {
        if (root.usesNoFpPassword()) {
            pam.configDirectory = root.noFpPamDir;
            pam.config = "serpantinum-nofp";
        } else {
            pam.configDirectory = root.defaultPamDir;
            pam.config = root.defaultPamConfig;
        }
    }

    function startPassword(force) {
        if (!rootLock.locked || root.isUnlocking || pam.active || lockUI.lockedOut) return;
        if (!force && !root.fpUnsupported && !root.fpHolding) {
            passwordRetryTimer.restart();
            return;
        }
        root.pwAborting = false;
        root.applyPasswordConfig();
        pam.start();
    }

    function beginAuth() {
        if (!rootLock.locked || root.isUnlocking) return;
        root.startFingerprint();
        if (root.usesNoFpPassword()) root.startPassword(true);
        else passwordStartTimer.restart();
    }

    function submitPassword(text) {
        if (text.length === 0 || lockUI.authenticating || lockUI.lockedOut || root.isUnlocking) return;
        lockUI.authenticating = true;
        lockUI.statusText = I18n.t("lock.status.authenticating");
        lockUI.failed = false;
        if (pam.responseRequired) pam.respond(text);
        else root.pendingPassword = text;
    }

    function clearPendingPassword() {
        if (root.pendingPassword === "") return;
        root.pendingPassword = "";
        lockUI.authenticating = false;
        lockUI.statusText = I18n.t("lock.status.locked");
    }

    function stopAuth() {
        fingerprintRestartTimer.stop();
        fingerprintSettleTimer.stop();
        passwordStartTimer.stop();
        passwordRetryTimer.stop();
        pamActionTimer.stop();
        root.clearPendingPassword();
        root.fpAborting = true;
        root.fpHolding = false;
        if (fpPam.active) fpPam.abort();
        if (pam.active) {
            root.pwAborting = true;
            pam.abort();
        }
    }

    function restartAuth() {
        root.stopAuth();
        root.fpUnsupported = root.fpBlocked;
        root.fpResumeRetries = 5;
        root.fingerprintAvailable = root.fpBlocked;
        if (lockUI.fpState !== "success" && !root.fpBlocked) lockUI.fpState = "ready";
        pamActionTimer.schedule(350, false);
    }

    function blockFingerprint() {
        root.fpBlocked = true;
        root.fpUnsupported = true;
        root.fpHolding = false;
        root.fpAborting = true;
        fingerprintRestartTimer.stop();
        fingerprintSettleTimer.stop();
        if (fpPam.active) fpPam.abort();
        lockUI.fpState = "blocked";
        if (pam.active) {
            root.pwAborting = true;
            pam.abort();
            passwordRetryTimer.restart();
        } else {
            root.startPassword(true);
        }
    }

    function startPasswordLockout() {
        root.clearPendingPassword();
        lockUI.lockedOut = true;
        lockUI.statusText = I18n.t("lock.status.too_many_attempts", "Too many attempts");
        passwordLockoutTimer.restart();
    }

    function handleFingerprintMessage() {
        if (!rootLock.locked || root.isUnlocking || root.fpBlocked || lockUI.fpState === "success") return;
        if (fpPam.responseRequired) {
            root.fpHolding = false;
            root.fpAborting = true;
            fpPam.abort();
            if (root.fpGotInfo) fingerprintRestartTimer.restart();
            else root.markFingerprintUnsupported();
            return;
        }
        if (fpPam.messageIsError) {
            lockUI.fpFailures = Math.min(lockUI.fpFailures + 1, root.fingerprintMaxAttempts);
            if (root.attemptLimitEnabled && lockUI.fpFailures >= root.fingerprintMaxAttempts) {
                root.blockFingerprint();
                return;
            }
            lockUI.fpState = "failed";
            fingerprintSettleTimer.restart();
            return;
        }
        root.fpGotInfo = true;
        root.fpResumeRetries = 0;
        root.fpHolding = true;
        root.fingerprintAvailable = true;
        root.startPassword(false);
    }

    function handleFingerprintCompleted(result) {
        root.fpHolding = false;
        if (root.fpAborting || !rootLock.locked || root.isUnlocking) return;
        if (result === PamResult.Success) {
            fingerprintSettleTimer.stop();
            lockUI.fpState = "success";
            fingerprintUnlockTimer.restart();
        } else if (root.fpGotInfo) {
            fingerprintRestartTimer.restart();
        } else {
            root.markFingerprintUnsupported();
        }
    }

    function removeFreezeFiles(timeStamp) {
        Quickshell.execDetached(["bash", "-c", "rm -f \"$1\"/lock_freeze_*_$2.png", "rm-freeze", Caching.getRunDir("screenshot"), timeStamp]);
    }

    function lockStatic() {
        if (root.unlockStarted) root.relockMode = "static";
        if (rootLock.locked) return;
        root.staticLock = true;
        root.freezeTimestamp = "";
        root.doLock();
    }

    function lock() {
        if (root.unlockStarted && root.relockMode === "") root.relockMode = "normal";
        if (rootLock.locked || root.capturing) return;
        root.staticLock = false;
        root.introAnimation = LockIntro.pick(Config.peekSetting("lockscreen", {}));
        if (grimLockSnapProcess.running) {
            root.doLock();
            return;
        }
        let ts = Date.now().toString();
        let mons = [];
        if (Quickshell.screens) {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i] && Quickshell.screens[i].name) {
                    mons.push(Quickshell.screens[i].name);
                }
            }
        }
        grimLockSnapProcess.screenNames = mons;
        grimLockSnapProcess.timeStamp = ts;
        root.capturing = true;
        grimLockSnapProcess.running = true;
        grimTimeoutTimer.restart();
    }

    function doLock() {
        root.capturing = false;
        root.relockMode = "";
        grimTimeoutTimer.stop();
        SystemInfo.fetch();
        root.updateScreenCount();
        root.isUnlocking = false;
        lockUI.failed = false;
        lockUI.authenticating = false;
        lockUI.statusText = I18n.t("lock.status.locked");
        lockUI.fpState = "ready";
        lockUI.fpFailures = 0;
        lockUI.pwFailures = 0;
        lockUI.lockedOut = false;
        lockUI.inputActive = false;
        lockUI.passwordText = "";
        passwordLockoutTimer.stop();
        root.fpBlocked = false;
        root.fpResumeRetries = 0;
        root.stopAuth();
        root.fpUnsupported = false;
        root.fingerprintAvailable = false;
        fingerprintUnlockTimer.stop();
        root.shownSurfaces = 0;
        root.finishedIntros = 0;
        rootLock.locked = true;
        if (root.staticLock) pamActionTimer.schedule(350, false);
        else pamActionTimer.schedule(LockIntro.duration(root.introAnimation) + 500, true);
    }

    onCapturingChanged: syncSessionLocked()
    onRelockModeChanged: syncSessionLocked()

    function syncSessionLocked() {
        ShellRouter.sessionLocked = rootLock.locked || root.capturing || root.relockMode !== "";
    }

    function introFinished() {
        root.finishedIntros++;
        if (root.finishedIntros >= root.connectedScreenCount && pamActionTimer.running && pamActionTimer.waitingForIntro)
            pamActionTimer.schedule(32, false);
    }

    function surfaceShown() {
        root.shownSurfaces++;
        root.markLockedWhenShown();
    }

    function markLockedWhenShown() {
        if (rootLock.secure && root.shownSurfaces >= root.connectedScreenCount) {
            Quickshell.execDetached(["touch", Caching.getRunDir("lock") + "/locked"]);
        }
    }

    function finishUnlock() {
        if (root.isUnlocking) return;
        root.isUnlocking = true;
        fingerprintUnlockTimer.stop();
        root.stopAuth();
    }

    function relock() {
        let mode = root.relockMode;
        root.relockMode = "";
        if (mode === "static") root.lockStatic();
        else if (mode === "normal") root.lock();
    }

    function completeUnlock() {
        if (!rootLock.locked || !root.isUnlocking) return;
        rootLock.locked = false;
        root.recovered = false;
        root.isUnlocking = false;
        passwordLockoutTimer.stop();
        root.stopAuth();
        Quickshell.execDetached(["rm", "-f", Caching.getRunDir("lock") + "/locked"]);
        if (root.freezeTimestamp !== "") {
            root.removeFreezeFiles(root.freezeTimestamp);
            root.freezeTimestamp = "";
        }
        root.syncSessionLocked();
        if (root.relockMode !== "") Qt.callLater(root.relock);
    }

    IpcHandler {
        target: "lock"
        function activate(): void {
            root.lock();
        }
        function activateStatic(): void {
            root.lockStatic();
        }
        function restartAuth(): void {
            if (rootLock.locked) root.restartAuth();
        }
    }


    QtObject {
        id: lockUI
        property bool failed: false
        property bool authenticating: false
        property string statusText: I18n.t("lock.status.locked")
        property string fpState: "ready"
        property int fpFailures: 0
        property int pwFailures: 0
        property bool lockedOut: false
        property bool inputActive: false
        property string passwordText: ""
        function submitPassword(text) {
            root.submitPassword(text);
        }
        readonly property string fpLabel: {
            switch (fpState) {
            case "failed": return I18n.t("lock.fingerprint.not_recognized");
            case "success": return I18n.t("lock.fingerprint.recognized");
            case "blocked": return I18n.t("lock.fingerprint.blocked", "Fingerprint disabled");
            default: return I18n.t("lock.fingerprint.ready");
            }
        }
    }

    Timer {
        id: pamActionTimer
        interval: 350
        property bool waitingForIntro: false
        function schedule(delay, waitForIntro) {
            waitingForIntro = waitForIntro;
            interval = delay;
            restart();
        }
        onTriggered: {
            root.beginAuth();
        }
    }

    PamContext {
        id: fpPam

        onPamMessage: root.handleFingerprintMessage()
        onCompleted: (result) => root.handleFingerprintCompleted(result)
        onError: root.markFingerprintUnsupported()
    }

    PamContext {
        id: pam

        onResponseRequiredChanged: {
            if (!responseRequired || root.pendingPassword === "") return;
            let text = root.pendingPassword;
            root.pendingPassword = "";
            respond(text);
        }

        onCompleted: (result) => {
            lockUI.authenticating = false;
            if (root.pwAborting) return;
            if (result === PamResult.Success) {
                root.finishUnlock();
            } else {
                lockUI.failed = true;
                lockUI.statusText = I18n.t("lock.status.access_denied");
                lockUI.pwFailures++;
                if (root.attemptLimitEnabled && lockUI.pwFailures >= root.passwordMaxAttempts) {
                    root.startPasswordLockout();
                } else {
                    passwordRetryTimer.start();
                }
            }
        }
    }

    Process {
        id: suspendProcess
        command: ["bash", Caching.serpantinumDir + "/scripts/system/suspend.sh"]
        onExited: {
            SystemInfo.fetch();
            KeyboardLayout.refresh();
            root.resumeRevision++;
            if (rootLock.locked) root.restartAuth();
        }
    }

    Process {
        id: poweroffProcess
        command: ["bash", Caching.serpantinumDir + "/scripts/system/poweroff.sh"]
    }

    Process {
        id: reloadProcess
        command: ["bash", Caching.serpantinumDir + "/scripts/system/reboot.sh"]
    }

    WlSessionLock {
        id: rootLock
        locked: false
        onSecureChanged: root.markLockedWhenShown()
        onLockedChanged: {
            if (!locked) Quickshell.execDetached(["rm", "-f", Caching.getRunDir("lock") + "/locked"]);
            root.syncSessionLocked();
        }

        surface: Component {
            LockSurface {
                sRoot: root
                sRootLock: rootLock
                sPam: pam
                sLockUI: lockUI
                sSuspendProcess: suspendProcess
                sReloadProcess: reloadProcess
                sPoweroffProcess: poweroffProcess
            }
        }
    }
}
