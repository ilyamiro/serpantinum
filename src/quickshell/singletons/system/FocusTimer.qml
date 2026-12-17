pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Item {
    id: root

    property bool stateLoaded: false
    property var entries: []
    readonly property bool isActive: entries.length > 0

    property int activeMode: 0

    property real timerTargetEpoch: 0
    property int timerRemainingMs: 5 * 60 * 1000
    property int timerPresetMs: 5 * 60 * 1000

    property real swStartEpoch: 0
    property int swAccumulatedMs: 0
    property real swDisplayMs: 0
    property var swLapData: []

    property int pomoState: 0
    property real pomoTargetEpoch: 0
    property int pomoRemainingMs: 25 * 60 * 1000
    property int pomoWorkLimit: 25
    property int pomoShortBreakLimit: 5
    property int pomoLongBreakLimit: 15
    property int pomoTargetSessions: 4
    property int pomoSessionsCount: 0

    readonly property bool isTimerRunning: timerTargetEpoch > 0
    readonly property bool isTimerIdle: !isTimerRunning && timerRemainingMs === timerPresetMs
    readonly property bool isStopwatchRunning: swStartEpoch > 0
    readonly property bool isPomoRunning: pomoTargetEpoch > 0
    readonly property bool anyActive: isTimerRunning || isStopwatchRunning || isPomoRunning

    onAnyActiveChanged: updateExportedState()

    onPomoWorkLimitChanged: {
        if (stateLoaded && pomoTargetEpoch === 0 && pomoState === 0) {
            pomoRemainingMs = pomoWorkLimit * 60 * 1000;
            saveState();
        }
    }

    onPomoShortBreakLimitChanged: {
        if (stateLoaded && pomoTargetEpoch === 0 && pomoState === 1) {
            pomoRemainingMs = pomoShortBreakLimit * 60 * 1000;
            saveState();
        }
    }

    onPomoLongBreakLimitChanged: {
        if (stateLoaded && pomoTargetEpoch === 0 && pomoState === 2) {
            pomoRemainingMs = pomoLongBreakLimit * 60 * 1000;
            saveState();
        }
    }

    function getStorageDir() {
        return Caching.getRunDir("focustime");
    }

    function formatTime(ms, includeMs) {
        if (ms < 0) ms = 0;
        let totalSeconds = Math.floor(ms / 1000);
        let hours = Math.floor(totalSeconds / 3600);
        let minutes = Math.floor((totalSeconds % 3600) / 60);
        let seconds = totalSeconds % 60;

        let out = "";
        if (hours > 0) out += hours.toString().padStart(2, '0') + ":";
        out += minutes.toString().padStart(2, '0') + ":" + seconds.toString().padStart(2, '0');

        if (includeMs) {
            let millis = Math.floor((ms % 1000) / 10);
            out += "." + millis.toString().padStart(2, '0');
        }
        return out;
    }

    function notify(title, message, icon) {
        SysNotif.send({
            app: I18n.t("quickactions.timer.notification.app_name"),
            title: title,
            body: message,
            icon: icon
        });
    }

    function notifyTimerFinished() {
        notify(
            I18n.t("quickactions.timer.notification.timer_finished_title"),
            I18n.t("quickactions.timer.notification.timer_finished_body", { time: formatTime(timerPresetMs, false) }),
            "preferences-system-time"
        );
    }

    function notifyPomoPhaseEnded() {
        if (pomoState === 0) {
            notify(
                I18n.t("quickactions.timer.notification.focus_complete_title"),
                I18n.t("quickactions.timer.notification.focus_complete_body"),
                "preferences-system-time"
            );
        } else {
            notify(
                I18n.t("quickactions.timer.notification.break_over_title"),
                I18n.t("quickactions.timer.notification.break_over_body"),
                "preferences-system-time"
            );
        }
    }

    function saveState() {
        if (!stateLoaded) return;
        stateFile.save({
            activeMode: activeMode,
            timerTargetEpoch: timerTargetEpoch,
            timerRemainingMs: timerRemainingMs,
            timerPresetMs: timerPresetMs,
            swStartEpoch: swStartEpoch,
            swAccumulatedMs: swAccumulatedMs,
            swLapData: swLapData,
            pomoState: pomoState,
            pomoTargetEpoch: pomoTargetEpoch,
            pomoRemainingMs: pomoRemainingMs,
            pomoWorkLimit: pomoWorkLimit,
            pomoShortBreakLimit: pomoShortBreakLimit,
            pomoLongBreakLimit: pomoLongBreakLimit,
            pomoTargetSessions: pomoTargetSessions,
            pomoSessionsCount: pomoSessionsCount
        });
    }

    function restoreState(rawData) {
        let data = null;
        if (typeof rawData === "string") {
            let txt = rawData.trim();
            if (txt !== "") {
                try { data = JSON.parse(txt); } catch (e) { console.warn("FocusTimer: parsing saved state failed", e); }
            }
        } else if (rawData && typeof rawData === "object") {
            data = rawData;
        }
        if (data) {
            if (data.activeMode !== undefined) activeMode = data.activeMode;
            if (data.timerPresetMs !== undefined) timerPresetMs = data.timerPresetMs;
            if (data.pomoWorkLimit !== undefined) pomoWorkLimit = data.pomoWorkLimit;
            if (data.pomoShortBreakLimit !== undefined) pomoShortBreakLimit = data.pomoShortBreakLimit;
            if (data.pomoLongBreakLimit !== undefined) pomoLongBreakLimit = data.pomoLongBreakLimit;
            if (data.pomoTargetSessions !== undefined) pomoTargetSessions = data.pomoTargetSessions;
            if (data.pomoSessionsCount !== undefined) pomoSessionsCount = data.pomoSessionsCount;
            if (data.pomoState !== undefined) pomoState = data.pomoState;
            if (data.swLapData !== undefined && Array.isArray(data.swLapData)) swLapData = data.swLapData;
            if (data.swAccumulatedMs !== undefined) swAccumulatedMs = data.swAccumulatedMs;

            let now = Date.now();

            if (data.timerTargetEpoch && data.timerTargetEpoch > 0) {
                if (now >= data.timerTargetEpoch) {
                    timerTargetEpoch = 0;
                    timerRemainingMs = 0;
                    notifyTimerFinished();
                } else {
                    timerTargetEpoch = data.timerTargetEpoch;
                    timerRemainingMs = Math.max(0, data.timerTargetEpoch - now);
                }
            } else if (data.timerRemainingMs !== undefined) {
                timerRemainingMs = data.timerRemainingMs;
                timerTargetEpoch = 0;
            }

            if (data.swStartEpoch && data.swStartEpoch > 0) {
                swStartEpoch = data.swStartEpoch;
                swDisplayMs = swAccumulatedMs + (now - data.swStartEpoch);
            } else {
                swStartEpoch = 0;
                swDisplayMs = swAccumulatedMs;
            }

            if (data.pomoTargetEpoch && data.pomoTargetEpoch > 0) {
                if (now >= data.pomoTargetEpoch) {
                    pomoTargetEpoch = 0;
                    pomoRemainingMs = 0;
                    notifyPomoPhaseEnded();
                    completePomoSession();
                } else {
                    pomoTargetEpoch = data.pomoTargetEpoch;
                    pomoRemainingMs = Math.max(0, data.pomoTargetEpoch - now);
                }
            } else if (data.pomoRemainingMs !== undefined) {
                pomoRemainingMs = data.pomoRemainingMs;
                pomoTargetEpoch = 0;
            }
        }
        stateLoaded = true;
        updateExportedState();
        saveState();
    }

    JsonStateFile {
        id: stateFile
        printErrors: false
        path: root.getStorageDir() + "/saved_state.json"
        onLoaded: function(json) { root.restoreState(JSON.parse(json)); }
        onLoadFailed: root.restoreState(null)
    }

    property string exportedStateKey: ""

    function updateExportedState() {
        let list = [];

        if (timerTargetEpoch > 0) {
            list.push({ icon: "", time: formatTime(timerRemainingMs, false), colorType: "mauve" });
        }
        if (swStartEpoch > 0) {
            list.push({ icon: "", time: formatTime(swDisplayMs, false), colorType: "mauve" });
        }
        if (pomoTargetEpoch > 0) {
            list.push({ icon: "", time: formatTime(pomoRemainingMs, false), colorType: pomoState !== 0 ? "green" : "mauve" });
        }

        let key = JSON.stringify(list);
        if (key === exportedStateKey) return;
        exportedStateKey = key;
        root.entries = list;
    }

    function setActiveMode(mode) {
        activeMode = mode;
        saveState();
    }

    function toggleMode(mode, presetMs) {
        let now = Date.now();

        if (mode === 0) {
            if (timerTargetEpoch === 0 && isTimerIdle && presetMs !== undefined) {
                timerPresetMs = presetMs;
                timerRemainingMs = presetMs;
            }
            if (timerTargetEpoch > 0) {
                timerTargetEpoch = 0;
            } else {
                if (timerRemainingMs <= 0) timerRemainingMs = timerPresetMs;
                timerTargetEpoch = now + timerRemainingMs;
            }
        } else if (mode === 1) {
            if (swStartEpoch > 0) {
                swAccumulatedMs += (now - swStartEpoch);
                swStartEpoch = 0;
            } else {
                swStartEpoch = now;
            }
        } else if (mode === 2) {
            if (pomoTargetEpoch > 0) {
                pomoTargetEpoch = 0;
            } else {
                pomoTargetEpoch = now + pomoRemainingMs;
            }
        }
        saveState();
        updateExportedState();
    }

    function setTimerPreset(ms) {
        timerPresetMs = ms;
        timerRemainingMs = ms;
        saveState();
    }

    function resetTimer() {
        timerTargetEpoch = 0;
        timerRemainingMs = timerPresetMs;
        saveState();
        updateExportedState();
    }

    function stopwatchLapOrReset() {
        if (isStopwatchRunning) {
            let nowMs = swAccumulatedMs + (Date.now() - swStartEpoch);
            let lastMs = swLapData.length > 0 ? swLapData[swLapData.length - 1].total : 0;
            let temp = swLapData.slice();
            temp.push({ total: nowMs, diff: nowMs - lastMs });
            swLapData = temp;
        } else {
            swStartEpoch = 0;
            swAccumulatedMs = 0;
            swLapData = [];
            swDisplayMs = 0;
        }
        saveState();
        updateExportedState();
    }

    function completePomoSession() {
        if (pomoState === 0) {
            pomoSessionsCount++;
            if (pomoSessionsCount >= pomoTargetSessions) {
                pomoState = 2;
                pomoSessionsCount = 0;
                pomoRemainingMs = pomoLongBreakLimit * 60 * 1000;
            } else {
                pomoState = 1;
                pomoRemainingMs = pomoShortBreakLimit * 60 * 1000;
            }
        } else {
            pomoState = 0;
            pomoRemainingMs = pomoWorkLimit * 60 * 1000;
        }
        saveState();
        updateExportedState();
    }

    function skipPomoPhase() {
        pomoTargetEpoch = 0;
        notify(
            I18n.t("quickactions.timer.notification.pomo_skipped_title"),
            I18n.t(pomoState === 0
                ? "quickactions.timer.notification.pomo_skipped_focus_body"
                : "quickactions.timer.notification.pomo_skipped_break_body"),
            "media-skip-forward"
        );
        completePomoSession();
    }

    function adjustPomoSetting(key, delta, min, max) {
        root[key] = Math.max(min, Math.min(max, root[key] + delta));
        saveState();
    }

    readonly property var pomoSettingLimits: ({
        work: { key: "pomoWorkLimit", min: 5, max: 60 },
        short: { key: "pomoShortBreakLimit", min: 1, max: 15 },
        long: { key: "pomoLongBreakLimit", min: 5, max: 45 },
        sessions: { key: "pomoTargetSessions", min: 1, max: 10 }
    })

    function isModeRunning(mode) {
        return [isTimerRunning, isStopwatchRunning, isPomoRunning][mode];
    }

    function startMode(mode) {
        if (!isModeRunning(mode)) toggleMode(mode);
    }

    function pauseMode(mode) {
        if (isModeRunning(mode)) toggleMode(mode);
    }

    function setTimer(ms) {
        timerTargetEpoch = 0;
        setTimerPreset(ms);
        updateExportedState();
    }

    function resetStopwatch() {
        swStartEpoch = 0;
        stopwatchLapOrReset();
    }

    function statusJson() {
        let now = Date.now();
        let timerMs = timerTargetEpoch > 0 ? Math.max(0, timerTargetEpoch - now) : timerRemainingMs;
        let swMs = swStartEpoch > 0 ? swAccumulatedMs + (now - swStartEpoch) : swAccumulatedMs;
        let pomoMs = pomoTargetEpoch > 0 ? Math.max(0, pomoTargetEpoch - now) : pomoRemainingMs;
        return JSON.stringify({
            timer: {
                running: isTimerRunning,
                remaining: formatTime(timerMs, false),
                remainingMs: timerMs,
                preset: formatTime(timerPresetMs, false),
                presetMs: timerPresetMs
            },
            stopwatch: {
                running: isStopwatchRunning,
                elapsed: formatTime(swMs, true),
                elapsedMs: swMs,
                laps: swLapData.map(l => ({ total: formatTime(l.total, true), lap: formatTime(l.diff, true) }))
            },
            pomodoro: {
                running: isPomoRunning,
                phase: ["focus", "short_break", "long_break"][pomoState],
                remaining: formatTime(pomoMs, false),
                remainingMs: pomoMs,
                session: pomoSessionsCount,
                work: pomoWorkLimit,
                short: pomoShortBreakLimit,
                long: pomoLongBreakLimit,
                sessions: pomoTargetSessions
            }
        });
    }

    IpcHandler {
        target: "timer"

        function status(): string { return root.statusJson(); }

        function timerStart(ms: int): void {
            if (ms > 0) root.setTimer(ms);
            root.startMode(0);
        }
        function timerPause(): void { root.pauseMode(0); }
        function timerToggle(): void {
            if (root.isTimerRunning) root.pauseMode(0);
            else root.startMode(0);
        }
        function timerReset(): void { root.resetTimer(); }
        function timerSet(ms: int): void { root.setTimer(ms); }

        function stopwatchStart(): void { root.startMode(1); }
        function stopwatchPause(): void { root.pauseMode(1); }
        function stopwatchToggle(): void {
            if (root.isStopwatchRunning) root.pauseMode(1);
            else root.startMode(1);
        }
        function stopwatchLap(): bool {
            if (!root.isStopwatchRunning) return false;
            root.stopwatchLapOrReset();
            return true;
        }
        function stopwatchReset(): void { root.resetStopwatch(); }

        function pomodoroStart(): void { root.startMode(2); }
        function pomodoroPause(): void { root.pauseMode(2); }
        function pomodoroToggle(): void {
            if (root.isPomoRunning) root.pauseMode(2);
            else root.startMode(2);
        }
        function pomodoroSkip(): void { root.skipPomoPhase(); }
        function pomodoroSet(setting: string, value: int): bool {
            let limit = root.pomoSettingLimits[setting];
            if (!limit || value < limit.min || value > limit.max) return false;
            root[limit.key] = value;
            root.saveState();
            return true;
        }
    }

    Timer {
        interval: 200
        repeat: true
        running: root.anyActive
        onTriggered: {
            let now = Date.now();

            if (root.timerTargetEpoch > 0) {
                let rem = root.timerTargetEpoch - now;
                if (rem <= 0) {
                    root.timerRemainingMs = 0;
                    root.timerTargetEpoch = 0;
                    root.notifyTimerFinished();
                    root.saveState();
                } else {
                    root.timerRemainingMs = rem;
                }
            }

            root.swDisplayMs = root.swStartEpoch > 0
                ? root.swAccumulatedMs + (now - root.swStartEpoch)
                : root.swAccumulatedMs;

            if (root.pomoTargetEpoch > 0) {
                let rem = root.pomoTargetEpoch - now;
                if (rem <= 0) {
                    root.pomoTargetEpoch = 0;
                    root.pomoRemainingMs = 0;
                    root.notifyPomoPhaseEnded();
                    root.completePomoSession();
                } else {
                    root.pomoRemainingMs = rem;
                }
            }

            root.updateExportedState();
        }
    }
}
