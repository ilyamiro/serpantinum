import QtQuick
import Quickshell
import Quickshell.Io
import "../"
import "../../"
import "../../reusables"
import "../../lock/redactor"
import "../../lock/LockIntro.js" as LockIntro

GuideTab {
    id: displayLockscreenRoot

    ConfigSection {
        id: lockCfg
        section: "lockscreen"
        defaults: ({
            "fingerprintEnabled": true,
            "attemptLimitEnabled": false,
            "passwordMaxAttempts": 5,
            "fingerprintMaxAttempts": 5,
            "backgroundMode": "follow",
            "customBackground": "",
            "promptBackdropMode": "desktop",
            "wallpaperBlur": 50,
            "introMode": "custom",
            "introPool": ["wave"]
        })
    }

    readonly property var lockscreenSettings: lockCfg.values
    property bool fingerprintSupported: DisplayCache.fingerprintState === 1
    readonly property string currentBackgroundMode: lockscreenSettings.backgroundMode === "custom" ? "custom" : "follow"
    readonly property string currentCustomBackground: lockscreenSettings.customBackground ? String(lockscreenSettings.customBackground) : ""
    readonly property var intro: LockIntro.settings(lockscreenSettings)
    readonly property var introIds: LockIntro.ids
    readonly property var introModes: LockIntro.modes
    readonly property string currentPromptBackdropMode: lockscreenSettings.promptBackdropMode === "wallpaper" ? "wallpaper" : "desktop"
    readonly property string currentWallpaperPath: {
        Wallpaper.screenWallpaperPaths;
        return Wallpaper.getWallpaperPath("");
    }
    readonly property bool customBackgroundActive: displayLockscreenRoot.currentBackgroundMode === "custom" && displayLockscreenRoot.currentCustomBackground !== ""
    readonly property string effectiveBackgroundPath: displayLockscreenRoot.customBackgroundActive ? displayLockscreenRoot.currentCustomBackground : displayLockscreenRoot.currentWallpaperPath
    readonly property bool effectiveBackgroundIsVideo: displayLockscreenRoot.isVideoPath(displayLockscreenRoot.effectiveBackgroundPath)
    readonly property string previewBackgroundSource: {
        if (effectiveBackgroundPath === "") return "";
        if (effectiveBackgroundIsVideo) return customBackgroundActive ? "" : "file://" + Caching.getCacheDir("wallpaper") + "/current_wallpaper.png";
        return Caching.fileUrl(effectiveBackgroundPath);
    }
    readonly property int currentWallpaperBlur: {
        let v = Number(lockscreenSettings.wallpaperBlur);
        return isNaN(v) ? 50 : Math.max(0, Math.min(100, Math.round(v)));
    }
    readonly property bool currentFingerprintEnabled: lockscreenSettings.fingerprintEnabled !== false
    readonly property bool currentAttemptLimitEnabled: lockscreenSettings.attemptLimitEnabled === true
    readonly property int currentPasswordMaxAttempts: lockscreenSettings.passwordMaxAttempts !== undefined ? Number(lockscreenSettings.passwordMaxAttempts) : 5
    readonly property int currentFingerprintMaxAttempts: lockscreenSettings.fingerprintMaxAttempts !== undefined ? Number(lockscreenSettings.fingerprintMaxAttempts) : 5

    Process {
        id: fingerprintProbe
        command: ["serpantinum-core", "system", "fingerprint"]
        onExited: (exitCode) => {
            DisplayCache.fingerprintState = exitCode === 0 ? 1 : 0;
            displayLockscreenRoot.fingerprintSupported = exitCode === 0;
        }
    }

    Component.onCompleted: {
        if (DisplayCache.fingerprintState === -1) {
            fingerprintProbe.running = true;
        }
    }

    function isVideoPath(path) {
        let lp = String(path || "").toLowerCase();
        return lp.endsWith(".mp4") || lp.endsWith(".mkv") || lp.endsWith(".mov") || lp.endsWith(".webm");
    }

    function setBackgroundMode(mode) {
        lockCfg.set("backgroundMode", mode);
    }

    function setPromptBackdropMode(mode) {
        lockCfg.set("promptBackdropMode", mode);
    }

    function introName(id) {
        return I18n.t("guide.display.lockscreen.intro." + id + ".name");
    }

    function introDuration(id) {
        return LockIntro.duration(id);
    }

    function isIntroInRotation(id) {
        return intro.mode !== "custom" || intro.pool.indexOf(id) !== -1;
    }

    function setIntroMode(mode) {
        if (intro.mode !== mode) lockCfg.set("introMode", mode);
    }

    function pickIntro(id) {
        if (intro.mode !== "custom") return;
        let pool = intro.pool.slice();
        let idx = pool.indexOf(id);
        if (idx === -1) {
            pool.push(id);
        } else if (pool.length > 1) {
            pool.splice(idx, 1);
        } else {
            return;
        }
        lockCfg.set("introPool", LockIntro.ids.filter(x => pool.indexOf(x) !== -1));
    }

    function setCustomBackground(path) {
        lockCfg.set("customBackground", path);
    }

    function openRedactor() {
        LockLayoutStore.openRedactor("");
        if (rootObj && typeof rootObj.closePopup === "function") {
            rootObj.closePopup();
        } else {
            ShellRouter.close();
        }
    }

    function updateLockscreenSetting(key, value) {
        lockCfg.set(key, value);
    }

    function updateLockscreenSettingDebounced(key, value) {
        lockCfg.setDebounced(key, value);
    }

    function flushLockscreenSettings() {
        lockCfg.flush();
    }
}
