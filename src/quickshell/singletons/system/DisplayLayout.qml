pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Item {
    id: root

    property bool started: false
    property var knownNames: []
    property bool queryPending: false
    property int retries: 0
    property int configWaits: 0

    readonly property var defaultDisplaySettings: ({ "monitors": {} })

    function ensureStarted() {
        if (root.started) return;
        root.started = true;
        root.knownNames = root.currentScreenNames();
        root.schedule(2500);
    }

    function schedule(delay) {
        refreshTimer.interval = delay;
        refreshTimer.restart();
    }

    function currentScreenNames() {
        let out = [];
        try {
            let screens = Quickshell.screens;
            for (let i = 0; i < screens.length; i++) {
                let s = screens[i];
                if (s && s.name) out.push(String(s.name));
            }
        } catch (e) {}
        return out;
    }

    function refreshLayout() {
        if (!Compositor.supportsOutputPosition) return;
        if (!Config.dataReady) {
            if (root.configWaits < 40) {
                root.configWaits++;
                root.schedule(300);
            }
            return;
        }
        root.configWaits = 0;
        if (query.running) {
            root.queryPending = true;
            return;
        }
        root.retries = 0;
        query.running = true;
    }

    function monitorModeString(monitor) {
        if (!monitor || !monitor.dimensions) return "preferred";
        let rr = monitor.framerate ? Math.round(Number(monitor.framerate)) : 0;
        return rr > 0 ? (monitor.dimensions + "@" + rr) : String(monitor.dimensions);
    }

    function parseMonitors(data) {
        let list = [];
        if (!data) return list;
        let comp = Compositor.name;

        if (comp === "niri") {
            let keys = Object.keys(data);
            for (let i = 0; i < keys.length; i++) {
                let name = keys[i];
                let item = data[name];
                if (!item) continue;
                let modes = item.modes || [];
                let modeIdx = (item.current_mode !== undefined && item.current_mode !== null) ? item.current_mode : 0;
                let mode = modes[modeIdx] || modes[0] || {};
                let logical = item.logical || {};
                let scale = item.scale !== undefined ? Number(item.scale) : 1.0;
                let logicalW = logical.width !== undefined ? Number(logical.width) : (scale > 0 ? Math.round((mode.width || 0) / scale) : (mode.width || 0));
                let logicalH = logical.height !== undefined ? Number(logical.height) : (scale > 0 ? Math.round((mode.height || 0) / scale) : (mode.height || 0));
                list.push({
                    name: name,
                    active: item.active !== false && item.is_active !== false,
                    x: logical.x !== undefined ? Number(logical.x) : undefined,
                    y: logical.y !== undefined ? Number(logical.y) : undefined,
                    logicalWidth: logicalW,
                    logicalHeight: logicalH,
                    dimensions: (mode.width || 0) + "x" + (mode.height || 0),
                    framerate: mode.refresh_rate ? Math.round(mode.refresh_rate / 1000) : 60,
                    scale: scale
                });
            }
        } else if (comp === "sway") {
            if (!Array.isArray(data)) return list;
            for (let i = 0; i < data.length; i++) {
                let item = data[i];
                let mode = item.current_mode || {};
                let rect = item.rect || {};
                let scale = item.scale !== undefined ? Number(item.scale) : 1.0;
                list.push({
                    name: item.name || "",
                    active: item.active !== false,
                    x: rect.x !== undefined ? Number(rect.x) : undefined,
                    y: rect.y !== undefined ? Number(rect.y) : undefined,
                    logicalWidth: rect.width !== undefined ? Number(rect.width) : (scale > 0 ? Math.round((mode.width || 0) / scale) : (mode.width || 0)),
                    logicalHeight: rect.height !== undefined ? Number(rect.height) : (scale > 0 ? Math.round((mode.height || 0) / scale) : (mode.height || 0)),
                    dimensions: (mode.width || rect.width || 0) + "x" + (mode.height || rect.height || 0),
                    framerate: mode.refresh ? Math.round(mode.refresh / 1000) : 60,
                    scale: scale
                });
            }
        } else if (comp === "umbriel") {
            if (!Array.isArray(data)) return list;
            for (let i = 0; i < data.length; i++) {
                let item = data[i];
                let modes = item.modes || [];
                let mode = modes.find(m => m.current) || {};
                let pos = item.position !== undefined ? item.position : item.pos;
                let px = Array.isArray(pos) ? Number(pos[0]) : (pos && pos.x !== undefined ? Number(pos.x) : undefined);
                let py = Array.isArray(pos) ? Number(pos[1]) : (pos && pos.y !== undefined ? Number(pos.y) : undefined);
                let ls = item.logical_size !== undefined ? item.logical_size : item.logicalSize;
                let scale = item.scale !== undefined ? Number(item.scale) : 1.0;
                let lw = Array.isArray(ls) ? Number(ls[0]) : (ls && ls.width !== undefined ? Number(ls.width) : undefined);
                let lh = Array.isArray(ls) ? Number(ls[1]) : (ls && ls.height !== undefined ? Number(ls.height) : undefined);
                if (lw === undefined || !isFinite(lw) || lw <= 0) lw = scale > 0 ? Math.round((mode.width || 0) / scale) : (mode.width || 0);
                if (lh === undefined || !isFinite(lh) || lh <= 0) lh = scale > 0 ? Math.round((mode.height || 0) / scale) : (mode.height || 0);
                list.push({
                    name: item.name || "",
                    active: item.enabled !== false,
                    x: px,
                    y: py,
                    logicalWidth: lw,
                    logicalHeight: lh,
                    dimensions: (mode.width || 0) + "x" + (mode.height || 0),
                    framerate: mode.refresh_mhz ? Math.round(mode.refresh_mhz / 1000) : 60,
                    scale: scale
                });
            }
        } else if (comp === "hyprland") {
            if (!Array.isArray(data)) return list;
            for (let i = 0; i < data.length; i++) {
                let item = data[i];
                let scale = item.scale !== undefined ? Number(item.scale) : 1.0;
                let physicalW = item.width || 0;
                let physicalH = item.height || 0;
                let transform = item.transform !== undefined ? Number(item.transform) : 0;
                let rotated = transform === 1 || transform === 3 || transform === 5 || transform === 7;
                list.push({
                    name: item.name || "",
                    active: item.disabled !== true,
                    x: item.x !== undefined ? Number(item.x) : undefined,
                    y: item.y !== undefined ? Number(item.y) : undefined,
                    logicalWidth: scale > 0 ? Math.round((rotated ? physicalH : physicalW) / scale) : (rotated ? physicalH : physicalW),
                    logicalHeight: scale > 0 ? Math.round((rotated ? physicalW : physicalH) / scale) : (rotated ? physicalW : physicalH),
                    dimensions: physicalW + "x" + physicalH,
                    framerate: item.refreshRate ? Math.round(Number(item.refreshRate)) : 60,
                    scale: scale
                });
            }
        }

        return list;
    }

    function logicalSize(monitor) {
        if (!monitor) return { w: 0, h: 0 };
        let w = Number(monitor.logicalWidth);
        let h = Number(monitor.logicalHeight);
        if (isFinite(w) && w > 0 && isFinite(h) && h > 0) return { w: w, h: h };
        let dims = String(monitor.dimensions || "").split("x");
        let pw = Number(dims[0]);
        let ph = Number(dims[1]);
        let sc = Number(monitor.scale);
        if (!isFinite(sc) || sc <= 0) sc = 1;
        return {
            w: isFinite(pw) && pw > 0 ? Math.round(pw / sc) : 0,
            h: isFinite(ph) && ph > 0 ? Math.round(ph / sc) : 0
        };
    }

    function overlaps(a, b) {
        let ow = Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x);
        let oh = Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y);
        return ow > 0.5 && oh > 0.5;
    }

    // Saved positions may come from a different monitor set (old profiles,
    // swapped outputs, changed scales) and can overlap. Keep the primary where
    // it is and move any colliding display to the right of the group.
    function resolveOverlaps(plan, active) {
        let settings = Config.getSetting("display", root.defaultDisplaySettings);
        let primaryName = settings && settings.primary ? String(settings.primary) : "";
        let orderedNames = [];
        if (primaryName !== "") orderedNames.push(primaryName);
        for (let i = 0; i < active.length; i++) {
            if (active[i].name !== primaryName) orderedNames.push(active[i].name);
        }

        let baseY = 0;
        if (primaryName !== "" && plan[primaryName]) baseY = Math.round(Number(plan[primaryName].y));
        if (!isFinite(baseY)) baseY = 0;

        let placed = [];
        let maxRight = -Infinity;

        for (let i = 0; i < orderedNames.length; i++) {
            let name = orderedNames[i];
            if (!plan[name]) continue;
            let mon = null;
            for (let j = 0; j < active.length; j++) {
                if (active[j].name === name) { mon = active[j]; break; }
            }
            if (!mon) continue;

            let size = root.logicalSize(mon);
            let w = size.w > 0 ? size.w : 1;
            let h = size.h > 0 ? size.h : 1;
            let rect = { x: Math.round(Number(plan[name].x)), y: Math.round(Number(plan[name].y)), w: w, h: h };
            if (!isFinite(rect.x)) rect.x = 0;
            if (!isFinite(rect.y)) rect.y = 0;

            let conflict = false;
            for (let j = 0; j < placed.length; j++) {
                if (root.overlaps(rect, placed[j])) { conflict = true; break; }
            }
            if (conflict) {
                if (!isFinite(maxRight)) maxRight = 0;
                rect.x = Math.round(maxRight);
                rect.y = Math.round(baseY);
                let guard = 0;
                while (guard < 200) {
                    let still = false;
                    for (let j = 0; j < placed.length; j++) {
                        if (root.overlaps(rect, placed[j])) { still = true; break; }
                    }
                    if (!still) break;
                    maxRight = Math.max(maxRight, rect.x + w);
                    rect.x = Math.round(maxRight);
                    guard++;
                }
                plan[name] = { x: rect.x, y: rect.y };
            }

            placed.push(rect);
            if (!isFinite(maxRight) || rect.x + w > maxRight) maxRight = rect.x + w;
        }

        return plan;
    }

    function applySavedLayout(list) {
        let settings = Config.getSetting("display", root.defaultDisplaySettings);
        let saved = (settings && settings.monitors) ? settings.monitors : {};
        let active = [];

        for (let i = 0; i < list.length; i++) {
            let m = list[i];
            if (!m || !m.name || m.active === false) continue;
            if (!(Number(m.logicalWidth) > 0) || !(Number(m.logicalHeight) > 0)) continue;
            active.push(m);
        }
        if (active.length === 0) return;

        let hasSaved = false;
        for (let i = 0; i < active.length; i++) {
            let s = saved[active[i].name];
            if (s && isFinite(Number(s.x)) && isFinite(Number(s.y))) {
                hasSaved = true;
                break;
            }
        }
        if (!hasSaved) return;

        let plan = ({});
        let maxRight = 0;
        let newMonitors = [];

        for (let i = 0; i < active.length; i++) {
            let m = active[i];
            let s = saved[m.name];
            if (s && isFinite(Number(s.x)) && isFinite(Number(s.y))) {
                let px = Math.round(Number(s.x));
                let py = Math.round(Number(s.y));
                plan[m.name] = { x: px, y: py };
                maxRight = Math.max(maxRight, px + Number(m.logicalWidth));
            } else {
                newMonitors.push(m);
            }
        }

        newMonitors.sort(function(a, b) {
            let ax = isFinite(Number(a.x)) ? Number(a.x) : 1e15;
            let bx = isFinite(Number(b.x)) ? Number(b.x) : 1e15;
            if (ax !== bx) return ax - bx;
            return a.name < b.name ? -1 : (a.name > b.name ? 1 : 0);
        });

        for (let i = 0; i < newMonitors.length; i++) {
            let m = newMonitors[i];
            plan[m.name] = { x: Math.round(maxRight), y: 0 };
            maxRight += Number(m.logicalWidth);
        }

        plan = root.resolveOverlaps(plan, active);

        let minX = Infinity;
        let minY = Infinity;
        for (let i = 0; i < active.length; i++) {
            let p = plan[active[i].name];
            if (!p) continue;
            minX = Math.min(minX, p.x);
            minY = Math.min(minY, p.y);
        }
        if (!isFinite(minX)) minX = 0;
        if (!isFinite(minY)) minY = 0;

        let entries = [];
        let updated = Config.getSetting("display", root.defaultDisplaySettings);
        if (!updated.monitors) updated.monitors = {};
        let saveChanged = false;

        for (let i = 0; i < active.length; i++) {
            let m = active[i];
            let p = plan[m.name];
            if (!p) continue;
            let runtimeX = Math.round(p.x - minX);
            let runtimeY = Math.round(p.y - minY);
            let curX = Number(m.x);
            let curY = Number(m.y);
            if (!isFinite(curX) || !isFinite(curY) || Math.abs(curX - runtimeX) > 0.5 || Math.abs(curY - runtimeY) > 0.5) {
                entries.push({ name: m.name, x: runtimeX, y: runtimeY, mode: root.monitorModeString(m), scale: m.scale });
            }

            let entry = updated.monitors[m.name];
            if (!entry) {
                updated.monitors[m.name] = {};
                entry = updated.monitors[m.name];
            }
            if (Number(entry.x) !== p.x || Number(entry.y) !== p.y) {
                entry.x = p.x;
                entry.y = p.y;
                saveChanged = true;
            }
        }

        let cmd = Compositor.outputPositionsCommand(entries);
        if (cmd !== "") {
            Quickshell.execDetached(["bash", "-c", cmd]);
        }
        if (saveChanged) {
            Config.setSetting("display", updated);
        }
    }

    Timer {
        id: refreshTimer
        interval: 2500
        repeat: false
        onTriggered: root.refreshLayout()
    }

    Process {
        id: query
        running: false
        command: ["bash", "-c", Compositor.outputQueryCommand()]
        stdout: StdioCollector {
            onStreamFinished: {
                let out = this.text || "";
                let list = [];
                try {
                    list = root.parseMonitors(JSON.parse(out.trim()));
                } catch (e) {}

                if (list.length === 0) {
                    if (root.retries < 6) {
                        root.retries++;
                        root.schedule(1000);
                    }
                } else {
                    root.retries = 0;
                    root.applySavedLayout(list);
                }

                if (root.queryPending) {
                    root.queryPending = false;
                    root.schedule(300);
                }
            }
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            let names = root.currentScreenNames();
            let oldKey = JSON.stringify(root.knownNames.slice().sort());
            let newKey = JSON.stringify(names.slice().sort());
            root.knownNames = names;
            if (root.started && oldKey !== newKey) root.schedule(1200);
        }
    }

    Component.onCompleted: root.ensureStarted()
}
