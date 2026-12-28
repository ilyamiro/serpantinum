pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

RefCountedService {
    id: root

    readonly property var _calculationMethods: [
        "muslim_world_league",
        "egyptian",
        "karachi",
        "umm_al_qura",
        "dubai",
        "moonsighting_committee",
        "north_america",
        "kuwait",
        "qatar",
        "singapore",
        "tehran",
        "turkey"
    ]
    readonly property var _madhabNames: ["shafi", "hanafi"]

    function _computeState() {
        let raw = Config.rawSettings;
        let data = Location.locationData;
        if (!data || typeof data !== "object") data = {};

        // Read both coordinates from the same location snapshot. Location's
        // individual latitude/longitude bindings can briefly lag each other
        // while settings update, which must never reach the core command line.
        let lat = data.latitude !== undefined && data.latitude !== null && data.latitude !== "" ? Number(data.latitude) : 0.0;
        let lon = data.longitude !== undefined && data.longitude !== null && data.longitude !== "" ? Number(data.longitude) : 0.0;
        let valid = isFinite(lat) && isFinite(lon)
            && !(lat === 0 && lon === 0)
            && lat >= -90 && lat <= 90
            && lon >= -180 && lon <= 180;

        let timezone = data.timezone !== undefined && data.timezone !== null ? String(data.timezone).trim() : "";
        if (timezone.toLowerCase() === "unknown") timezone = "";

        let prayer = raw && typeof raw === "object" ? raw.prayer : null;
        let setting = function(key, fallback) {
            if (!prayer || typeof prayer !== "object" || prayer[key] === undefined || prayer[key] === null) return fallback;
            return prayer[key];
        };

        let methodRaw = String(setting("calculation_method", "muslim_world_league")).trim().toLowerCase().replace(/[\s-]+/g, "_");
        let method = root._calculationMethods.indexOf(methodRaw) !== -1 ? methodRaw : "muslim_world_league";
        let madhabRaw = String(setting("madhab", "shafi")).trim().toLowerCase();
        let madhab = root._madhabNames.indexOf(madhabRaw) !== -1 ? madhabRaw : "shafi";
        let offset = Number(setting("notification_offset_minutes", 10));
        if (!isFinite(offset)) offset = 10;
        offset = Math.max(0, Math.min(180, Math.round(offset)));

        let on = setting("enabled", false) === true;
        let hover = setting("open_on_hover", true) !== false;

        return {
            "prayerEnabled": on,
            "openOnHover": hover,
            "latitude": lat,
            "longitude": lon,
            "timezone": timezone,
            "hasValidLocation": valid,
            "calculationMethod": method,
            "madhab": madhab,
            "notificationOffsetMinutes": offset,
            "fingerprint": String(lat) + "|" + String(lon) + "|" + timezone + "|" + method + "|" + madhab
        };
    }

    readonly property var _state: root._computeState()
    readonly property bool prayerEnabled: _state.prayerEnabled
    readonly property bool openOnHover: _state.openOnHover
    onPrayerEnabledChanged: root._handleInputs()
    readonly property real latitude: _state.latitude
    readonly property real longitude: _state.longitude
    readonly property string city: Location.city
    readonly property string timezone: _state.timezone
    readonly property bool hasValidLocation: _state.hasValidLocation
    readonly property bool needsLocation: !root.hasValidLocation

    readonly property string calculationMethod: _state.calculationMethod
    readonly property string madhab: _state.madhab
    readonly property int notificationOffsetMinutes: _state.notificationOffsetMinutes

    readonly property string fingerprint: _state.fingerprint

    property var times: []
    property var tomorrowFajr: null
    property string snapshotDate: ""
    property bool isReady: false
    property bool isLoading: false
    property string errorCode: ""
    property string errorMessage: ""
    property double nowMs: Date.now()

    property bool _suspended: false
    property string _lastFingerprint: ""
    property int _exitCount: 0

    readonly property var _command: {
        let s = root._state;
        if (!s.prayerEnabled || !s.hasValidLocation) return [];
        let args = [
            "serpantinum-core", "watch", "prayer",
            "--latitude", String(s.latitude),
            "--longitude", String(s.longitude)
        ];
        if (s.timezone !== "") {
            args.push("--timezone", s.timezone);
        }
        args.push("--method", s.calculationMethod, "--madhab", s.madhab);
        return args;
    }

    readonly property var nextPrayer: {
        if (!root.isReady) return null;
        let now = root.nowMs;
        let list = root.times;
        if (Array.isArray(list)) {
            for (let i = 0; i < list.length; i++) {
                let item = list[i];
                if (item && Number(item.timestamp_ms) > now) return item;
            }
        }
        let tomorrow = root.tomorrowFajr;
        if (tomorrow && Number(tomorrow.timestamp_ms) > now) return tomorrow;
        return null;
    }
    readonly property string nextPrayerId: {
        let next = root.nextPrayer;
        return next && next.id !== undefined && next.id !== null ? String(next.id) : "";
    }
    function prayerDisplayName(id) {
        let key = String(id || "").trim().toLowerCase();
        let fallback = ({
            "fajr": "Fajr",
            "dhuhr": "Dhuhr",
            "asr": "Asr",
            "maghrib": "Maghrib",
            "isha": "Isha"
        })[key];
        if (!fallback) return "";
        return I18n.t("prayer." + key, fallback);
    }
    readonly property string nextPrayerName: root.prayerDisplayName(root.nextPrayerId)
    readonly property double nextPrayerTimeMs: {
        let next = root.nextPrayer;
        return next ? Number(next.timestamp_ms) : 0;
    }
    readonly property int countdownSeconds: {
        let next = root.nextPrayer;
        if (!next) return 0;
        return Math.max(0, Math.floor((Number(next.timestamp_ms) - root.nowMs) / 1000));
    }
    readonly property bool isNextTomorrow: {
        let next = root.nextPrayer;
        if (!next) return false;
        let list = root.times;
        if (Array.isArray(list)) {
            for (let i = 0; i < list.length; i++) {
                let item = list[i];
                if (item && Number(item.timestamp_ms) > root.nowMs) return false;
            }
        }
        return true;
    }

    function _formatTemplate(key, fallbackTemplate, values) {
        let template = String(I18n.t(key, fallbackTemplate));
        for (let k in values) {
            let re = new RegExp("\\{" + k + "\\}", "g");
            template = template.replace(re, String(values[k]));
        }
        return template;
    }

    function formatCountdown(seconds) {
        let total = Number(seconds);
        if (!isFinite(total) || total < 60) {
            return I18n.t("prayer.countdown.less_than_minute", "<1m");
        }
        let minutes = Math.floor(total / 60);
        if (minutes < 60) {
            return root._formatTemplate("prayer.countdown.minutes", "{minutes}m", { "minutes": minutes });
        }
        let hours = Math.floor(minutes / 60);
        let remaining = minutes % 60;
        return root._formatTemplate("prayer.countdown.hours_minutes", "{hours}h {minutes}m", {
            "hours": hours,
            "minutes": remaining
        });
    }

    readonly property string countdownText: {
        if (!root.isReady || !root.nextPrayer) return "";
        return root.formatCountdown(root.countdownSeconds);
    }

    function _resetSnapshot() {
        root.times = [];
        root.tomorrowFajr = null;
        root.snapshotDate = "";
        root.isReady = false;
        root.errorCode = "";
        root.errorMessage = "";
    }

    function _clearData() {
        root._resetSnapshot();
        root.isLoading = false;
        root._exitCount = 0;
    }

    function _stopRestartTimer() {
        restartTimer.stop();
    }

    function _startFresh() {
        root._lastFingerprint = root.fingerprint;
        restartTimer.stop();
        root._suspended = false;
        root._resetSnapshot();
        root.isLoading = true;
        root._exitCount = 0;
    }

    function _beginRestart() {
        root._suspended = true;
        restartTimer.restart();
        root._resetSnapshot();
        root.isLoading = true;
        root._exitCount = 0;
    }

    function _handleInputs() {
        if (!root.prayerEnabled || !root.hasValidLocation) {
            if (root._lastFingerprint !== "" || root.isReady || root.isLoading || root.times.length > 0 || root.errorCode !== "") {
                root._lastFingerprint = "";
                restartTimer.stop();
                root._suspended = false;
                root._clearData();
            }
            return;
        }
        if (root.subscribers <= 0) return;

        let fp = root.fingerprint;
        if (root._lastFingerprint === "") {
            root._startFresh();
            return;
        }
        if (root._lastFingerprint !== fp) {
            root._lastFingerprint = fp;
            root._beginRestart();
        }
    }

    function refresh() {
        if (!root.prayerEnabled || !root.hasValidLocation) {
            root._handleInputs();
            return;
        }
        if (root.subscribers <= 0) return;
        root._lastFingerprint = root.fingerprint;
        root._beginRestart();
    }

    function _invalidResponse() {
        root.times = [];
        root.tomorrowFajr = null;
        root.snapshotDate = "";
        root.isReady = false;
        root.isLoading = false;
        root.errorMessage = "";
        root.errorCode = "invalid_response";
        root._exitCount = 0;
    }

    function _normalizePrayer(item) {
        if (!item || typeof item !== "object" || Array.isArray(item)) return null;
        let ts = Number(item.timestamp_ms);
        if (!isFinite(ts) || ts <= 0) return null;
        return {
            "id": item.id !== undefined && item.id !== null ? String(item.id) : "",
            "hour": item.hour !== undefined && item.hour !== null ? Number(item.hour) : 0,
            "minute": item.minute !== undefined && item.minute !== null ? Number(item.minute) : 0,
            "timestamp_ms": ts,
            "date": item.date !== undefined && item.date !== null ? String(item.date) : ""
        };
    }

    function _applySnapshot(payload) {
        if (!payload || typeof payload !== "object" || Array.isArray(payload) || typeof payload.valid !== "boolean") {
            root._invalidResponse();
            return;
        }

        if (!payload.valid) {
            root.times = [];
            root.tomorrowFajr = null;
            root.snapshotDate = "";
            root.isReady = false;
            root.isLoading = false;
            root.errorMessage = typeof payload.message === "string" ? payload.message : "";
            root.errorCode = typeof payload.error === "string" && payload.error !== "" ? payload.error : "unavailable";
            root._exitCount = 0;
            return;
        }

        let rawTimes = payload.times;
        if (!Array.isArray(rawTimes) || rawTimes.length === 0) {
            root._invalidResponse();
            return;
        }
        let normalized = [];
        for (let i = 0; i < rawTimes.length; i++) {
            let item = root._normalizePrayer(rawTimes[i]);
            if (!item) {
                root._invalidResponse();
                return;
            }
            normalized.push(item);
        }

        let tomorrow = null;
        if (payload.tomorrow_fajr !== null && payload.tomorrow_fajr !== undefined) {
            tomorrow = root._normalizePrayer(payload.tomorrow_fajr);
            if (!tomorrow) {
                root._invalidResponse();
                return;
            }
        }

        root.times = normalized;
        root.tomorrowFajr = tomorrow;
        root.snapshotDate = typeof payload.date === "string" ? payload.date : "";
        root.errorMessage = "";
        root.errorCode = "";
        root.isLoading = false;
        root._exitCount = 0;
        root.nowMs = Date.now();
        root.isReady = true;
    }

    function _handleProcessExit(exitCode, exitStatus) {
        if (root.subscribers <= 0 || !root.prayerEnabled || !root.hasValidLocation || root._suspended) return;
        root._exitCount++;
        if (root._exitCount <= 5) return;
        root.times = [];
        root.tomorrowFajr = null;
        root.snapshotDate = "";
        root.isReady = false;
        root.isLoading = false;
        root.errorCode = "unavailable";
        root.errorMessage = "";
    }

    onActivated: root._handleInputs()
    onDeactivated: {
        root._lastFingerprint = "";
        restartTimer.stop();
        root._suspended = false;
        root._clearData();
    }

    Connections {
        target: Location
        function onLocationUpdated() { root._handleInputs(); }
    }

    Connections {
        target: Config
        function onSettingsLoaded() { root._handleInputs(); }
        function onRawSettingsChanged() { root._handleInputs(); }
    }

    Timer {
        id: clockTimer
        interval: 1000
        repeat: true
        running: root.active
        onRunningChanged: if (running) root.nowMs = Date.now()
        onTriggered: root.nowMs = Date.now()
    }

    Timer {
        id: restartTimer
        interval: 50
        repeat: false
        onTriggered: root._suspended = false
    }

    JsonStreamProcess {
        id: stream
        active: root.active && root.prayerEnabled && root.hasValidLocation && !root._suspended
        command: root._command
        deduplicate: true
        maxRetries: 5
        restartInterval: 500
        messageHandler: function(payload) { root._applySnapshot(payload); }
        onExited: function(exitCode, exitStatus) { root._handleProcessExit(exitCode, exitStatus); }
    }
}
