import QtQuick
import Quickshell
import Quickshell.Io
import "../"
import "../../"

GuideTab {
    id: displayTabRoot

    property var defaultDisplaySettings: ({
        "monitors": {},
        "primary": "",
        "order": []
    })

    property var displaySettings: JSON.parse(JSON.stringify(Config.getSetting("display", defaultDisplaySettings)))
    property var monitorsList: DisplayCache.monitors
    property bool animateCards: false

    readonly property string compositor: Compositor.name

    readonly property var arrangementMonitors: displayTabRoot.monitorsList.filter(function(m) {
        return m && m.active !== false
            && m.x !== undefined && m.x !== null
            && m.y !== undefined && m.y !== null
            && m.logicalWidth > 0 && m.logicalHeight > 0;
    })
    readonly property bool supportsArrangement: Compositor.supportsOutputPosition && displayTabRoot.arrangementMonitors.length > 1

    readonly property string primaryMonitor: {
        let p = displayTabRoot.displaySettings && displayTabRoot.displaySettings.primary ? String(displayTabRoot.displaySettings.primary) : "";
        for (let i = 0; i < displayTabRoot.monitorsList.length; i++) {
            if (displayTabRoot.monitorsList[i] && displayTabRoot.monitorsList[i].name === p) return p;
        }
        return displayTabRoot.monitorsList.length > 0 && displayTabRoot.monitorsList[0] ? displayTabRoot.monitorsList[0].name : "";
    }

    readonly property var sortedMonitors: {
        let out = [];
        let primary = displayTabRoot.primaryMonitor;
        let list = displayTabRoot.monitorsList;
        let order = displayTabRoot.monitorOrder;
        let primaryMon = null;
        let rest = [];

        for (let i = 0; i < list.length; i++) {
            let m = list[i];
            if (!m) continue;
            if (m.name === primary) primaryMon = m;
            else rest.push({ mon: m, fallback: i, rank: order.indexOf(String(m.name)) });
        }

        rest.sort(function(a, b) {
            let ra = a.rank >= 0 ? a.rank : 10000 + a.fallback;
            let rb = b.rank >= 0 ? b.rank : 10000 + b.fallback;
            if (ra !== rb) return ra - rb;
            return a.fallback - b.fallback;
        });

        if (primaryMon) out.push(primaryMon);
        for (let i = 0; i < rest.length; i++) out.push(rest[i].mon);
        return out;
    }

    readonly property var monitorOrder: {
        let order = displayTabRoot.displaySettings && displayTabRoot.displaySettings.order;
        if (!order || order.length === undefined) return [];
        let out = [];
        for (let i = 0; i < order.length; i++) out.push(String(order[i]));
        return out;
    }

    function orderedMonitorNames() {
        let out = [];
        let list = displayTabRoot.sortedMonitors;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].name) out.push(list[i].name);
        }
        return out;
    }

    function monitorRank(name) {
        return displayTabRoot.orderedMonitorNames().indexOf(String(name || ""));
    }

    function canMoveMonitorUp(name) {
        return displayTabRoot.monitorRank(name) > 1;
    }

    function canMoveMonitorDown(name) {
        let names = displayTabRoot.orderedMonitorNames();
        let rank = names.indexOf(String(name || ""));
        return rank >= 1 && rank < names.length - 1;
    }

    function moveMonitor(name, delta) {
        let target = String(name || "");
        if (!target || !delta) return;
        let names = displayTabRoot.orderedMonitorNames();
        let from = names.indexOf(target);
        if (from < 1) return;
        let to = from + delta;
        if (to < 1 || to >= names.length) return;

        let flick = displayTabRoot.primaryFlickable;
        let scrollY = flick ? flick.contentY : -1;
        let animate = displayTabRoot.animateCards;
        displayTabRoot.animateCards = false;

        names.splice(from, 1);
        names.splice(to, 0, target);

        let current = Config.getSetting("display", displayTabRoot.defaultDisplaySettings);
        current.order = names;
        Config.setSetting("display", current);
        displayTabRoot.displaySettings = JSON.parse(JSON.stringify(current));

        if (flick) {
            displayTabRoot.pendingScrollY = scrollY;
            displayTabRoot.pendingFlickable = flick;
            scrollRestoreReset.restart();
            Qt.callLater(function() {
                if (!displayTabRoot.pendingFlickable) return;
                let maxY = Math.max(0, displayTabRoot.pendingFlickable.contentHeight - displayTabRoot.pendingFlickable.height);
                displayTabRoot.pendingFlickable.contentY = Math.min(displayTabRoot.pendingScrollY, maxY);
            });
        }
        Qt.callLater(function() { displayTabRoot.animateCards = animate; });
    }

    property string pendingMonName: ""
    property real pendingMonTemp: 50

    property real pendingScrollY: -1
    property var pendingFlickable: null

    Timer {
        id: scrollRestoreReset
        interval: 400
        repeat: false
        onTriggered: {
            displayTabRoot.pendingScrollY = -1;
            displayTabRoot.pendingFlickable = null;
        }
    }

    property string pendingMonScaleName: ""
    property real pendingMonScaleVal: 1.0

    readonly property string detectedCity: {
        if (typeof Location !== "undefined" && Location.city && Location.city !== "Unknown") {
            return Location.city;
        }
        let genSet = Config.getSetting("general", {});
        if (genSet && genSet.location && genSet.location.city && genSet.location.city !== "Unknown") {
            return genSet.location.city;
        }
        return "";
    }

    readonly property real detectedLat: {
        if (typeof Location !== "undefined" && Location.latitude !== undefined && Location.latitude !== 0) {
            return Location.latitude;
        }
        let genSet = Config.getSetting("general", {});
        if (genSet && genSet.location && genSet.location.latitude !== undefined) {
            return Number(genSet.location.latitude);
        }
        return 0;
    }

    readonly property real detectedLon: {
        if (typeof Location !== "undefined" && Location.longitude !== undefined && Location.longitude !== 0) {
            return Location.longitude;
        }
        let genSet = Config.getSetting("general", {});
        if (genSet && genSet.location && genSet.location.longitude !== undefined) {
            return Number(genSet.location.longitude);
        }
        return 0;
    }

    readonly property bool is24Hour: {
        if (typeof DateTime !== "undefined") {
            if (typeof DateTime.is24Hour === "boolean") return DateTime.is24Hour;
            if (typeof DateTime.use24Hour === "boolean") return DateTime.use24Hour;
            if (typeof DateTime.clock24 === "boolean") return DateTime.clock24;
            if (typeof DateTime.clock24h === "boolean") return DateTime.clock24h;
            if (DateTime.timeOnly && typeof DateTime.timeOnly === "string") {
                return !/am|pm/i.test(DateTime.timeOnly);
            }
            if (DateTime.time && typeof DateTime.time === "string") {
                return !/am|pm/i.test(DateTime.time);
            }
        }
        let dtSet = Config.getSetting("datetime", {});
        if (typeof dtSet.clock24 === "boolean") return dtSet.clock24;
        if (typeof dtSet.clock24h === "boolean") return dtSet.clock24h;
        if (typeof dtSet.use24Hour === "boolean") return dtSet.use24Hour;
        if (typeof dtSet.is24Hour === "boolean") return dtSet.is24Hour;
        let genSet = Config.getSetting("general", {});
        if (typeof genSet.clock24 === "boolean") return genSet.clock24;
        if (typeof genSet.clock24h === "boolean") return genSet.clock24h;
        if (typeof genSet.use24Hour === "boolean") return genSet.use24Hour;
        if (typeof genSet.is24Hour === "boolean") return genSet.is24Hour;
        return true;
    }

    function formatTime(date) {
        if (!date || isNaN(date.getTime())) return "";
        let hours = date.getHours();
        let minutes = date.getMinutes();
        let minStr = minutes < 10 ? "0" + minutes : minutes.toString();
        if (displayTabRoot.is24Hour) {
            let hrStr = hours < 10 ? "0" + hours : hours.toString();
            return hrStr + ":" + minStr;
        } else {
            let ampm = hours >= 12 ? "PM" : "AM";
            let h12 = hours % 12;
            if (h12 === 0) h12 = 12;
            return h12 + ":" + minStr + " " + ampm;
        }
    }

    function calculateSunTimes(lat, lon, date) {
        if (!date) date = new Date();
        let latNum = Number(lat) || 0;
        let lonNum = Number(lon) || 0;

        if (latNum === 0 && lonNum === 0) {
            let sr = new Date(date.getFullYear(), date.getMonth(), date.getDate(), 6, 0, 0);
            let ss = new Date(date.getFullYear(), date.getMonth(), date.getDate(), 19, 0, 0);
            return { sunrise: sr, sunset: ss };
        }

        let rad = Math.PI / 180.0;
        let deg = 180.0 / Math.PI;

        let year = date.getFullYear();
        let month = date.getMonth();
        let day = date.getDate();

        let noonUtc = Date.UTC(year, month, day, 12, 0, 0);
        let d = (noonUtc - 946728000000) / 86400000;

        let M = (357.529 + 0.98560028 * d) % 360;
        if (M < 0) M += 360;

        let L = (280.459 + 0.98564736 * d) % 360;
        if (L < 0) L += 360;

        let lambda = (L + 1.915 * Math.sin(M * rad) + 0.020 * Math.sin(2 * M * rad)) % 360;
        if (lambda < 0) lambda += 360;

        let eps = 23.439 - 0.00000036 * d;

        let sinDec = Math.sin(eps * rad) * Math.sin(lambda * rad);
        let cosDec = Math.sqrt(Math.max(0, 1 - sinDec * sinDec));

        let alt0 = -0.833 * rad;
        let latRad = latNum * rad;

        let cosH = (Math.sin(alt0) - Math.sin(latRad) * sinDec) / (Math.cos(latRad) * cosDec);
        if (cosH > 1 || cosH < -1) {
            return null;
        }

        let H0 = Math.acos(cosH) * deg;

        let RA = Math.atan2(Math.cos(eps * rad) * Math.sin(lambda * rad), Math.cos(lambda * rad)) * deg;
        RA = (RA % 360 + 360) % 360;

        let GMST = (280.46061837 + 360.98564736629 * d) % 360;
        if (GMST < 0) GMST += 360;

        let noonDiff = (RA - GMST - lonNum) % 360;
        if (noonDiff > 180) noonDiff -= 360;
        if (noonDiff < -180) noonDiff += 360;

        let solarNoonUtcHours = 12.0 + (noonDiff / 15.0);

        let sunriseUtcHours = solarNoonUtcHours - (H0 / 15.0);
        let sunsetUtcHours = solarNoonUtcHours + (H0 / 15.0);

        let sunriseDate = new Date(Date.UTC(year, month, day, 0, 0, 0) + Math.round(sunriseUtcHours * 3600 * 1000));
        let sunsetDate = new Date(Date.UTC(year, month, day, 0, 0, 0) + Math.round(sunsetUtcHours * 3600 * 1000));

        return { sunrise: sunriseDate, sunset: sunsetDate };
    }

    readonly property string scheduleDescription: {
        let city = displayTabRoot.detectedCity;
        let lat = displayTabRoot.detectedLat;
        let lon = displayTabRoot.detectedLon;
        let sun = displayTabRoot.calculateSunTimes(lat, lon, new Date());
        let timeRange = "";
        if (sun && sun.sunrise && sun.sunset) {
            timeRange = displayTabRoot.formatTime(sun.sunrise) + " - " + displayTabRoot.formatTime(sun.sunset);
        }
        let place = city ? city : "location";
        let target = timeRange !== "" ? (place + " (" + timeRange + ")") : place;
        return target;
    }

    function refreshDisplaySettings() {
        displayTabRoot.displaySettings = JSON.parse(JSON.stringify(Config.getSetting("display", displayTabRoot.defaultDisplaySettings)));
    }

    function monitorNumberFor(name) {
        if (!name) return 0;
        let list = displayTabRoot.sortedMonitors;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].name === String(name)) return i + 1;
        }
        return 0;
    }

    function setPrimaryMonitor(name) {
        if (!name) return;
        let current = Config.getSetting("display", displayTabRoot.defaultDisplaySettings);
        current.primary = String(name);
        Config.setSetting("display", current);
        displayTabRoot.displaySettings = JSON.parse(JSON.stringify(current));

        let map = ({});
        let n = 1;
        map[String(name)] = n++;
        let names = displayTabRoot.orderedMonitorNames();
        for (let i = 0; i < names.length; i++) {
            if (names[i] === String(name)) continue;
            map[names[i]] = n++;
        }
        if (typeof DisplayIdentify !== "undefined") DisplayIdentify.show(map, 4000);
    }

    function identifyMonitors() {
        let map = ({});
        let list = displayTabRoot.sortedMonitors;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].name) map[list[i].name] = i + 1;
        }
        if (typeof DisplayIdentify !== "undefined") DisplayIdentify.show(map, 4000);
    }

    function validScalesForResolution(width, height) {
        if (!width || !height) return [1.0];

        let commonScales = [
            0.5, 0.6, 0.667, 0.75, 0.8, 0.9, 1.0, 1.1, 1.2, 1.25,
            1.333, 1.4, 1.5, 1.6, 1.667, 1.75, 1.8, 1.9, 2.0,
            2.25, 2.5, 2.667, 2.75, 3.0
        ];

        let candidates = [];
        let seen = {};

        function tryAddScale(s, requireInteger) {
            let sRounded = Math.round(s * 1000) / 1000;
            let key = sRounded.toFixed(3);
            if (seen[key]) return;

            if (requireInteger) {
                let lw = width / sRounded;
                let lh = height / sRounded;
                let epsilon = 0.001;
                if (Math.abs(lw - Math.round(lw)) >= epsilon || Math.abs(lh - Math.round(lh)) >= epsilon) {
                    return;
                }
            }

            seen[key] = true;
            candidates.push(sRounded);
        }

        for (let s = 0.50; s <= 3.00; s += 0.05) {
            tryAddScale(Math.round(s * 100) / 100, true);
        }

        for (let i = 0; i < commonScales.length; i++) {
            tryAddScale(commonScales[i], true);
        }

        candidates.sort((a, b) => a - b);
        return candidates.length > 0 ? candidates : [1.0];
    }

    function nearestValidScaleFromList(validList, target) {
        if (!validList || validList.length === 0) return 1.0;
        let best = validList[0];
        let bestDiff = Math.abs(validList[0] - target);
        for (let i = 1; i < validList.length; i++) {
            let diff = Math.abs(validList[i] - target);
            if (diff < bestDiff) {
                best = validList[i];
                bestDiff = diff;
            }
        }
        return best;
    }

    Process {
        id: monitorDetector
        running: false
        command: ["bash", "-c", Compositor.outputQueryCommand()]
        stdout: StdioCollector {
            onStreamFinished: {
                let out = this.text;
                if (!out) return;
                let mList = [];
                try {
                    let data = JSON.parse(out.trim());
                    if (displayTabRoot.compositor === "niri") {
                        let keys = Object.keys(data);
                        for (let i = 0; i < keys.length; i++) {
                            let k = keys[i];
                            let item = data[k];
                            let modeIdx = (item.current_mode !== undefined && item.current_mode !== null) ? item.current_mode : 0;
                            let modes = item.modes || [];
                            let m = modes[modeIdx] || modes[0] || {};
                            let w = m.width || 0;
                            let h = m.height || 0;
                            let rr = m.refresh_rate ? Math.round(m.refresh_rate / 1000) : 60;
                            let sc = item.scale !== undefined ? item.scale : 1.0;
                            let isOff = item.active === false || item.is_active === false || (modes.length > 0 && (item.current_mode === null || item.current_mode === undefined));
                            let logical = item.logical || null;
                            let logicalW = logical && logical.width !== undefined ? logical.width : (sc > 0 ? Math.round(w / sc) : w);
                            let logicalH = logical && logical.height !== undefined ? logical.height : (sc > 0 ? Math.round(h / sc) : h);
                            mList.push({
                                name: k,
                                dimensions: w + "x" + h,
                                framerate: rr.toString(),
                                scale: sc,
                                active: !isOff,
                                x: logical && logical.x !== undefined ? logical.x : undefined,
                                y: logical && logical.y !== undefined ? logical.y : undefined,
                                logicalWidth: logicalW,
                                logicalHeight: logicalH
                            });
                        }
                    } else if (displayTabRoot.compositor === "mango") {
                        if (Array.isArray(data)) {
                            for (let i = 0; i < data.length; i++) {
                                let item = data[i];
                                let sc = item.scale !== undefined ? item.scale : 1.0;
                                let w = item.width || 0;
                                let h = item.height || 0;
                                mList.push({
                                    name: item.name || "",
                                    dimensions: w + "x" + h,
                                    framerate: "60",
                                    scale: sc,
                                    active: item.active !== false,
                                    x: item.x !== undefined ? item.x : undefined,
                                    y: item.y !== undefined ? item.y : undefined,
                                    logicalWidth: sc > 0 ? Math.round(w / sc) : w,
                                    logicalHeight: sc > 0 ? Math.round(h / sc) : h
                                });
                            }
                        }
                    } else if (displayTabRoot.compositor === "umbriel") {
                        if (Array.isArray(data)) {
                            for (let i = 0; i < data.length; i++) {
                                let item = data[i];
                                let modes = item.modes || [];
                                let cm = modes.find(m => m.current) || {};
                                let rr = cm.refresh_mhz ? Math.round(cm.refresh_mhz / 1000) : 60;
                                let sc = item.scale !== undefined ? item.scale : 1.0;
                                let pos = item.position !== undefined ? item.position : item.pos;
                                let posX = Array.isArray(pos) ? Number(pos[0]) : (pos && pos.x !== undefined ? Number(pos.x) : undefined);
                                let posY = Array.isArray(pos) ? Number(pos[1]) : (pos && pos.y !== undefined ? Number(pos.y) : undefined);
                                let ls = item.logical_size !== undefined ? item.logical_size : item.logicalSize;
                                let lw = Array.isArray(ls) ? Number(ls[0]) : (ls && ls.width !== undefined ? Number(ls.width) : undefined);
                                let lh = Array.isArray(ls) ? Number(ls[1]) : (ls && ls.height !== undefined ? Number(ls.height) : undefined);
                                if (lw === undefined || !isFinite(lw) || lw <= 0) lw = sc > 0 ? Math.round((cm.width || 0) / sc) : (cm.width || 0);
                                if (lh === undefined || !isFinite(lh) || lh <= 0) lh = sc > 0 ? Math.round((cm.height || 0) / sc) : (cm.height || 0);
                                mList.push({
                                    name: item.name || "",
                                    dimensions: (cm.width || 0) + "x" + (cm.height || 0),
                                    framerate: rr.toString(),
                                    scale: sc,
                                    active: item.enabled !== false,
                                    x: posX,
                                    y: posY,
                                    logicalWidth: lw,
                                    logicalHeight: lh
                                });
                            }
                        }
                    } else if (displayTabRoot.compositor === "sway") {
                        if (Array.isArray(data)) {
                            for (let i = 0; i < data.length; i++) {
                                let item = data[i];
                                let name = item.name || "";
                                let cm = item.current_mode || {};
                                let w = cm.width || item.rect?.width || 0;
                                let h = cm.height || item.rect?.height || 0;
                                let rr = cm.refresh ? Math.round(cm.refresh / 1000) : 60;
                                let sc = item.scale !== undefined ? item.scale : 1.0;
                                let isOff = item.active === false;
                                let rect = item.rect || {};
                                mList.push({
                                    name: name,
                                    dimensions: w + "x" + h,
                                    framerate: rr.toString(),
                                    scale: sc,
                                    active: !isOff,
                                    x: rect.x !== undefined ? rect.x : undefined,
                                    y: rect.y !== undefined ? rect.y : undefined,
                                    logicalWidth: rect.width !== undefined ? rect.width : (sc > 0 ? Math.round(w / sc) : w),
                                    logicalHeight: rect.height !== undefined ? rect.height : (sc > 0 ? Math.round(h / sc) : h)
                                });
                            }
                        }
                    } else if (displayTabRoot.compositor === "hyprland") {
                        if (Array.isArray(data)) {
                            for (let i = 0; i < data.length; i++) {
                                let item = data[i];
                                let name = item.name || "";
                                let rr = item.refreshRate ? Math.round(item.refreshRate) : 60;
                                let sc = item.scale !== undefined ? item.scale : 1.0;
                                let isOff = item.disabled === true;
                                let physicalW = item.width || 0;
                                let physicalH = item.height || 0;
                                let transform = item.transform !== undefined ? Number(item.transform) : 0;
                                let rotated = transform === 1 || transform === 3 || transform === 5 || transform === 7;
                                let logicalW = sc > 0 ? Math.round((rotated ? physicalH : physicalW) / sc) : (rotated ? physicalH : physicalW);
                                let logicalH = sc > 0 ? Math.round((rotated ? physicalW : physicalH) / sc) : (rotated ? physicalW : physicalH);
                                mList.push({
                                    name: name,
                                    dimensions: physicalW + "x" + physicalH,
                                    framerate: rr.toString(),
                                    scale: sc,
                                    active: !isOff,
                                    x: item.x !== undefined ? item.x : undefined,
                                    y: item.y !== undefined ? item.y : undefined,
                                    logicalWidth: logicalW,
                                    logicalHeight: logicalH,
                                    focused: item.focused === true
                                });
                            }
                        }
                    }
                } catch (e) {
                }
                if (mList.length > 0) {
                    if (JSON.stringify(mList) !== JSON.stringify(displayTabRoot.monitorsList)) {
                        displayTabRoot.monitorsList = mList;
                        DisplayCache.monitors = mList;
                    }
                    displayTabRoot.refreshDisplaySettings();
                    Qt.callLater(function() { displayTabRoot.animateCards = true; });
                }
            }
        }
    }

    function reloadMonitors() {
        if (monitorDetector.running) return;
        monitorDetector.running = true;
    }

    function updateMonitorSetting(monName, key, value) {
        if (!monName) return;
        if (key === "enabled") {
            Gamma.setEnabled(monName, value);
            displayTabRoot.refreshDisplaySettings();
            return;
        }
        if (key === "auto") {
            Gamma.setAuto(monName, value);
            displayTabRoot.refreshDisplaySettings();
            return;
        }
        if (key === "temperature") {
            Gamma.setTemperature(monName, value);
            displayTabRoot.refreshDisplaySettings();
            return;
        }

        let current = Config.getSetting("display", defaultDisplaySettings);
        if (!current.monitors) current.monitors = {};
        if (!current.monitors[monName]) current.monitors[monName] = {};

        current.monitors[monName][key] = value;
        Config.setSetting("display", current);
        displayTabRoot.displaySettings = JSON.parse(JSON.stringify(current));
    }

    function monitorByName(name) {
        for (let i = 0; i < displayTabRoot.monitorsList.length; i++) {
            let m = displayTabRoot.monitorsList[i];
            if (m && m.name === name) return m;
        }
        return null;
    }

    function monitorLogicalSize(mon) {
        if (!mon) return { w: 0, h: 0 };
        let w = Number(mon.logicalWidth);
        let h = Number(mon.logicalHeight);
        if (isFinite(w) && w > 0 && isFinite(h) && h > 0) return { w: w, h: h };
        let dims = String(mon.dimensions || "").split("x");
        let pw = Number(dims[0]);
        let ph = Number(dims[1]);
        let sc = Number(mon.scale);
        if (!isFinite(sc) || sc <= 0) sc = 1;
        return {
            w: isFinite(pw) && pw > 0 ? Math.round(pw / sc) : 0,
            h: isFinite(ph) && ph > 0 ? Math.round(ph / sc) : 0
        };
    }

    function rectsOverlap(a, b) {
        let ow = Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x);
        let oh = Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y);
        return ow > 0.5 && oh > 0.5;
    }

    // Resolves overlapping rectangles before sending them to the compositor.
    // The primary display keeps its position and any monitor that collides
    // with an already placed one moves to the right of the whole group, so a
    // valid layout is always sent even if the source positions were stale.
    function sanitizeLayout(entries) {
        if (!entries || entries.length === 0) return [];
        let primary = displayTabRoot.primaryMonitor;
        let ordered = [];
        for (let i = 0; i < entries.length; i++) {
            if (entries[i] && entries[i].name === primary) ordered.push(entries[i]);
        }
        for (let i = 0; i < entries.length; i++) {
            let e = entries[i];
            if (e && e.name !== primary) ordered.push(e);
        }

        let baseY = 0;
        for (let i = 0; i < ordered.length; i++) {
            if (ordered[i].name === primary) baseY = Math.round(Number(ordered[i].y));
        }
        if (!isFinite(baseY)) baseY = 0;

        let placed = [];
        let resolved = [];
        let maxRight = -Infinity;

        for (let i = 0; i < ordered.length; i++) {
            let e = ordered[i];
            let mon = displayTabRoot.monitorByName(e.name);
            let size = displayTabRoot.monitorLogicalSize(mon);
            let w = Number(e.w);
            let h = Number(e.h);
            if (!isFinite(w) || w <= 0) w = size.w;
            if (!isFinite(h) || h <= 0) h = size.h;
            if (!isFinite(w) || w <= 0) w = 1;
            if (!isFinite(h) || h <= 0) h = 1;

            let px = Math.round(Number(e.x));
            let py = Math.round(Number(e.y));
            if (!isFinite(px)) px = 0;
            if (!isFinite(py)) py = 0;

            let rect = { x: px, y: py, w: w, h: h, moved: false };
            for (let j = 0; j < placed.length; j++) {
                if (displayTabRoot.rectsOverlap(rect, placed[j])) {
                    rect.moved = true;
                    break;
                }
            }

            if (rect.moved) {
                if (!isFinite(maxRight)) maxRight = 0;
                rect.x = Math.round(maxRight);
                rect.y = Math.round(baseY);
                let guard = 0;
                while (guard < 200) {
                    let conflict = false;
                    for (let j = 0; j < placed.length; j++) {
                        if (displayTabRoot.rectsOverlap(rect, placed[j])) { conflict = true; break; }
                    }
                    if (!conflict) break;
                    maxRight = Math.max(maxRight, rect.x + w);
                    rect.x = Math.round(maxRight);
                    guard++;
                }
            }

            placed.push(rect);
            resolved.push({ name: e.name, x: rect.x, y: rect.y, w: w, h: h, moved: rect.moved });
            if (!isFinite(maxRight) || rect.x + w > maxRight) maxRight = rect.x + w;
        }

        let out = [];
        for (let i = 0; i < entries.length; i++) {
            let e = entries[i];
            if (!e) continue;
            for (let j = 0; j < resolved.length; j++) {
                if (resolved[j].name === e.name) {
                    out.push({ name: resolved[j].name, x: resolved[j].x, y: resolved[j].y, moved: resolved[j].moved });
                    break;
                }
            }
        }
        return out;
    }

    function applyMonitorPower(monName, enabled) {
        if (!monName) return;
        let mon = displayTabRoot.monitorByName(monName);
        let modeStr = mon && mon.dimensions ? (mon.dimensions + "@" + mon.framerate) : "preferred";
        let scaleVal = mon ? mon.scale : 1.0;
        let posX = mon ? mon.x : undefined;
        let posY = mon ? mon.y : undefined;

        if (enabled && mon && posX !== undefined && posY !== undefined) {
            let size = displayTabRoot.monitorLogicalSize(mon);
            let positions = [];
            for (let i = 0; i < displayTabRoot.arrangementMonitors.length; i++) {
                let m = displayTabRoot.arrangementMonitors[i];
                if (m.name === monName) continue;
                positions.push({ name: m.name, x: Number(m.x), y: Number(m.y) });
            }
            positions.push({ name: monName, x: Number(posX), y: Number(posY), w: size.w, h: size.h });
            let safe = displayTabRoot.sanitizeLayout(positions);
            for (let i = 0; i < safe.length; i++) {
                if (safe[i].name === monName) { posX = safe[i].x; posY = safe[i].y; break; }
            }
        }

        let cmd = Compositor.outputEnableCommand(monName, enabled, modeStr, scaleVal, posX, posY);
        if (cmd !== "") {
            Quickshell.execDetached(["bash", "-c", cmd]);
        }
    }

    function applyMonitorScale(monName, scaleVal) {
        if (!monName || !scaleVal) return;
        let mon = displayTabRoot.monitorByName(monName);
        if (!mon) return;

        let sc = Number(scaleVal);
        if (!isFinite(sc) || sc <= 0) return;

        let modeStr = mon.dimensions ? (mon.dimensions + "@" + mon.framerate) : "preferred";
        let size = displayTabRoot.monitorLogicalSize(mon);
        let dims = String(mon.dimensions || "").split("x");
        let pw = Number(dims[0]);
        let ph = Number(dims[1]);
        let nw = isFinite(pw) && pw > 0 ? Math.max(1, Math.round(pw / sc)) : size.w;
        let nh = isFinite(ph) && ph > 0 ? Math.max(1, Math.round(ph / sc)) : size.h;

        let positions = [];
        for (let i = 0; i < displayTabRoot.arrangementMonitors.length; i++) {
            let m = displayTabRoot.arrangementMonitors[i];
            if (m.name === monName) {
                positions.push({ name: m.name, x: Number(m.x), y: Number(m.y), w: nw, h: nh });
            } else {
                positions.push({ name: m.name, x: Number(m.x), y: Number(m.y) });
            }
        }

        if (positions.length === 0) {
            let cmd = Compositor.outputScaleCommand(monName, sc, modeStr, mon.x, mon.y);
            if (cmd !== "") Quickshell.execDetached(["bash", "-c", cmd]);
            return;
        }

        // On Hyprland the new scale has to travel inside the position batch,
        // otherwise the scale and the position would be applied separately.
        let targetListed = false;
        for (let i = 0; i < positions.length; i++) {
            if (positions[i].name === monName) targetListed = true;
        }
        if (!targetListed && isFinite(Number(mon.x)) && isFinite(Number(mon.y))) {
            positions.push({ name: monName, x: Number(mon.x), y: Number(mon.y), w: nw, h: nh });
        }

        let safe = displayTabRoot.sanitizeLayout(positions);
        let entries = [];
        let targetIncluded = false;
        for (let i = 0; i < safe.length; i++) {
            let p = safe[i];
            let m = displayTabRoot.monitorByName(p.name);
            if (!m || m.active === false) continue;
            let moved = Math.round(Number(m.x)) !== p.x || Math.round(Number(m.y)) !== p.y;
            if (p.name !== monName && !moved) continue;
            if (p.name === monName) targetIncluded = true;
            let mMode = m.dimensions ? (m.dimensions + "@" + m.framerate) : "preferred";
            entries.push({ name: p.name, x: p.x, y: p.y, mode: mMode, scale: p.name === monName ? sc : m.scale });
        }

        // Other compositors set scale and position with separate commands, so
        // the scale command is prepended to the batch.
        let cmds = [];
        if (Compositor.name !== "hyprland" || !targetIncluded) {
            let scaleCmd = Compositor.outputScaleCommand(monName, sc, modeStr, mon.x, mon.y);
            if (scaleCmd !== "") cmds.push(scaleCmd);
        }
        let cmd = Compositor.outputPositionsCommand(entries);
        if (cmd !== "") cmds.push(cmd);
        if (cmds.length > 0) {
            Quickshell.execDetached(["bash", "-c", cmds.join("\n")]);
        }
        displayTabRoot.saveMonitorPositions(safe);
        arrangementReloadTimer.restart();
    }

    function saveMonitorPositions(positions) {
        if (!positions || positions.length === 0) return;
        let current = Config.getSetting("display", displayTabRoot.defaultDisplaySettings);
        if (!current.monitors) current.monitors = {};
        for (let i = 0; i < positions.length; i++) {
            let p = positions[i];
            if (!p || !p.name) continue;
            if (!current.monitors[p.name]) current.monitors[p.name] = {};
            current.monitors[p.name].x = p.x;
            current.monitors[p.name].y = p.y;
        }
        Config.setSetting("display", current);
        displayTabRoot.displaySettings = JSON.parse(JSON.stringify(current));
    }

    function applyMonitorArrangement(positions) {
        if (!positions || positions.length === 0) return [];
        let safe = displayTabRoot.sanitizeLayout(positions);
        let entries = [];
        for (let i = 0; i < safe.length; i++) {
            let p = safe[i];
            if (!p || !p.name) continue;
            let mon = displayTabRoot.monitorByName(p.name);
            if (!mon || mon.active === false) continue;
            let modeStr = mon.dimensions ? (mon.dimensions + "@" + mon.framerate) : "preferred";
            entries.push({ name: p.name, x: p.x, y: p.y, mode: modeStr, scale: mon.scale });
        }
        if (entries.length > 0) {
            let cmd = Compositor.outputPositionsCommand(entries);
            if (cmd !== "") Quickshell.execDetached(["bash", "-c", cmd]);
        }
        displayTabRoot.saveMonitorPositions(safe);
        arrangementReloadTimer.restart();
        return safe;
    }

    function updateMonitorSettingDebounced(monName, tempVal) {
        pendingMonName = monName;
        pendingMonTemp = tempVal;
        tempDebounceTimer.restart();
    }

    function flushMonitorSetting(monName) {
        tempDebounceTimer.stop();
        if (pendingMonName === monName) {
            let name = pendingMonName;
            let val = pendingMonTemp;
            pendingMonName = "";
            Gamma.setTemperature(name, val);
            displayTabRoot.refreshDisplaySettings();
        }
    }

    Timer {
        id: tempDebounceTimer
        interval: 100
        repeat: false
        onTriggered: {
            if (displayTabRoot.pendingMonName !== "") {
                let name = displayTabRoot.pendingMonName;
                let val = displayTabRoot.pendingMonTemp;
                displayTabRoot.pendingMonName = "";
                Gamma.setTemperature(name, val);
                displayTabRoot.refreshDisplaySettings();
            }
        }
    }

    property alias scaleDebounceTimer: scaleDebounceTimer

    Timer {
        id: scaleDebounceTimer
        interval: 1000
        repeat: false
        onTriggered: {
            if (displayTabRoot.pendingMonScaleName !== "") {
                displayTabRoot.applyMonitorScale(displayTabRoot.pendingMonScaleName, displayTabRoot.pendingMonScaleVal);
                displayTabRoot.updateMonitorSetting(displayTabRoot.pendingMonScaleName, "scale", displayTabRoot.pendingMonScaleVal);
                displayTabRoot.pendingMonScaleName = "";
            }
        }
    }

    Timer {
        id: reloadMonitorsDebounceTimer
        interval: 220
        repeat: false
        onTriggered: displayTabRoot.reloadMonitors()
    }

    Timer {
        id: arrangementReloadTimer
        interval: 650
        repeat: false
        onTriggered: displayTabRoot.reloadMonitors()
    }

    Component.onCompleted: {
        displayTabRoot.refreshDisplaySettings();
        if (DisplayCache.monitors.length > 0) {
            Qt.callLater(function() { displayTabRoot.animateCards = true; });
        }
        if (visible) {
            displayTabRoot.reloadMonitors();
        }
    }

    onVisibleChanged: {
        if (visible) {
            displayTabRoot.refreshDisplaySettings();
            displayTabRoot.reloadMonitors();
        } else {
            reloadMonitorsDebounceTimer.stop();
        }
    }

    Connections {
        target: rootObj
        function onVisibleChanged() {
            if (rootObj && rootObj.visible && displayTabRoot.visible) {
                displayTabRoot.refreshDisplaySettings();
                displayTabRoot.reloadMonitors();
            }
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            displayTabRoot.refreshDisplaySettings();
            reloadMonitorsDebounceTimer.restart();
        }
    }

    Connections {
        target: Config
        function onSettingsLoaded() {
            displayTabRoot.refreshDisplaySettings();
        }
    }

    Connections {
        target: typeof Location !== "undefined" ? Location : null
        function onLocationUpdated() {
            displayTabRoot.refreshDisplaySettings();
        }
    }

    Connections {
        target: typeof Gamma !== "undefined" ? Gamma : null
        ignoreUnknownSignals: true
        function onSettingsChanged() {
            displayTabRoot.refreshDisplaySettings();
        }
    }
}
