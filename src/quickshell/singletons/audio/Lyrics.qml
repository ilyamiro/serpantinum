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
        if (typeof globalThis !== "undefined" && globalThis) {
            if (!globalThis._serpantinumLyrics) globalThis._serpantinumLyrics = {};
            return globalThis._serpantinumLyrics;
        }
        if (!root.localCache) root.localCache = {};
        return root.localCache;
    }

    property var lyrics: []
    property bool hasLyrics: false
    property bool loading: false
    property string activeFetchKey: ""
    property string lastFetchedKey: ""
    property real currentPosition: 0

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

    property var afterSources: null

    function stopSearch() {
        afterSources = null;
        findProcess.startedKey = "";
        findProcess.running = false;
    }

    function stopFileRead() {
        fileProcess.startedKey = "";
        fileProcess.running = false;
    }

    function putMemCache(key, list) {
        let mem = getMemCache();
        if (!mem) return;
        if (mem[key] !== undefined) delete mem[key];
        mem[key] = list;
        let keys = Object.keys(mem);
        while (keys.length > 50) {
            delete mem[keys.shift()];
        }
    }

    readonly property int currentIndex: {
        if (!hasLyrics || lyrics.length === 0) return -1;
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
            stopFileRead();
            stopSearch();
            if (loading) {
                loading = false;
                lastFetchedKey = "";
                activeFetchKey = "";
            }
        }
    }

    function getLineOpacity(idx, curIdx) {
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
                    // Japanese, Chinese and Korean syllables are timed one by one with no space between
                    let cjk = /[\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af\uff00-\uffef]$/.test(w.text)
                        || /^[\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af\uff00-\uffef]/.test(nextW.text);
                    if (!cjk && /\S/.test(w.text) && !/^[,.\!?:;)\]]/.test(nextW.text)) {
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
        interval: 10000
        repeat: false
        onTriggered: {
            if (root.afterSources) root.afterSources();
            else if (root.loading && findProcess.running) root.loading = false;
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
            stopSearch();
            lyrics = [];
            hasLyrics = false;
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
        stopSearch();
        searchTimeoutTimer.stop();
        cacheReadProcess.targetKey = "";
        if (isNewKey) resetPositionGuards();
        lyrics = [];
        hasLyrics = false;
        loading = true;
        lastAttemptAt = Date.now();
        checkCacheAndFetch(currentTrackKey);
    }

    function checkCacheAndFetch(key) {
        let mem = getMemCache();
        if (mem && mem[key] && Array.isArray(mem[key]) && mem[key].length > 0) {
            applyLyrics(mem[key], key, false);
            return;
        }

        root.loading = true;
        cacheReadProcess.targetKey = key;
        let cacheFile = root.cacheFilePath(key);
        if (cacheReadProcess.path === cacheFile) cacheReadProcess.reload();
        else cacheReadProcess.path = cacheFile;
    }

    function cacheFilePath(key) {
        return Caching.getCacheDir("lyrics") + "/" + Qt.md5(key) + ".json";
    }

    function saveLyricsToDisk(key, parsedList) {
        if (!key || !parsedList || parsedList.length === 0) return;
        try {
            saveLyricsProcess.path = root.cacheFilePath(key);
            saveLyricsProcess.save(parsedList);
        } catch (e) { console.warn("Lyrics: saving lyrics failed", e); }
    }

    function applyLyrics(parsedList, key, shouldSaveToDisk) {
        if (key !== root.activeFetchKey) return;
        searchTimeoutTimer.stop();
        stopSearch();
        root.lyrics = parsedList;
        root.hasLyrics = parsedList && parsedList.length > 0;
        root.loading = false;
        if (root.hasLyrics) {
            putMemCache(key, parsedList);
            if (shouldSaveToDisk !== false) {
                saveLyricsToDisk(key, parsedList);
            }
        }
    }

    function parsedLines(text) {
        try {
            let list = JSON.parse(text);
            return Array.isArray(list) ? list : [];
        } catch (e) {
            return [];
        }
    }

    function handleFound(key, text) {
        if (key === "" || key !== root.currentTrackKey || key !== root.activeFetchKey) return;
        let lines = parsedLines(text);
        if (lines.length > 0) {
            applyLyrics(lines, key, true);
            return;
        }
        askSources(false, key, () => {
            searchTimeoutTimer.stop();
            root.loading = false;
            root.hasLyrics = false;
            root.lyrics = [];
        });
    }

    PluginParts {
        id: sources
        place: "music.lyrics"
        shown: root.subscribers > 0
        onReadyChanged: {
            if (ready.length === 0 || root.loading) return;
            root.lastAttemptAt = 0;
            root.triggerSearch();
        }
    }

    function trackInfo() {
        let player = root.player;
        return {
            "title": root.trackTitle,
            "artist": root.trackArtist,
            "album": String((player && (player.trackAlbum || (player.metadata && player.metadata["xesam:album"]))) || ""),
            "length": Number(MprisController.trackLength(player)) || 0
        };
    }

    function askSources(preferred, key, onNothing) {
        let asked = sources.ready.filter(part => part.item.preferred === preferred);
        let waiting = asked.length;
        if (waiting === 0) {
            onNothing();
            return;
        }
        let finish = () => {
            root.afterSources = null;
            onNothing();
        };
        root.afterSources = finish;
        searchTimeoutTimer.restart();
        for (let part of asked) {
            let answered = false;
            let done = result => {
                if (answered) return;
                answered = true;
                waiting--;
                if (root.afterSources !== finish) return;
                let lines = root.sourceLines(result);
                if (lines.length > 0) root.applyLyrics(lines, key, true);
                else if (waiting === 0) finish();
            };
            try {
                part.item.find(root.trackInfo(), done);
            } catch (e) {
                part.entry.context.log.error("lyrics source " + part.entry.id + " failed: " + e);
                done(null);
            }
        }
    }

    function sourceLines(result) {
        let lines = typeof result === "string" ? parseLrc(result) : Array.from(result || []);
        return lines.filter(line => line && typeof line.time === "number" && isFinite(line.time))
            .map(line => Object.assign({ "time": line.time, "text": String(line.text || "") }, Array.isArray(line.words) ? { "words": line.words.filter(word => word && typeof word.time === "number" && typeof word.text === "string") } : {}))
            .sort((a, b) => a.time - b.time);
    }

    function parseLrc(text) {
        let lines = [];
        for (let row of text.split(/\r?\n/)) {
            let stamps = row.match(/^(\s*\[\d+:\d+(?:[.:]\d+)?\])+/);
            if (!stamps) continue;
            let words = row.substring(stamps[0].length).replace(/<\d+:\d+(?:[.:]\d+)?>/g, "").trim();
            for (let stamp of stamps[0].match(/\d+:\d+(?:[.:]\d+)?/g)) {
                let parts = stamp.split(":");
                let seconds = parts.slice(1).join(".");
                lines.push({ "time": Number(parts[0]) * 60 + Number(seconds), "text": words });
            }
        }
        return lines;
    }

    function fetchLyrics(requestKey) {
        if (requestKey !== root.currentTrackKey || requestKey !== root.activeFetchKey) return;
        loading = true;
        hasLyrics = false;
        lyrics = [];

        stopSearch();
        askSources(true, requestKey, () => root.startSearch(requestKey));
    }

    function startSearch(requestKey) {
        let track = trackInfo();
        findProcess.pendingKey = requestKey;
        findProcess.command = ["serpantinum-core", "lyrics", "find", "--title", track.title, "--artist", track.artist, "--album", track.album, "--length", String(track.length)];
        searchTimeoutTimer.restart();
        findProcess.running = true;
    }

    function loadLocalLyricsFile(filePath) {
        if (!filePath || filePath.trim() === "" || !root.isMediaActive) return;
        let cleanPath = filePath.toString();
        if (cleanPath.startsWith("file://")) {
            try {
                cleanPath = decodeURIComponent(cleanPath.substring(7));
            } catch (e) { console.warn("Lyrics: decoding the lyrics path failed", e); }
        }

        stopFileRead();
        fileProcess.pendingKey = root.currentTrackKey;
        fileProcess.command = ["serpantinum-core", "lyrics", "file", cleanPath];
        fileProcess.running = true;
    }

    function loadLocalLyrics(key, text) {
        if (key === "" || key !== root.currentTrackKey) return;
        let parsed = parsedLines(text);
        if (parsed.length > 0) {
            stopSearch();
            root.activeFetchKey = key;
            root.lastFetchedKey = key;
            applyLyrics(parsed, key, true);
        }
    }

    JsonStateFile {
        id: cacheReadProcess
        printErrors: false
        property string targetKey: ""
        onLoaded: function(json) { handleRead(JSON.parse(json)); }
        onLoadFailed: handleRead(null)

        function handleRead(parsed) {
            let key = cacheReadProcess.targetKey;
            if (key === "" || key !== root.currentTrackKey || key !== root.activeFetchKey) return;

            if (Array.isArray(parsed) && parsed.length > 0) {
                root.putMemCache(key, parsed);
                root.applyLyrics(parsed, key, false);
                return;
            }

            root.fetchLyrics(key);
        }
    }

    JsonStateFile {
        id: saveLyricsProcess
        printErrors: false
        preload: false
    }

    Process {
        id: findProcess
        property string pendingKey: ""
        property string startedKey: ""
        onStarted: startedKey = pendingKey
        stdout: StdioCollector {
            onStreamFinished: root.handleFound(findProcess.startedKey, text)
        }
    }

    Process {
        id: fileProcess
        property string pendingKey: ""
        property string startedKey: ""
        onStarted: startedKey = pendingKey
        stdout: StdioCollector {
            onStreamFinished: root.loadLocalLyrics(fileProcess.startedKey, text)
        }
    }
}
