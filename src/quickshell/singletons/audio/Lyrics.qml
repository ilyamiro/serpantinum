pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../../"

Item {
    id: root

    property int subscribers: 0
    property var customPlayer: null
    readonly property var player: customPlayer || MprisController.activePlayer

    readonly property bool isMediaActive: {
        try {
            return !!player && player.playbackState !== MprisPlaybackState.Stopped && (player.trackTitle || "") !== "";
        } catch (e) {
            return false;
        }
    }
    readonly property string trackTitle: {
        try {
            return player ? String(player.trackTitle || "") : "";
        } catch (e) {
            return "";
        }
    }
    readonly property string trackArtist: {
        try {
            return player ? String(player.trackArtist || "") : "";
        } catch (e) {
            return "";
        }
    }
    readonly property string currentTrackKey: isMediaActive ? (trackArtist.trim() + " - " + trackTitle.trim()) : ""

    property var localCache: ({})

    function getMemCache() {
        try {
            if (typeof globalThis !== "undefined" && globalThis) {
                if (!globalThis._serpantinumLyrics) globalThis._serpantinumLyrics = {};
                return globalThis._serpantinumLyrics;
            }
        } catch(e) {}
        if (!root.localCache) root.localCache = {};
        return root.localCache;
    }

    property var lyrics: []
    property bool hasLyrics: false
    property bool loading: false
    property string activeFetchKey: ""
    property string lastFetchedKey: ""
    property real currentPosition: 0
    // Lyrics without timestamps: shown whole and scrolled along with the song
    property bool unsynced: false
    property string source: ""
    // Other lyrics the search found, best first, in the same shape as the result
    property var alternatives: []
    // The whole result shown now, as the core gave it
    property var currentResult: null

    readonly property real unsyncedProgress: {
        if (!unsynced || !hasLyrics) return 0;
        let len = getPlayerDurationSec();
        return len > 0 ? Math.max(0, Math.min(1, currentPosition / len)) : 0;
    }

    function findLineIndex(ly, pos) {
        if (!ly || ly.length === 0) return -1;
        let lo = 0;
        let hi = ly.length - 1;
        let idx = -1;
        while (lo <= hi) {
            let mid = (lo + hi) >> 1;
            if (pos >= ly[mid].time) {
                idx = mid;
                lo = mid + 1;
            } else {
                hi = mid - 1;
            }
        }
        return idx;
    }

    function cancelSession() {
        findProcess.targetKey = "";
        findProcess.nextCommand = [];
        findProcess.running = false;
        fileProcess.targetKey = "";
        fileProcess.nextCommand = [];
        fileProcess.running = false;
    }

    function putMemCache(key, result) {
        let mem = getMemCache();
        if (!mem) return;
        if (mem[key] !== undefined) delete mem[key];
        mem[key] = result;
        let keys = Object.keys(mem);
        while (keys.length > 50) {
            delete mem[keys.shift()];
        }
    }

    readonly property int currentIndex: {
        if (!hasLyrics || unsynced || lyrics.length === 0) return -1;
        return findLineIndex(lyrics, currentPosition);
    }

    function subscribe() {
        subscribers++;
        if (root.hasLyrics || root.isMediaActive) {
            syncPositionNow();
        }
        triggerSearch();
    }

    function unsubscribe() {
        subscribers = Math.max(0, subscribers - 1);
        if (subscribers === 0) {
            searchTimeoutTimer.stop();
            cacheReadProcess.targetKey = "";
            cancelSession();
            if (loading) {
                loading = false;
                lastFetchedKey = "";
                activeFetchKey = "";
            }
        }
    }

    // MPRIS gives microseconds; some players send milliseconds or seconds
    function getPlayerDurationSec() {
        let len = root.player ? Number(root.player.length) : 0;
        if (!isFinite(len) || len <= 0) return 0;
        if (len >= 1000000) return len / 1000000.0;
        if (len > 1000) return len / 1000.0;
        return len;
    }

    function getLineOpacity(idx, curIdx) {
        if (root.unsynced) return 0.90;
        if (curIdx < 0) return 0.50;
        if (idx === curIdx) return 1.0;
        let d = Math.abs(idx - curIdx);
        if (d === 1) return 0.60;
        if (d === 2) return 0.38;
        return Math.max(0.20, 0.38 - ((d - 2) * 0.08));
    }

    property var _preparedWords: ({})

    function _getPreparedWords(modelData) {
        let words = modelData.words;
        if (!words || words.length === 0) return null;
        let key = modelData.time + "|" + modelData.text;
        let cached = root._preparedWords[key];
        if (cached) return cached;
        let n = words.length;
        let out = new Array(n);
        for (let i = 0; i < n; i++) {
            let w = words[i];
            let end = (w.endTime !== undefined && w.endTime > w.time) ? w.endTime : (i < n - 1 ? words[i + 1].time : (w.time + 0.8));
            let sp = "";
            if (i < n - 1) {
                let nextW = words[i + 1];
                if (!w.text.endsWith(" ") && !nextW.text.startsWith(" ")) {
                    if (/\S/.test(w.text) && !/^[,.\!?:;)\]]/.test(nextW.text)) {
                        sp = " ";
                    }
                }
            }
            let esc = w.text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
            out[i] = { time: w.time, end: end, sp: sp, esc: esc };
        }
        root._preparedWords[key] = out;
        return out;
    }

    function renderActiveLineText(modelData, pos, highlightColor, textColor) {
        let prepared = root._getPreparedWords(modelData);
        if (!prepared) {
            return modelData.text !== "" ? modelData.text : "♪";
        }
        let n = prepared.length;
        let activeIdx = -1;
        for (let i = 0; i < n; i++) {
            let w = prepared[i];
            if (pos >= w.time && pos < w.end) {
                activeIdx = i;
                break;
            }
        }
        let highlight = highlightColor ? highlightColor.toString() : "#cba6f7";
        let baseText = textColor ? textColor.toString() : "#cdd6f4";
        let parsedTextCol = (textColor && textColor.r !== undefined) ? textColor : Qt.color(baseText);
        let upcoming = Qt.rgba(parsedTextCol.r, parsedTextCol.g, parsedTextCol.b, 0.40).toString();
        let html = "";
        for (let i = 0; i < n; i++) {
            let w = prepared[i];
            let col = i === activeIdx ? highlight : ((pos >= w.end || (activeIdx !== -1 && i < activeIdx)) ? baseText : upcoming);
            html += "<font color='" + col + "'>" + w.esc + "</font>" + w.sp;
        }
        return html.trim();
    }

    property real polledPosition: 0
    property real nextBoundaryTime: Infinity

    function computeNextBoundary() {
        let ly = root.lyrics;
        if (!root.hasLyrics || !ly || ly.length === 0) return Infinity;
        let p = root.currentPosition;
        if (root.unsynced) return p + 1.0;
        let idx = findLineIndex(ly, p);
        let best = Infinity;
        if (idx + 1 < ly.length) best = ly[idx + 1].time;
        if (idx >= 0) {
            let words = ly[idx].words;
            if (words) {
                for (let i = 0; i < words.length; i++) {
                    let w = words[i];
                    let end = w._end !== undefined ? w._end : ((w.endTime !== undefined && w.endTime > w.time) ? w.endTime : (i < words.length - 1 ? words[i + 1].time : (w.time + 0.8)));
                    if (w.time > p && w.time < best) best = w.time;
                    if (end > p && end < best) best = end;
                }
            }
        }
        return best;
    }

    property real pendingJumpPosition: -1
    property real seekGuardTarget: 0
    property double seekGuardUntil: 0

    function noteSeek(t) {
        root.seekGuardTarget = t;
        root.seekGuardUntil = Date.now() + 1500;
        root.pendingJumpPosition = -1;
        root.polledPosition = t;
        root.currentPosition = t;
    }

    function applyPosition(pos) {
        if (typeof pos !== "number" || !isFinite(pos) || pos < 0) return;

        if (root.seekGuardUntil > 0) {
            if (Date.now() < root.seekGuardUntil && Math.abs(pos - root.seekGuardTarget) > 1.5) return;
            root.seekGuardUntil = 0;
        }

        root.polledPosition = pos;

        if (pos < root.currentPosition - 0.3) {
            let pending = root.pendingJumpPosition;
            if (pending >= 0 && Math.abs(pos - pending) < 1.5) {
                root.pendingJumpPosition = -1;
                root.currentPosition = pos;
            } else {
                root.pendingJumpPosition = pos;
            }
            return;
        }

        root.pendingJumpPosition = -1;
        if (pos >= root.nextBoundaryTime) {
            root.currentPosition = pos;
        }
    }

    onCurrentPositionChanged: root.nextBoundaryTime = root.computeNextBoundary()

    function syncPositionNow() {
        let pos = -1;
        if (root.player) {
            if (typeof root.player.positionChanged === "function") {
                root.player.positionChanged();
            }
            pos = root.player.position;
        } else {
            pos = MprisController.livePosition;
        }
        if (typeof pos === "number" && isFinite(pos) && pos >= 0) {
            root.polledPosition = pos;
            root.currentPosition = pos;
        }
    }

    function refreshForLyrics() {
        if (root.hasLyrics && root.subscribers > 0) {
            root.syncPositionNow();
        }
        root.nextBoundaryTime = root.computeNextBoundary();
    }

    onLyricsChanged: {
        root._preparedWords = ({});
        root.refreshForLyrics();
    }
    onHasLyricsChanged: root.refreshForLyrics()

    Timer {
        id: positionTimer
        interval: 100
        repeat: true
        running: root.subscribers > 0 && root.hasLyrics && root.isMediaActive && (root.player ? root.player.isPlaying : false)
        onRunningChanged: {
            if (running) positionTimer.interval = 25;
        }
        onTriggered: {
            if (root.player) {
                if (typeof root.player.positionChanged === "function") {
                    root.player.positionChanged();
                }
                root.applyPosition(root.player.position);
            } else {
                root.applyPosition(MprisController.livePosition);
            }
            positionTimer.interval = (root.nextBoundaryTime - root.polledPosition < 0.3) ? 25 : 100;
        }
    }

    Timer {
        id: searchTimeoutTimer
        interval: 20000
        repeat: false
        onTriggered: {
            if (root.loading) {
                cancelSession();
                root.loading = false;
            }
        }
    }

    Connections {
        target: MprisController
        enabled: root.subscribers > 0
        function onLivePositionChanged() {
            if (!root.player || !root.player.isPlaying) {
                root.currentPosition = MprisController.livePosition;
            }
        }
        function onActivePlayerChanged() {
            if (!root.customPlayer) {
                root.triggerSearch();
            }
        }
    }

    Connections {
        target: root.player
        enabled: root.subscribers > 0
        function onPositionChanged() {
            if (!root.player) return;
            if (root.player.isPlaying) {
                if (!positionTimer.running) root.applyPosition(root.player.position);
            } else {
                root.pendingJumpPosition = -1;
                root.currentPosition = root.player.position;
            }
        }
        function onTrackTitleChanged() {
            root.triggerSearch();
        }
        function onTrackArtistChanged() {
            root.triggerSearch();
        }
        function onPlaybackStateChanged() {
            root.triggerSearch();
        }
    }

    onCurrentTrackKeyChanged: triggerSearch()
    onPlayerChanged: triggerSearch()

    property double lastAttemptAt: 0

    function resetPositionGuards() {
        root.pendingJumpPosition = -1;
        root.seekGuardUntil = 0;
    }

    function triggerSearch() {
        if (root.subscribers <= 0) return;

        if (!isMediaActive || currentTrackKey === "") {
            lastFetchedKey = "";
            activeFetchKey = "";
            cancelSession();
            lyrics = [];
            hasLyrics = false;
            unsynced = false;
            alternatives = [];
            loading = false;
            searchTimeoutTimer.stop();
            return;
        }

        let isNewKey = currentTrackKey !== activeFetchKey;
        if (!isNewKey) {
            if (lyrics && lyrics.length > 0) return;
            if (loading) return;
            if (Date.now() - lastAttemptAt < 30000) return;
        }

        lastFetchedKey = currentTrackKey;
        activeFetchKey = currentTrackKey;
        cancelSession();
        searchTimeoutTimer.stop();
        cacheReadProcess.targetKey = "";
        if (isNewKey) resetPositionGuards();
        lyrics = [];
        hasLyrics = false;
        unsynced = false;
        alternatives = [];
        loading = true;
        lastAttemptAt = Date.now();
        checkCacheAndFetch(currentTrackKey);
    }

    function checkCacheAndFetch(key) {
        let mem = getMemCache();
        if (mem && mem[key] && Array.isArray(mem[key].lines) && mem[key].lines.length > 0) {
            applyResult(mem[key], key, false);
            return;
        }

        root.loading = true;
        cacheReadProcess.targetKey = key;
        let cacheFile = root.cacheFilePath(key);
        if (cacheReadProcess.path === cacheFile) cacheReadProcess.reload();
        else cacheReadProcess.path = cacheFile;
    }

    function cacheFilePath(key) {
        return Caching.getCacheDir("lyrics-v3") + "/" + Qt.md5(key) + ".json";
    }

    function saveLyricsToDisk(key, result) {
        if (!key || !result || !result.lines || result.lines.length === 0) return;
        try {
            saveLyricsProcess.path = root.cacheFilePath(key);
            saveLyricsProcess.save(result);
        } catch (e) {}
    }

    // A result of `serpantinum-core lyrics find|file`: {found, source, synced, word, lines, alternatives}
    function applyResult(result, key, shouldSaveToDisk) {
        if (key !== root.activeFetchKey) return;
        searchTimeoutTimer.stop();
        let lines = result && Array.isArray(result.lines) ? result.lines : [];
        if (lines.length === 0) {
            root.currentResult = null;
            root.syncOffset = 0;
            root.syncMode = "";
            root.loading = false;
            root.hasLyrics = false;
            root.lyrics = [];
            root.unsynced = false;
            root.source = "";
            root.alternatives = [];
            return;
        }
        root.currentResult = result;
        root.unsynced = result.synced === false;
        root.source = result.source || "";
        root.alternatives = Array.isArray(result.alternatives) ? result.alternatives : [];
        let own = result.offset !== undefined && result.offset !== null;
        let learned = (!own && result.synced !== false && sameVersion(result)) ? learnedDelay(root.playerName) : 0;
        root.syncOffset = own ? (Number(result.offset) || 0) : learned;
        root.syncMode = own ? (result.syncMode || "") : (learned !== 0 ? "learned" : "");
        root.lyrics = shiftLines(lines, root.syncOffset);
        root.hasLyrics = true;
        root.loading = false;
        putMemCache(key, result);
        if (shouldSaveToDisk !== false) saveLyricsToDisk(key, result);
    }

    // ---- Timing offset: seconds the lyrics are moved by, kept per song ----------------------
    // Positive when the song reaches a line later than the lyrics say (a longer video intro, a
    // player that reports its position early). The shown lines carry the moved times, so seeking
    // by clicking a line and the word highlight follow it.
    property real syncOffset: 0
    // "" (as found), "manual" (set by hand for this song) or "learned" (this player's usual delay)
    property string syncMode: ""

    // ---- What each player's delay usually is, learned from offsets set by hand ----------------
    // A player that reports its position early or late moves every song by the same amount, so
    // once a few songs agree, new ones on that player start with it. Only songs whose lyrics last
    // as long as the track count: another version (a longer intro) says nothing about the player.
    readonly property string playerName: {
        try {
            return player ? String(player.identity || player.desktopEntry || "") : "";
        } catch (e) {
            return "";
        }
    }
    property var playerDelays: ({})
    readonly property int learnSamples: 8

    function sameVersion(result) {
        let a = result ? Number(result.duration) : 0;
        let b = getPlayerDurationSec();
        return a > 0 && b > 0 && Math.abs(a - b) <= 2.0;
    }

    function median(values) {
        let v = values.slice().sort(function(x, y) { return x - y; });
        let m = v.length >> 1;
        return v.length % 2 ? v[m] : (v[m - 1] + v[m]) / 2;
    }

    // The delay new songs on this player start with: needs two songs that agree within 0.35 s
    function learnedDelay(name) {
        let list = (root.playerDelays && root.playerDelays[name]) || [];
        if (list.length < 2) return 0;
        let offs = list.map(function(e) { return e.offset; });
        let mid = median(offs);
        let spread = median(offs.map(function(o) { return Math.abs(o - mid); }));
        if (spread > 0.35 || Math.abs(mid) < 0.05) return 0;
        return Math.round(mid * 100) / 100;
    }

    property var pendingSample: null

    Timer {
        id: learnTimer
        interval: 4000
        onTriggered: {
            let p = root.pendingSample;
            root.pendingSample = null;
            if (!p || p.name === "") return;
            let all = Object.assign({}, root.playerDelays || {});
            let list = (all[p.name] || []).filter(function(e) { return e.key !== p.key; });
            list.push({ key: p.key, offset: p.offset });
            while (list.length > root.learnSamples) list.shift();
            all[p.name] = list;
            root.playerDelays = all;
            playerDelaysFile.save(all);
        }
    }

    JsonStateFile {
        id: playerDelaysFile
        printErrors: false
        path: Caching.getStateDir("lyrics") + "/player-delays.json"
        onLoaded: function(json) {
            try {
                let parsed = JSON.parse(json);
                if (parsed && typeof parsed === "object") root.playerDelays = parsed;
            } catch (e) {}
        }
    }

    function shiftLines(lines, delta) {
        if (!delta) return lines;
        return lines.map(function(l) {
            let out = Object.assign({}, l, { time: l.time + delta });
            if (l.endTime !== undefined) out.endTime = l.endTime + delta;
            if (l.words && l.words.length > 0) {
                out.words = l.words.map(function(w) {
                    return Object.assign({}, w, { time: w.time + delta, endTime: w.endTime + delta });
                });
            }
            return out;
        });
    }

    function setSyncOffset(value, mode) {
        let res = root.currentResult;
        let key = root.activeFetchKey;
        if (!res || !root.hasLyrics || root.unsynced || key === "") return;
        let v = Math.max(-60, Math.min(60, Math.round(value * 100) / 100));
        let updated = Object.assign({}, res, { offset: v, syncMode: v === 0 && mode === "manual" ? "" : mode });
        root.currentResult = updated;
        root.syncOffset = v;
        root.syncMode = updated.syncMode;
        root.lyrics = shiftLines(res.lines, v);
        root.syncPositionNow();
        putMemCache(key, updated);
        saveLyricsToDisk(key, updated);
        if (mode === "manual" && sameVersion(res)) {
            root.pendingSample = { name: root.playerName, key: key, offset: v };
            learnTimer.restart();
        }
    }

    // While armed, a click on a line sets the offset instead of seeking
    property bool tapSyncArmed: false
    onActiveFetchKeyChanged: tapSyncArmed = false

    function nudgeSync(delta) {
        setSyncOffset(root.syncOffset + delta, "manual");
    }

    function resetSync() {
        setSyncOffset(0, "manual");
    }

    // "This line is being sung now": the most exact way to set the offset by hand
    function syncLineToNow(index) {
        let ly = root.lyrics;
        if (!ly || index < 0 || index >= ly.length) return;
        root.syncPositionNow();
        root.tapSyncArmed = false;
        setSyncOffset(root.syncOffset + (root.currentPosition - ly[index].time), "manual");
    }

    // Swaps in one of the other lyrics the search found, and keeps it for this song
    function useAlternative(index) {
        let alts = root.alternatives;
        let key = root.activeFetchKey;
        if (!alts || index < 0 || index >= alts.length || key === "" || !root.hasLyrics) return;
        let current = Object.assign({}, root.currentResult || {});
        delete current.alternatives;
        delete current.offset;
        delete current.syncMode;
        let chosen = alts[index];
        let rest = alts.slice();
        rest.splice(index, 1, current);
        let result = Object.assign({}, chosen, { found: true, alternatives: rest });
        applyResult(result, key, true);
    }

    function fetchLyrics(artist, title, requestKey) {
        if (requestKey !== root.currentTrackKey || requestKey !== root.activeFetchKey) return;
        loading = true;
        hasLyrics = false;
        lyrics = [];

        let album = "";
        try {
            if (root.player && root.player.trackAlbum)
                album = String(root.player.trackAlbum || "");
            else if (root.player && root.player.metadata && root.player.metadata["xesam:album"])
                album = String(root.player.metadata["xesam:album"] || "");
        } catch (e) {}

        let cmd = ["serpantinum-core", "lyrics", "find", "--title", String(title || "")];
        if (artist && String(artist).trim() !== "") cmd.push("--artist", String(artist));
        if (album.trim() !== "") cmd.push("--album", album);
        let dur = getPlayerDurationSec();
        if (dur > 1) cmd.push("--duration", dur.toFixed(1));

        searchTimeoutTimer.restart();
        startCore(findProcess, cmd, requestKey);
    }

    // Starts the process, or restarts it once the previous run has stopped
    function startCore(proc, cmd, key) {
        proc.targetKey = key;
        proc.nextCommand = cmd;
        if (proc.running) {
            proc.running = false;
        } else {
            proc.command = cmd;
            proc.nextCommand = [];
            proc.running = true;
        }
    }

    function loadLocalLyricsFile(filePath) {
        if (!filePath || filePath.trim() === "" || !root.isMediaActive) return;
        let cleanPath = filePath.toString();
        if (cleanPath.startsWith("file://")) {
            cleanPath = cleanPath.substring(7);
        }
        try {
            cleanPath = decodeURIComponent(cleanPath);
        } catch (e) {}

        let key = root.currentTrackKey;
        cancelSession();
        root.activeFetchKey = key;
        root.lastFetchedKey = key;
        startCore(fileProcess, ["serpantinum-core", "lyrics", "file", cleanPath], key);
    }

    component CoreProcess: Process {
        id: proc
        property string targetKey: ""
        property var nextCommand: []
        signal result(var parsed, string key)

        running: false
        onRunningChanged: {
            if (!running && proc.nextCommand.length > 0) {
                proc.command = proc.nextCommand;
                proc.nextCommand = [];
                proc.running = true;
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                if (proc.nextCommand.length > 0) return;
                let key = proc.targetKey;
                if (key === "" || key !== root.currentTrackKey || key !== root.activeFetchKey) return;
                // A run stopped early prints nothing: a newer run or the timeout takes over
                let raw = this.text ? this.text.trim() : "";
                if (raw === "") return;
                let parsed = null;
                try {
                    parsed = JSON.parse(raw);
                } catch (e) {
                    parsed = null;
                }
                proc.result(parsed, key);
            }
        }
    }

    CoreProcess {
        id: findProcess
        onResult: function(parsed, key) {
            root.applyResult(parsed && parsed.found ? parsed : null, key, true);
        }
    }

    CoreProcess {
        id: fileProcess
        onResult: function(parsed, key) {
            if (parsed && parsed.found) root.applyResult(parsed, key, true);
        }
    }

    JsonStateFile {
        id: cacheReadProcess
        printErrors: false
        property string targetKey: ""
        onLoaded: function(json) {
            let parsed = null;
            try {
                parsed = JSON.parse(json);
            } catch (e) {}
            handleRead(parsed);
        }
        onLoadFailed: handleRead(null)

        function handleRead(parsed) {
            let key = cacheReadProcess.targetKey;
            if (key === "" || key !== root.currentTrackKey || key !== root.activeFetchKey) return;

            if (parsed && Array.isArray(parsed.lines) && parsed.lines.length > 0) {
                root.putMemCache(key, parsed);
                root.applyResult(parsed, key, false);
                return;
            }

            root.fetchLyrics(root.trackArtist, root.trackTitle, key);
        }
    }

    JsonStateFile {
        id: saveLyricsProcess
        printErrors: false
        preload: false
    }
}
