import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../reusables"
import "../calendar"
import "../singletons/widgetcontrols"
import "../"

PopoutMenuWindow {
    id: popup

    screen: PrayerController.screen
    WlrLayershell.namespace: "prayer"
    WlrLayershell.layer: WlrLayer.Overlay
    focusable: false

    menuOpen: PrayerController.isVisible
    anchorX: PrayerController.targetX
    anchorY: PrayerController.targetY
    menuX: Math.round(clampedX)
    menuY: Math.round(clampedY)
    menuWidth: {
        let preferred = s(360);
        if (popup.width > 0) {
            return Math.max(1, Math.min(preferred, popup.availableWidth));
        }
        return preferred;
    }
    menuHeight: {
        let natural = contentCol.implicitHeight;
        if (!isFinite(natural) || natural <= 0) natural = s(80);
        if (popup.height > 0) {
            let maxHeight = popup.availableHeight;
            let minHeight = Math.min(s(80), maxHeight);
            return Math.max(minHeight, Math.min(Math.max(natural, minHeight), maxHeight));
        }
        return Math.max(s(80), natural);
    }
    openDuration: 150
    closeDuration: 75
    overshoot: 1.05

    readonly property bool isVisible: PrayerController.isVisible
    readonly property real targetX: PrayerController.targetX
    readonly property real targetY: PrayerController.targetY
    readonly property bool alignRight: PrayerController.alignRight
    readonly property bool alignBottom: PrayerController.alignBottom
    readonly property bool isSideBar: PrayerController.isSideBar
    readonly property bool isFill: SurfaceRegistry.isFillBar
    readonly property bool isSolid: SurfaceRegistry.isSolidBar || SurfaceRegistry.isFillBar
    readonly property real barHeight: Math.round(s(SurfaceRegistry.barRawHeight))
    readonly property real cornerRadius: {
        let raw = (ThemeBackend.borderRadius !== undefined && ThemeBackend.borderRadius !== null)
            ? Number(ThemeBackend.borderRadius)
            : s(12);
        if (!isFinite(raw)) raw = s(12);
        let threshold = s(32);
        let maxLimit = s(44);
        if (raw <= threshold) return Math.max(0, raw);
        if (maxLimit <= threshold) return Math.max(0, threshold);
        let excess = raw - threshold;
        let range = maxLimit - threshold;
        return threshold + range * (1.0 - Math.exp(-excess / range));
    }
    readonly property real menuMargin: isSolid ? 0 : s(8)
    readonly property real cardHeight: s(88)
    readonly property real rowRadius: Math.max(s(8), popup.cornerRadius - s(2))
    readonly property real cardRadius: {
        let raw = Number(ThemeBackend.borderRadius);
        if (!isFinite(raw)) raw = 12;
        return Math.min(popup.s(16), Math.max(0, raw) * 1.25);
    }
    readonly property real edgeX: (popup.isSolid && !popup.isSideBar) ? (popup.cornerRadius + s(4)) : s(8)
    readonly property real edgeY: (popup.isSolid && popup.isSideBar) ? (popup.cornerRadius + s(4)) : s(8)
    readonly property real barEndRadius: {
        let styleRadius = (ThemeBackend.borderRadius !== undefined && ThemeBackend.borderRadius !== null)
            ? Number(ThemeBackend.borderRadius)
            : s(12);
        if (!isFinite(styleRadius)) styleRadius = s(12);
        return Math.min(popup.isFill ? s(12) : styleRadius, popup.barHeight / 2);
    }

    property int configRevision: 0
    property bool mountedReady: false

    Component.onCompleted: {
        Qt.callLater(function() { popup.mountedReady = true; });
    }

    Connections {
        target: Config
        function onSettingsLoaded() {
            PrayerController.hide();
            popup.configRevision++;
        }
    }

    readonly property string barStyle: SurfaceRegistry.barStyle
    onBarStyleChanged: {
        if (popup.mountedReady) PrayerController.hide();
    }

    readonly property string barPosition: SurfaceRegistry.barPosition
    onBarPositionChanged: {
        if (popup.mountedReady) PrayerController.hide();
    }

    readonly property color accentColor: {
        let dummy = popup.configRevision;
        let barSettings = (Config.rawSettings && Config.rawSettings.bar) ? Config.rawSettings.bar : null;
        let name = (barSettings && barSettings.prayerAccent !== undefined) ? String(barSettings.prayerAccent) : "teal";
        if (ThemeBackend.isAccentValue(name)) return ThemeBackend.accentColor(name);
        return ThemeBackend.teal;
    }

    readonly property bool hasDockWindow: {
        let scr = popup.screen;
        let name = (scr && scr.name) ? String(scr.name) : "";
        if (name === "") return false;
        let rev = SurfaceRegistry.windowsRevision;
        return rev >= 0 && SurfaceRegistry.windowOf("docks", name) !== null;
    }
    readonly property var dockInfo: popup.hasDockWindow
        ? SurfaceRegistry.dockAvoidance(popup.screen)
        : ({ "enabled": false, "position": "", "autohide": true, "thickness": 0 })
    readonly property real dockLeft: (popup.dockInfo && popup.dockInfo.enabled && !popup.dockInfo.autohide && popup.dockInfo.position === "left") ? Number(popup.dockInfo.thickness || 0) : 0
    readonly property real dockRight: (popup.dockInfo && popup.dockInfo.enabled && !popup.dockInfo.autohide && popup.dockInfo.position === "right") ? Number(popup.dockInfo.thickness || 0) : 0
    readonly property real dockTop: (popup.dockInfo && popup.dockInfo.enabled && !popup.dockInfo.autohide && popup.dockInfo.position === "top") ? Number(popup.dockInfo.thickness || 0) : 0
    readonly property real dockBottom: (popup.dockInfo && popup.dockInfo.enabled && !popup.dockInfo.autohide && popup.dockInfo.position === "bottom") ? Number(popup.dockInfo.thickness || 0) : 0

    readonly property var barWindow: {
        let rev = SurfaceRegistry.windowsRevision;
        let scr = popup.screen;
        let name = (scr && scr.name) ? String(scr.name) : "";
        if (name === "" || rev < 0) return null;
        return SurfaceRegistry.windowOf("bars", name);
    }
    readonly property point barOrigin: (popup.barWindow && popup.screen)
        ? SurfaceRegistry.windowOrigin(popup.barWindow, popup.screen)
        : Qt.point(0, 0)
    readonly property var barSpan: {
        let rev = SurfaceRegistry.windowsRevision;
        let scr = popup.screen;
        let name = (scr && scr.name) ? String(scr.name) : "";
        if (name === "" || rev < 0) return ({ "minX": 0, "maxX": 0, "minY": 0, "maxY": 0, "valid": false });
        return SurfaceRegistry.barSpanOn(name);
    }
    readonly property bool hasBarSpan: !!(popup.barSpan && popup.barSpan.valid)
    readonly property real spanStart: popup.hasBarSpan ? (popup.isSideBar ? Number(popup.barSpan.minY) : Number(popup.barSpan.minX)) : 0
    readonly property real spanEnd: popup.hasBarSpan
        ? (popup.isSideBar ? Number(popup.barSpan.maxY) : Number(popup.barSpan.maxX))
        : (popup.isSideBar ? popup.height : popup.width)
    function _axisAvailable(viewport, edge, dockA, dockB) {
        let dim = Number(viewport);
        if (!isFinite(dim) || dim < 0) dim = 0;
        let e = Number(edge);
        if (!isFinite(e) || e < 0) e = 0;
        let a = Number(dockA);
        if (!isFinite(a) || a < 0) a = 0;
        let b = Number(dockB);
        if (!isFinite(b) || b < 0) b = 0;
        let minUsable = Math.min(popup.s(80), dim);
        let withEdges = dim - e * 2 - a - b;
        if (withEdges >= minUsable) return Math.max(1, withEdges);
        let withDocks = dim - a - b;
        if (withDocks >= minUsable) return Math.max(1, withDocks);
        return Math.max(1, dim);
    }

    function _axisBounds(len, viewport, edge, dockA, dockB) {
        let W = Number(viewport);
        if (!isFinite(W) || W < 0) W = 0;
        let L = Number(len);
        if (!isFinite(L) || L < 0) L = 0;
        let e = Number(edge);
        if (!isFinite(e) || e < 0) e = 0;
        let a = Number(dockA);
        if (!isFinite(a) || a < 0) a = 0;
        let b = Number(dockB);
        if (!isFinite(b) || b < 0) b = 0;
        let maxPos = Math.max(0, W - L);
        let fullLo = Math.max(0, e + a);
        let fullHi = W - e - b - L;
        if (fullLo <= fullHi) return { "lo": fullLo, "hi": fullHi };
        let dockLo = Math.max(0, a);
        let dockHi = W - b - L;
        if (dockLo <= dockHi) return { "lo": dockLo, "hi": dockHi };
        return { "lo": 0, "hi": maxPos };
    }

    readonly property real availableWidth: popup._axisAvailable(popup.width, popup.edgeX, popup.dockLeft, popup.dockRight)
    readonly property real availableHeight: popup._axisAvailable(popup.height, popup.edgeY, popup.dockTop, popup.dockBottom)

    readonly property real barEdgeX: {
        let w = popup.barWindow;
        if (w && popup.isSideBar) {
            let ox = popup.barOrigin.x;
            if (popup.alignRight) {
                let winW = (w.width !== undefined && isFinite(Number(w.width))) ? Number(w.width) : popup.barHeight;
                return ox + Math.max(0, winW - popup.barHeight);
            }
            return ox + popup.barHeight;
        }
        if (popup.alignRight) {
            return (popup.targetX > popup.width / 2) ? popup.targetX : (popup.width - popup.barHeight);
        }
        return (popup.targetX > 0 && popup.targetX < popup.width / 2) ? popup.targetX : popup.barHeight;
    }

    readonly property real barEdgeY: {
        let w = popup.barWindow;
        if (w && !popup.isSideBar) {
            let oy = popup.barOrigin.y;
            let base = 0;
            if (w.baseOffsetY !== undefined && w.baseOffsetY !== null && isFinite(Number(w.baseOffsetY))) {
                base = Number(w.baseOffsetY);
            } else if (popup.alignBottom && w.height !== undefined && isFinite(Number(w.height))) {
                base = Math.max(0, Number(w.height) - popup.barHeight);
            }
            return popup.alignBottom ? (oy + base) : (oy + base + popup.barHeight);
        }
        if (popup.alignBottom) {
            return (popup.targetY > popup.height / 2) ? popup.targetY : (popup.height - popup.barHeight);
        }
        return (popup.targetY > 0 && popup.targetY < popup.height / 2) ? popup.targetY : popup.barHeight;
    }

    readonly property bool startOnBar: popup.hasBarSpan && ((popup.isSideBar ? popup.clampedY : popup.clampedX) >= popup.spanStart + popup.barEndRadius - 1)
    readonly property bool endOnBar: popup.hasBarSpan && ((popup.isSideBar ? popup.clampedY + popup.menuHeight : popup.clampedX + popup.menuWidth) <= popup.spanEnd - popup.barEndRadius + 1)
    readonly property real surfaceTopLeftRadius: (popup.isSolid && popup.startOnBar && (popup.isSideBar ? !popup.alignRight : !popup.alignBottom)) ? 0 : popup.cornerRadius
    readonly property real surfaceTopRightRadius: (popup.isSolid && (popup.isSideBar ? (popup.startOnBar && popup.alignRight) : (popup.endOnBar && !popup.alignBottom))) ? 0 : popup.cornerRadius
    readonly property real surfaceBottomLeftRadius: (popup.isSolid && (popup.isSideBar ? (popup.endOnBar && !popup.alignRight) : (popup.startOnBar && popup.alignBottom))) ? 0 : popup.cornerRadius
    readonly property real surfaceBottomRightRadius: (popup.isSolid && popup.endOnBar && (popup.isSideBar ? popup.alignRight : popup.alignBottom)) ? 0 : popup.cornerRadius

    function fitToBar(pos, len, lo, hi) {
        let safeLo = Number(lo);
        if (!isFinite(safeLo) || safeLo < 0) safeLo = 0;
        let safeHi = Number(hi);
        if (!isFinite(safeHi) || safeHi < safeLo) safeHi = safeLo;
        let extent = safeHi + len + safeLo;
        if (!(extent > 0)) extent = len;
        let fitted = SurfaceRegistry.fitToBar(
            pos,
            len,
            popup.hasBarSpan ? popup.spanStart : 0,
            popup.hasBarSpan ? popup.spanEnd : 0,
            extent,
            safeLo,
            popup.barEndRadius,
            popup.cornerRadius,
            popup.isSolid
        );
        return Math.max(safeLo, Math.min(safeHi, fitted));
    }

    readonly property real clampedX: {
        let w = popup.menuWidth;
        let x = 0;
        if (popup.isSideBar) {
            if (popup.alignRight) {
                x = popup.isSolid ? (popup.barEdgeX - w) : (popup.barEdgeX - w - popup.menuMargin);
            } else {
                x = popup.isSolid ? popup.barEdgeX : (popup.barEdgeX + popup.menuMargin);
            }
        } else {
            x = popup.targetX - (w / 2);
        }
        let bounds = popup._axisBounds(w, popup.width, popup.edgeX, popup.dockLeft, popup.dockRight);
        if (!popup.isSideBar) x = popup.fitToBar(x, w, bounds.lo, bounds.hi);
        return Math.round(Math.max(bounds.lo, Math.min(bounds.hi, x)));
    }

    readonly property real clampedY: {
        let h = popup.menuHeight;
        let y = 0;
        if (popup.isSideBar) {
            y = popup.targetY - (h / 2);
        } else if (popup.alignBottom) {
            y = popup.isSolid ? (popup.barEdgeY - h) : (popup.barEdgeY - h - popup.menuMargin);
        } else {
            y = popup.isSolid ? popup.barEdgeY : (popup.barEdgeY + popup.menuMargin);
        }
        let bounds = popup._axisBounds(h, popup.height, popup.edgeY, popup.dockTop, popup.dockBottom);
        if (popup.isSideBar) y = popup.fitToBar(y, h, bounds.lo, bounds.hi);
        return Math.round(Math.max(bounds.lo, Math.min(bounds.hi, y)));
    }

    function prayerIcon(id) {
        switch (String(id || "").toLowerCase()) {
        case "fajr": return "󰖜";
        case "dhuhr": return "󰖙";
        case "asr": return "󰖕";
        case "maghrib": return "󰖛";
        case "isha": return "󰖔";
        default: return "󱠧";
        }
    }

    function formatPrayerTime(hour, minute) {
        let h = Number(hour);
        let m = Number(minute);
        if (!isFinite(h) || !isFinite(m)) return "--:--";
        h = ((Math.floor(h) % 24) + 24) % 24;
        m = Math.max(0, Math.min(59, Math.floor(m)));
        let minuteText = DateTime.minuteFormat === "m" ? String(m) : String(m).padStart(2, "0");
        if (DateTime.is12Hour) {
            let suffix = h >= 12
                ? I18n.t("prayer.pm", I18n.t("guide.wellbeing.pm", "PM"))
                : I18n.t("prayer.am", I18n.t("guide.wellbeing.am", "AM"));
            let h12 = h % 12;
            if (h12 === 0) h12 = 12;
            let hourText = DateTime.hourFormat === "hh" ? String(h12).padStart(2, "0") : String(h12);
            return hourText + ":" + minuteText + " " + suffix;
        }
        let hourText = DateTime.hourFormat === "H" ? String(h) : String(h).padStart(2, "0");
        return hourText + ":" + minuteText;
    }

    function formatSnapshotDate(iso) {
        let raw = String(iso || "").trim();
        if (raw === "") return "";
        let parts = raw.split("-");
        if (parts.length !== 3) return raw;
        let y = parseInt(parts[0], 10);
        let mo = parseInt(parts[1], 10);
        let da = parseInt(parts[2], 10);
        if (!isFinite(y) || !isFinite(mo) || !isFinite(da)) return raw;
        let d = new Date(y, mo - 1, da);
        if (isNaN(d.getTime())) return raw;
        let loc = Qt.locale(I18n.qtLocaleName);
        let pattern = DateTime.fullDatePattern ? DateTime.fullDatePattern : "dddd, MMMM dd";
        return d.toLocaleDateString(loc, pattern);
    }

    function _itemMinutes(item) {
        if (!item) return 0;
        let h = Number(item.hour);
        let m = Number(item.minute);
        if (!isFinite(h)) h = 0;
        if (!isFinite(m)) m = 0;
        return h * 60 + m;
    }

    function _displayName(id) {
        let key = String(id || "").trim().toLowerCase();
        if (key === "" || key === "night") return I18n.t("prayer.night", "Night");
        return Prayer.prayerDisplayName(key) || String(id);
    }

    readonly property string subtitle: {
        let city = Location.city ? String(Location.city) : "";
        let date = popup.formatSnapshotDate(Prayer.snapshotDate);
        if (Prayer.isReady) {
            if (city !== "" && date !== "") return city + " · " + date;
            if (date !== "") return date;
            if (city !== "") return city;
        }
        if (city !== "") return city;
        return I18n.t("prayer.location.short", "No location");
    }

    readonly property string errorText: {
        let code = String(Prayer.errorCode || "");
        let fallback = I18n.t("prayer.error.unavailable", "Prayer times are unavailable");
        let known = ["missing_location", "invalid_location", "invalid_timezone", "calculation_failed", "unavailable"];
        let key = "prayer.error." + (known.indexOf(code) !== -1 ? code : "unavailable");
        let res = I18n.t(key, fallback);
        return res ? res : fallback;
    }

    readonly property string methodMadhabText: {
        let methodRaw = String(Prayer.calculationMethod || "");
        let madhabRaw = String(Prayer.madhab || "");
        let methodName = methodRaw !== "" ? I18n.t("prayer.method." + methodRaw, methodRaw) : "";
        let madhabName = madhabRaw !== "" ? I18n.t("prayer.madhab." + madhabRaw, madhabRaw) : "";
        if (methodName !== "" && madhabName !== "") return methodName + " · " + madhabName;
        return methodName !== "" ? methodName : madhabName;
    }

    readonly property string offsetHint: {
        let minutes = Number(Prayer.notificationOffsetMinutes);
        if (!isFinite(minutes) || minutes <= 0) return "";
        return I18n.t("prayer.notify_before", { "minutes": Math.round(minutes) });
    }

    readonly property string nextCountdownText: {
        let text = Prayer.countdownText;
        if (!text) return "";
        return I18n.t("prayer.in", { "time": text });
    }

    readonly property var arcModel: {
        let empty = {
            "valid": false,
            "startMin": 0,
            "endMin": 1,
            "nowMin": 0,
            "startText": "",
            "endText": "",
            "currentName": "",
            "currentId": "",
            "nextName": "",
            "nextId": "",
            "nextIsTomorrow": false,
            "isNight": false
        };
        if (!Prayer.isReady || !Array.isArray(Prayer.times) || Prayer.times.length === 0) return empty;
        let nowMs = Number(Prayer.nowMs);
        if (!isFinite(nowMs)) return empty;
        let next = Prayer.nextPrayer;
        if (!next) return empty;
        let nextTs = Number(next.timestamp_ms);
        if (!isFinite(nextTs) || nextTs <= nowMs) return empty;

        let list = Prayer.times;
        let current = null;
        for (let i = 0; i < list.length; i++) {
            let item = list[i];
            if (!item) continue;
            let ts = Number(item.timestamp_ms);
            if (!isFinite(ts) || ts > nowMs) continue;
            if (!current || ts >= Number(current.timestamp_ms)) current = item;
        }

        let nextMin = popup._itemMinutes(next);
        let nextMidnightMs = nextTs - nextMin * 60000;
        let nextIsTomorrow = Boolean(Prayer.isNextTomorrow);
        let dateChanged = false;
        if (current) {
            let curDate = String(current.date || "");
            let nextDate = String(next.date || "");
            dateChanged = (curDate !== "" && nextDate !== "") ? (curDate !== nextDate) : nextIsTomorrow;
        }
        let afterMidnight = !current || (dateChanged && nowMs >= nextMidnightMs);

        let startMin = 0;
        let endMin = 1;
        let nowMin = 0;
        let startText = "";
        let endText = popup.formatPrayerTime(next.hour, next.minute);
        let currentName = "";
        let currentId = "";
        let nextName = popup._displayName(next.id);
        let nextId = String(next.id || "").toLowerCase();
        let isNight = false;

        if (afterMidnight) {
            isNight = true;
            startMin = 0;
            endMin = nextMin;
            nowMin = (nowMs - nextMidnightMs) / 60000;
            startText = popup.formatPrayerTime(0, 0);
            currentName = I18n.t("prayer.night", "Night");
            currentId = "night";
        } else if (current) {
            let currentTs = Number(current.timestamp_ms);
            let span = (nextTs - currentTs) / 60000;
            if (!isFinite(span) || span <= 0) {
                span = (nextMin - popup._itemMinutes(current) + 1440) % 1440;
                if (!(span > 0)) span = 1;
            }
            startMin = popup._itemMinutes(current);
            endMin = startMin + span;
            nowMin = startMin + (nowMs - currentTs) / 60000;
            startText = popup.formatPrayerTime(current.hour, current.minute);
            currentName = popup._displayName(current.id);
            currentId = String(current.id || "").toLowerCase();
        }

        if (!(endMin > startMin)) return empty;
        nowMin = Math.max(startMin, Math.min(endMin, nowMin));
        return {
            "valid": true,
            "startMin": startMin,
            "endMin": endMin,
            "nowMin": nowMin,
            "startText": startText,
            "endText": endText,
            "currentName": currentName,
            "currentId": currentId,
            "nextName": nextName,
            "nextId": nextId,
            "nextIsTomorrow": nextIsTomorrow,
            "isNight": isNight
        };
    }

    readonly property var prayerRows: {
        let out = [];
        if (!Prayer.isReady || !Array.isArray(Prayer.times)) return out;
        let now = Number(Prayer.nowMs);
        let next = Prayer.nextPrayer;
        let nextTs = next ? Number(next.timestamp_ms) : -1;
        let nextId = next ? String(next.id || "").toLowerCase() : "";
        let list = Prayer.times;
        let nextInList = false;
        if (nextTs > 0) {
            for (let k = 0; k < list.length; k++) {
                let candidate = list[k];
                if (candidate && Number(candidate.timestamp_ms) === nextTs) {
                    nextInList = true;
                    break;
                }
            }
        }
        let overlaidTomorrow = false;
        for (let i = 0; i < list.length; i++) {
            let item = list[i];
            if (!item) continue;
            let id = String(item.id || "").toLowerCase();
            let ts = Number(item.timestamp_ms);
            let isPast = isFinite(ts) && ts <= now;
            let isNext = nextTs > 0 && ts === nextTs;
            let display = item;
            let isTomorrow = false;
            if (Prayer.isNextTomorrow && next && !nextInList && !overlaidTomorrow && id === nextId) {
                display = next;
                isPast = false;
                isNext = true;
                isTomorrow = true;
                overlaidTomorrow = true;
            }
            let displayTs = Number(display.timestamp_ms);
            out.push({
                "key": (isTomorrow ? "tomorrow:" : "") + id + ":" + displayTs,
                "id": id,
                "name": popup._displayName(id),
                "icon": popup.prayerIcon(id),
                "time": popup.formatPrayerTime(display.hour, display.minute),
                "isPast": isPast,
                "isNext": isNext,
                "isTomorrow": isTomorrow,
                "isPlaceholder": false,
                "countdown": isNext ? popup.nextCountdownText : ""
            });
        }
        return out;
    }

    readonly property var placeholderRows: {
        let ids = ["fajr", "dhuhr", "asr", "maghrib", "isha"];
        let out = [];
        for (let i = 0; i < ids.length; i++) {
            let id = ids[i];
            out.push({
                "key": "placeholder:" + id,
                "id": id,
                "name": Prayer.prayerDisplayName(id) || id,
                "icon": popup.prayerIcon(id),
                "time": "--:--",
                "isPast": false,
                "isNext": false,
                "isTomorrow": false,
                "isPlaceholder": true,
                "countdown": ""
            });
        }
        return out;
    }

    readonly property bool showLocationSetup: Prayer.needsLocation || String(Prayer.errorCode || "") === "missing_location"
    readonly property bool hasData: Prayer.isReady && popup.prayerRows.length > 0
    readonly property bool showLoading: !popup.showLocationSetup && !popup.hasData && (Prayer.isLoading || String(Prayer.errorCode || "") === "")
    readonly property bool showError: !popup.showLocationSetup && !popup.hasData && !popup.showLoading

    SubscriptionGate {
        target: Prayer
        wanted: popup.visible || popup.menuOpen || PrayerController.isVisible
    }

    AttachedSurface {
        id: prayerSurface
        kind: "prayer"
        visible: popup.visible && popup.menuWidth > 0 && popup.menuHeight > 0
        color: Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity)
        filletRadius: popup.isSolid ? popup.cornerRadius : 0
        rects: [{
            "x": 0,
            "y": 0,
            "w": popup.menuWidth,
            "h": popup.menuHeight,
            "r": [
                popup.surfaceTopLeftRadius,
                popup.surfaceTopRightRadius,
                popup.surfaceBottomRightRadius,
                popup.surfaceBottomLeftRadius
            ]
        }]
        attachTo: popup.isSolid ? ["bar"] : []
        publishShape: popup.isSolid
        offset: Qt.point(popup.menuX, popup.menuY)
    }

    HoverHandler {
        id: menuHover
        onHoveredChanged: {
            PrayerController.menuHovered = hovered;
            if (hovered) {
                PrayerController.cancelHide();
            } else if (PrayerController.isVisible) {
                PrayerController.requestHide();
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        preventStealing: true
    }

    Flickable {
        id: contentScroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: contentCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        flickableDirection: Flickable.VerticalFlick

        ColumnLayout {
            id: contentCol
            width: contentScroll.width
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: popup.s(12)
                Layout.leftMargin: popup.s(14)
                Layout.rightMargin: popup.s(14)
                Layout.bottomMargin: popup.s(8)
                spacing: popup.s(10)

                Rectangle {
                    Layout.preferredWidth: popup.s(34)
                    Layout.preferredHeight: popup.s(34)
                    radius: popup.s(11)
                    color: Qt.alpha(popup.accentColor, 0.16)

                    Text {
                        anchors.centerIn: parent
                        text: "󱠧"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: popup.s(18)
                        color: popup.accentColor
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: popup.s(1)

                    Text {
                        Layout.fillWidth: true
                        text: I18n.t("prayer.title", "Prayer times")
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        font.pixelSize: popup.s(14)
                        color: ThemeBackend.text
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: popup.subtitle
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(10)
                        color: ThemeBackend.subtext0
                        elide: Text.ElideRight
                    }
                }

                IconButton {
                    Layout.preferredWidth: popup.s(28)
                    Layout.preferredHeight: popup.s(28)
                    size: popup.s(28)
                    cornerRadius: Math.max(popup.s(8), popup.cornerRadius - popup.s(2))
                    buttonIcon: "󰅖"
                    iconFontSize: popup.s(13)
                    accentColor: ThemeBackend.surface0
                    textColor: ThemeBackend.subtext0
                    bgOpacity: 0.7
                    onClicked: PrayerController.hide()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: popup.s(12)
                Layout.rightMargin: popup.s(12)
                Layout.bottomMargin: popup.s(2)
                spacing: popup.s(8)

                Rectangle {
                    visible: popup.showLocationSetup
                    Layout.fillWidth: true
                    Layout.preferredHeight: setupContent.implicitHeight + popup.s(24)
                    radius: popup.rowRadius
                    color: Qt.alpha(ThemeBackend.surface0, 0.45)
                    border.width: 1
                    border.color: Qt.alpha(ThemeBackend.surface1, 0.45)

                    ColumnLayout {
                        id: setupContent
                        anchors.fill: parent
                        anchors.margins: popup.s(12)
                        spacing: popup.s(10)

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: popup.s(8)

                            Text {
                                Layout.alignment: Qt.AlignTop
                                text: "󰍎"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: popup.s(18)
                                color: popup.accentColor
                            }

                            Text {
                                Layout.fillWidth: true
                                text: I18n.t("prayer.location.setup", "Set your location to calculate prayer times")
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: popup.s(11)
                                color: ThemeBackend.text
                                wrapMode: Text.WordWrap
                            }
                        }

                        ClickButton {
                            Layout.fillWidth: true
                            Layout.preferredHeight: popup.s(32)
                            implicitHeight: popup.s(32)
                            buttonText: I18n.t("prayer.location.button", "Set location")
                            buttonIcon: "󰍎"
                            iconFontSize: popup.s(14)
                            textFontSize: popup.s(11)
                            horizontalPadding: popup.s(12)
                            accentColor: popup.accentColor
                            textColor: ThemeBackend.crust
                            cornerRadius: Math.max(popup.s(8), popup.cornerRadius - popup.s(2))
                            onClicked: {
                                PrayerController.hide();
                                ShellRouter.embeddedSettings("open", "general:general_main:general_location", popup.screen);
                            }
                        }
                    }
                }

                Rectangle {
                    visible: popup.showError
                    Layout.fillWidth: true
                    Layout.preferredHeight: errorContent.implicitHeight + popup.s(24)
                    radius: popup.rowRadius
                    color: Qt.alpha(ThemeBackend.surface0, 0.45)
                    border.width: 1
                    border.color: Qt.alpha(ThemeBackend.surface1, 0.45)

                    ColumnLayout {
                        id: errorContent
                        anchors.fill: parent
                        anchors.margins: popup.s(12)
                        spacing: popup.s(10)

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: popup.s(8)

                            Text {
                                Layout.alignment: Qt.AlignTop
                                text: "󰅚"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: popup.s(18)
                                color: ThemeBackend.red
                            }

                            Text {
                                Layout.fillWidth: true
                                text: popup.errorText
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: popup.s(11)
                                color: ThemeBackend.text
                                wrapMode: Text.WordWrap
                            }
                        }

                        ClickButton {
                            Layout.fillWidth: true
                            Layout.preferredHeight: popup.s(32)
                            implicitHeight: popup.s(32)
                            buttonText: I18n.t("prayer.retry", "Retry")
                            buttonIcon: "󰑓"
                            iconFontSize: popup.s(14)
                            textFontSize: popup.s(11)
                            horizontalPadding: popup.s(12)
                            accentColor: ThemeBackend.surface1
                            textColor: ThemeBackend.text
                            cornerRadius: Math.max(popup.s(8), popup.cornerRadius - popup.s(2))
                            onClicked: Prayer.refresh()
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    visible: !popup.showLocationSetup && !popup.showError
                    spacing: popup.s(8)

                    LoaderIcon {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: popup.s(22)
                        Layout.preferredHeight: popup.s(22)
                        Layout.topMargin: popup.s(4)
                        visible: popup.showLoading
                        running: popup.showLoading
                        accentColor: popup.accentColor
                    }

                    Item {
                        id: arcHero
                        Layout.fillWidth: true
                        Layout.preferredHeight: popup.s(132)
                        visible: popup.hasData
                        clip: false

                        SunArc {
                            id: prayerArc
                            anchors.fill: parent
                            anchors.leftMargin: popup.s(18)
                            anchors.rightMargin: popup.s(18)
                            anchors.topMargin: popup.s(2)
                            revealed: popup.menuOpen && popup.animProgress > 0.25
                            sunriseMin: popup.arcModel.startMin
                            sunsetMin: popup.arcModel.endMin
                            nowMin: popup.arcModel.nowMin
                            sunriseText: popup.arcModel.startText
                            sunsetText: popup.arcModel.endText
                            trackColor: Qt.alpha(popup.accentColor, 0.24)
                            progressColor: popup.accentColor
                            labelColor: ThemeBackend.subtext0
                        }

                        ColumnLayout {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: popup.s(46)
                            width: Math.min(parent.width - popup.s(88), popup.s(224))
                            spacing: popup.s(3)

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: popup.arcModel.valid ? popup.arcModel.currentName : ""
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Bold
                                font.pixelSize: popup.s(17)
                                color: ThemeBackend.text
                                elide: Text.ElideRight
                            }

                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: popup.s(5)

                                Text {
                                    text: (I18n.rtl ? "← " : "→ ") + (popup.arcModel.valid ? popup.arcModel.nextName : "")
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.DemiBold
                                    font.pixelSize: popup.s(10.5)
                                    color: ThemeBackend.subtext0
                                }

                                Rectangle {
                                    visible: popup.arcModel.valid && popup.arcModel.nextIsTomorrow
                                    implicitWidth: arcTomorrowText.implicitWidth + popup.s(8)
                                    implicitHeight: popup.s(16)
                                    radius: height / 2
                                    color: Qt.alpha(popup.accentColor, 0.18)

                                    Text {
                                        id: arcTomorrowText
                                        anchors.centerIn: parent
                                        text: I18n.t("prayer.tomorrow", "Tomorrow")
                                        font.family: ThemeBackend.fontFamily
                                        font.weight: Font.Medium
                                        font.pixelSize: popup.s(8)
                                        color: popup.accentColor
                                    }
                                }
                            }

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                visible: popup.arcModel.valid && popup.nextCountdownText !== ""
                                implicitWidth: arcCountdownText.implicitWidth + popup.s(14)
                                implicitHeight: popup.s(18)
                                radius: height / 2
                                color: Qt.alpha(popup.accentColor, 0.18)

                                Text {
                                    id: arcCountdownText
                                    anchors.centerIn: parent
                                    text: popup.nextCountdownText
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.DemiBold
                                    font.pixelSize: popup.s(9.5)
                                    color: popup.accentColor
                                }
                            }
                        }
                    }

                    RowLayout {
                        id: cardsRow
                        Layout.fillWidth: true
                        spacing: popup.s(6)
                        layoutDirection: I18n.layoutDirection

                        Repeater {
                            id: rowsRepeater
                            model: popup.hasData ? popup.prayerRows : popup.placeholderRows

                            delegate: Item {
                                id: prayerCard
                                required property var modelData
                                required property int index

                                readonly property bool glassActive: cardGlass.item !== null && cardGlass.item.active
                                readonly property color primaryColor: (prayerCard.modelData.isNext && !prayerCard.glassActive)
                                    ? ThemeBackend.base
                                    : ((prayerCard.modelData.isPlaceholder || prayerCard.modelData.isPast) ? ThemeBackend.subtext0 : ThemeBackend.text)
                                readonly property color iconColor: (prayerCard.modelData.isNext && !prayerCard.glassActive)
                                    ? ThemeBackend.base
                                    : ((prayerCard.modelData.isPlaceholder || prayerCard.modelData.isPast) ? ThemeBackend.overlay1 : popup.accentColor)

                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.preferredWidth: 1
                                Layout.preferredHeight: popup.cardHeight
                                opacity: prayerCard.modelData.isPlaceholder ? 0.5 : (prayerCard.modelData.isPast ? 0.5 : 1.0)

                                Behavior on opacity { NumberAnimation { duration: 180 } }

                                Rectangle {
                                    id: cardRect
                                    anchors.fill: parent
                                    radius: popup.cardRadius
                                    color: prayerCard.modelData.isNext
                                        ? popup.accentColor
                                        : ThemeBackend.surface0
                                    border.width: prayerCard.modelData.isNext ? 1 : 0
                                    border.color: Qt.alpha(popup.accentColor, 0.8)
                                    Behavior on color { ColorAnimation { duration: 180 } }
                                }

                                Loader {
                                    id: cardGlass
                                    anchors.fill: parent
                                    active: ThemeBackend.liquidGlass
                                    sourceComponent: Component {
                                        GlassFill {
                                            anchors.fill: parent
                                            radius: popup.cardRadius
                                            forceClear: true
                                            tintColor: prayerCard.modelData.isNext ? popup.accentColor : ThemeBackend.surface0
                                            tintAmount: prayerCard.modelData.isNext ? 0.4 : 0.2
                                            tintStrength: 1.0
                                        }
                                    }
                                }

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    width: parent.width - popup.s(4)
                                    spacing: popup.s(3)

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: prayerCard.modelData.name || ""
                                        font.family: ThemeBackend.fontFamily
                                        font.weight: Font.Bold
                                        font.pixelSize: popup.s(10)
                                        color: prayerCard.primaryColor
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: prayerCard.modelData.icon || "󱠧"
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: popup.s(17)
                                        color: prayerCard.iconColor
                                        maximumLineCount: 1
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: prayerCard.modelData.time || "--:--"
                                        font.family: ThemeBackend.fontFamily
                                        font.weight: Font.Bold
                                        font.pixelSize: popup.s(9.5)
                                        color: prayerCard.primaryColor
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }

                                    Rectangle {
                                        visible: prayerCard.modelData.isTomorrow
                                        Layout.alignment: Qt.AlignHCenter
                                        implicitWidth: cardTomorrowText.implicitWidth + popup.s(8)
                                        implicitHeight: popup.s(13)
                                        radius: height / 2
                                        color: (prayerCard.modelData.isNext && !prayerCard.glassActive)
                                            ? Qt.alpha(ThemeBackend.base, 0.22)
                                            : Qt.alpha(popup.accentColor, 0.18)

                                        Text {
                                            id: cardTomorrowText
                                            anchors.centerIn: parent
                                            text: I18n.t("prayer.tomorrow", "Tomorrow")
                                            font.family: ThemeBackend.fontFamily
                                            font.weight: Font.Medium
                                            font.pixelSize: popup.s(7)
                                            color: (prayerCard.modelData.isNext && !prayerCard.glassActive)
                                                ? ThemeBackend.base
                                                : popup.accentColor
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: popup.s(8)
                Layout.preferredHeight: 1
                color: Qt.alpha(ThemeBackend.surface1, 0.4)
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: popup.s(14)
                Layout.rightMargin: popup.s(14)
                Layout.topMargin: popup.s(8)
                Layout.bottomMargin: popup.s(12)
                spacing: popup.s(2)

                Text {
                    Layout.fillWidth: true
                    text: popup.methodMadhabText
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Medium
                    font.pixelSize: popup.s(10)
                    color: ThemeBackend.subtext1
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    visible: popup.offsetHint !== ""
                    text: popup.offsetHint
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(9.5)
                    color: ThemeBackend.subtext0
                    elide: Text.ElideRight
                }
            }
        }
    }
}
