pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Item {
    id: root

    property string fontFamily: "Adwaita Mono"
    property int borderRadius: 8
    property int clampedBorderRadius: {
        const r = borderRadius;
        return Math.floor(
            r <= 24
                ? r
                : 24 + Math.pow(r - 24, 0.55)
        );
    }

    property real elementOpacity: 1.0
    property bool blurBackground: false
    property string blurStyle: "blur"
    property string glassTone: "clear"
    readonly property real liquidGlassOpacity: 0.1
    readonly property bool glassActive: blurBackground && elementOpacity < 0.999
    readonly property bool liquidGlass: blurBackground && blurStyle === "liquid"
    readonly property bool glassTinted: liquidGlass && glassTone === "tinted"

    property color base: "#1e1e2e"
    property color mantle: "#181825"
    property color crust: "#11111b"
    property color _text: "#cdd6f4"
    property color _subtext0: "#a6adc8"
    property color _subtext1: "#bac2de"
    property color _overlay0: "#6c7086"
    property color _overlay1: "#7f849c"
    property color _overlay2: "#9399b2"
    readonly property bool isLightTheme: (0.2126 * base.r + 0.7152 * base.g + 0.0722 * base.b) > 0.5
    readonly property color text: liquidGlass ? (isLightTheme ? "#141418" : "#ffffff") : _text
    readonly property color subtext1: liquidGlass ? (isLightTheme ? Qt.rgba(0.08, 0.08, 0.10, 0.78) : Qt.rgba(1, 1, 1, 0.78)) : _subtext1
    readonly property color subtext0: liquidGlass ? (isLightTheme ? Qt.rgba(0.08, 0.08, 0.10, 0.64) : Qt.rgba(1, 1, 1, 0.64)) : _subtext0
    readonly property color overlay2: liquidGlass ? (isLightTheme ? Qt.rgba(0.08, 0.08, 0.10, 0.56) : Qt.rgba(1, 1, 1, 0.56)) : _overlay2
    readonly property color overlay1: liquidGlass ? (isLightTheme ? Qt.rgba(0.08, 0.08, 0.10, 0.52) : Qt.rgba(1, 1, 1, 0.52)) : _overlay1
    readonly property color overlay0: liquidGlass ? (isLightTheme ? Qt.rgba(0.08, 0.08, 0.10, 0.48) : Qt.rgba(1, 1, 1, 0.48)) : _overlay0
    readonly property color glassPlatter: isLightTheme ? Qt.rgba(1, 1, 1, glassTinted ? 0.68 : 0.58) : Qt.rgba(1, 1, 1, glassTinted ? 0.14 : 0.11)
    readonly property color glassPlatterElevated: isLightTheme ? Qt.rgba(1, 1, 1, glassTinted ? 0.88 : 0.80) : Qt.rgba(1, 1, 1, glassTinted ? 0.22 : 0.18)
    readonly property color glassPlatterHover: isLightTheme ? Qt.rgba(0, 0, 0, glassTinted ? 0.08 : 0.06) : Qt.rgba(1, 1, 1, glassTinted ? 0.20 : 0.16)
    readonly property color glassPlatterPressed: isLightTheme ? Qt.rgba(0, 0, 0, glassTinted ? 0.14 : 0.11) : Qt.rgba(1, 1, 1, glassTinted ? 0.28 : 0.24)
    readonly property color glassWell: isLightTheme ? Qt.rgba(0, 0, 0, glassTinted ? 0.09 : 0.07) : Qt.rgba(0, 0, 0, glassTinted ? 0.32 : 0.26)
    readonly property color glassSubtleBorder: isLightTheme ? Qt.rgba(0, 0, 0, glassTinted ? 0.085 : 0.065) : Qt.rgba(1, 1, 1, glassTinted ? 0.085 : 0.065)
    readonly property color glassHairline: isLightTheme ? Qt.rgba(0, 0, 0, glassTinted ? 0.12 : 0.09) : Qt.rgba(1, 1, 1, glassTinted ? 0.16 : 0.12)
    readonly property color glassTopHighlight: isLightTheme ? Qt.rgba(1, 1, 1, 0.82) : Qt.rgba(1, 1, 1, 0.30)
    readonly property color glassContentPane: isLightTheme ? Qt.rgba(base.r * 0.96, base.g * 0.96, base.b * 0.97, glassTinted ? 0.98 : 0.95) : Qt.rgba(base.r, base.g, base.b, glassTinted ? 0.97 : 0.94)

    function glassAccentColor(c) {
        if (!c) return c;
        const luma = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
        if (isLightTheme || luma <= 0.48 || isNeutralColor(c)) return c;
        const h = Math.max(0, c.hslHue);
        const s = c.hslSaturation > 0.15 ? Math.min(0.88, c.hslSaturation) : c.hslSaturation;
        const l = Math.min(c.hslLightness, 0.52);
        let tuned = Qt.hsla(h, s, l, c.a);
        const nluma = 0.2126 * tuned.r + 0.7152 * tuned.g + 0.0722 * tuned.b;
        if (nluma > 0.45) {
            const k = 0.45 / nluma;
            tuned = Qt.rgba(tuned.r * k, tuned.g * k, tuned.b * k, c.a);
        }
        return tuned;
    }

    function glassAccent(c, alpha) {
        const tuned = glassAccentColor(c);
        return Qt.alpha(tuned, alpha !== undefined ? alpha : (isLightTheme ? 0.90 : 0.88));
    }

    function glassContrastText(bgColor) {
        const c = liquidGlass ? glassAccentColor(bgColor) : bgColor;
        const l = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
        return l > 0.55 ? "#141418" : "#ffffff";
    }

    function glassControlRadius(cornerRadius, height) {
        if (!liquidGlass || cornerRadius <= 0 || height <= 0) return cornerRadius;
        if (height >= 32 && height <= 48) return height / 2;
        if (height < 32) return Math.min(cornerRadius, Math.min(height / 2, 7));
        return cornerRadius;
    }

    function concentricRadius(outerRadius, inset) {
        if (outerRadius <= 0) return 0;
        return Math.min(outerRadius, Math.max(4, outerRadius - inset));
    }

    function _colorClose(a, b, tol) {
        return Math.max(Math.abs(a.r - b.r), Math.abs(a.g - b.g), Math.abs(a.b - b.b)) <= tol;
    }

    function isNeutralColor(c) {
        if (!c) return true;
        const surfaces = [crust, mantle, base, surface0, surface1, surface2];
        for (let i = 0; i < surfaces.length; i++) {
            const s = surfaces[i];
            if (_colorClose(c, s, 0.05)) return true;
        }
        const accents = [blue, sapphire, peach, green, red, mauve, pink, yellow, maroon, teal];
        for (let i = 0; i < accents.length; i++) {
            if (_colorClose(c, accents[i], 0.04)) return false;
        }
        const extras = [_overlay0, _overlay1, _overlay2, overlay0, overlay1, overlay2, _text, _subtext0, _subtext1, text, subtext0, subtext1];
        for (let i = 0; i < extras.length; i++) {
            if (_colorClose(c, extras[i], 0.04)) return true;
        }
        const factors = [0.85, 1.15, 1.28, 1.55];
        for (let i = 0; i < surfaces.length; i++) {
            const s = surfaces[i];
            for (let j = 0; j < factors.length; j++) {
                const f = factors[j];
                const sr = Math.min(1, s.r * f);
                const sg = Math.min(1, s.g * f);
                const sb = Math.min(1, s.b * f);
                if (Math.max(Math.abs(c.r - sr), Math.abs(c.g - sg), Math.abs(c.b - sb)) <= 0.04) return true;
            }
        }
        const mx = Math.max(c.r, Math.max(c.g, c.b));
        const mn = Math.min(c.r, Math.min(c.g, c.b));
        const chroma = mx - mn;
        const sat = mx > 0.001 ? chroma / mx : 0;
        return chroma < 0.14 || (sat < 0.18 && chroma < 0.18);
    }
    property color surface0: "#313244"
    property color surface1: "#45475a"
    property color surface2: "#585b70"
    property color blue: "#89b4fa"
    readonly property color primary: blue
    property color sapphire: "#74c7ec"
    property color peach: "#fab387"
    property color green: "#a6e3a1"
    property color red: "#f38ba8"
    property color mauve: "#cba6f7"
    property color pink: "#f5c2e7"
    property color yellow: "#f9e2af"
    property color maroon: "#eba0ac"
    property color teal: "#94e2d5"
    readonly property var accentNames: ["mauve", "blue", "sapphire", "teal", "green", "yellow", "peach", "red", "maroon", "pink"]

    function isAccentValue(value) {
        let v = String(value || "");
        return accentNames.indexOf(v) !== -1 || /^#[0-9a-fA-F]{6}$/.test(v);
    }

    function accentColor(value) {
        let v = String(value || "");
        return v.charAt(0) === "#" ? v : root[v];
    }

    property string configPath: Quickshell.env("QS_COLORS_JSON") || (Caching.stateDir + "/qs_colors.json")
    property string matugenConfigPath: Caching.stateDir + "/qs_matugen_colors.json"

    property bool _readInProgress: false
    property string _lastThemeSignature: ""
    property var matugenColors: null
    property var _colorQueue: []
    property int colorsPerFrame: 3

    property var availableFontPaths: ({})
    property var bundledNames: []
    property string activeFontPath: ""

    FontLoader {
        id: iconFontLoader
        source: (typeof Caching !== "undefined" && Caching.serpantinumDir && Caching.serpantinumDir !== "")
            ? ("file://" + Caching.serpantinumDir + "/assets/fonts/SymbolsNerdFontMono-Regular.ttf")
            : ""
    }

    readonly property string iconFont: (iconFontLoader.status === FontLoader.Ready && iconFontLoader.name !== "")
        ? iconFontLoader.name
        : (root.fontFamily !== "" ? root.fontFamily : "sans-serif")
    readonly property bool iconFontReady: iconFontLoader.status === FontLoader.Ready

    onFontFamilyChanged: {
        root.updateActiveFontLoader();
    }

    function isMatugenTheme() {
        return Matugen.isMatugenTheme();
    }

    function updateActiveFontLoader() {
        if (!root.fontFamily || root.fontFamily === "") return;
        let key = root.fontFamily.toLowerCase();
        let path = root.availableFontPaths ? root.availableFontPaths[key] : "";

        if (path && root.activeFontPath !== path) {
            root.activeFontPath = path;
        }
    }

    FontLoader {
        id: staticFontLoader
        source: (root.activeFontPath && root.activeFontPath !== "") ? ("file://" + root.activeFontPath) : ""
        onStatusChanged: {
            if (status === FontLoader.Ready) {
                let cur = root.fontFamily;
                root.fontFamily = "";
                root.fontFamily = cur;
            }
        }
    }

    function applyFontListText(rawText) {
        let lines = (rawText || "").trim().split('\n');
        let newPaths = {};
        let names = [];
        let seen = new Set();

        for (let i = 0; i < lines.length; i++) {
            let line = lines[i].trim();
            if (line === "") continue;

            let idx = line.indexOf('|');
            if (idx !== -1) {
                let fName = line.substring(0, idx).trim();
                if (fName.toLowerCase().indexOf("symbols nerd font") !== -1) continue;

                let fPath = line.substring(idx + 1).trim();
                let key = fName.toLowerCase();

                newPaths[key] = fPath;

                if (!seen.has(key)) {
                    seen.add(key);
                    names.push(fName);
                }
            }
        }

        root.availableFontPaths = newPaths;
        root.bundledNames = names;
        root.updateActiveFontLoader();
        if (staticFontLoader.status === FontLoader.Ready) {
            let cur = root.fontFamily;
            root.fontFamily = "";
            root.fontFamily = cur;
        }
    }

    FileView {
        id: fontCacheView
        path: Caching.stateDir ? (Caching.stateDir + "/fonts_cache.txt") : ""
        watchChanges: false
        printErrors: false
        onLoaded: {
            let txt = typeof text === "function" ? text() : text;
            let sys = Caching.serpantinumDir ? (Caching.serpantinumDir + "/assets/fonts") : "";
            let valid = Boolean(txt && txt.trim().length > 0 && (sys === "" || txt.indexOf("|" + sys + "/") !== -1));
            if (valid) {
                root.applyFontListText(txt);
            } else {
                fontFetcher.running = true;
            }
        }
        onLoadFailed: fontFetcher.running = true
    }

    Process {
        id: fontFetcher
        property bool forceRescan: false

        command: {
            let sys = Caching.serpantinumDir ? (Caching.serpantinumDir + "/assets/fonts") : "";
            let usr = Caching.stateDir + "/fonts";
            let cacheFile = Caching.stateDir + "/fonts_cache.txt";
            let force = forceRescan ? "true" : "false";

            let cmd = "CACHE=\"" + cacheFile + "\"; STALE=false; ";
            cmd += "if [ -f \"$CACHE\" ]; then ";
            if (sys !== "") cmd += "grep -qF \"|" + sys + "/\" \"$CACHE\" || STALE=true; ";
            cmd += "while IFS= read -r l; do [ -e \"${l#*|}\" ] || { STALE=true; break; }; done < \"$CACHE\"; ";
            cmd += "fi; ";
            cmd += "if [ \"" + force + "\" = \"true\" ] || [ ! -f \"$CACHE\" ] || [ \"$STALE\" = \"true\" ]; then ";
            cmd += "mkdir -p \"$(dirname \"$CACHE\")\"; ";
            cmd += "find ";
            if (sys !== "") cmd += "\"" + sys + "\" ";
            cmd += "\"" + usr + "\" -type f \\( -iname \"*.ttf\" -o -iname \"*.otf\" -o -iname \"*.ttc\" \\) -print0 2>/dev/null | sort -z | ";
            cmd += "xargs -0 -r fc-scan -f '%{family[0]}\\t%{style[0]}\\t%{file}\\n' 2>/dev/null | ";
            cmd += "awk -F'\\t' '{ fam=$1; stl=$2; f=$3; if (fam==\"\") { n=split(f,a,\"/\"); fam=a[n]; sub(/\\.[^.]*$/,\"\",fam) } if (stl!=\"\" && stl!=\"Regular\") print fam \" \" stl \"|\" f; else print fam \"|\" f }' ";
            cmd += "> \"$CACHE.tmp\" || true; mv \"$CACHE.tmp\" \"$CACHE\"; ";
            cmd += "fi; ";
            cmd += "cat \"$CACHE\" || true";

            return ["bash", "-c", cmd];
        }
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                fontFetcher.forceRescan = false;
                root.applyFontListText(this.text);
            }
        }
    }

    function scanFonts() {
        fontFetcher.running = false;
        fontFetcher.forceRescan = true;
        fontFetcher.running = true;
    }

    function reloadColors() {
        if (root._readInProgress) return;
        root._readInProgress = true;
        root.updateColors();
    }

    IpcHandler {
        target: "theme"

        function reloadColors() {
            root.reloadColors();
        }
    }

    IpcHandler {
        target: "fonts"
        function rescan() {
            root.scanFonts();
        }
    }

    Connections {
        target: Config
        function onSettingsLoaded() {
            root.updateColors();
        }
        function onRawSettingsChanged() {
            root.syncElementOpacity();
        }
    }

    Connections {
        target: typeof Matugen !== "undefined" ? Matugen : null
        function onGenerationFinished(success) {
            root._readInProgress = false;
            if (success) {
                themeWatcher.reload();
                matugenColorsWatcher.reload();
            }
        }
    }

    function applyMatugenColors(): bool {
        if (root.matugenColors) {
            root.applyColorObject(root.matugenColors);
            return true;
        }
        return false;
    }

    function faded(c) {
        return Qt.alpha(c, root.elementOpacity);
    }

    function syncElementOpacity() {
        const themeConfig = Config.peekSetting("theme", {});
        const pct = themeConfig.elementOpacity !== undefined ? Number(themeConfig.elementOpacity) : 100;
        root.blurBackground = themeConfig.blurBackground !== undefined ? Boolean(themeConfig.blurBackground) : false;
        root.blurStyle = themeConfig.blurStyle === "liquid" ? "liquid" : "blur";
        root.glassTone = themeConfig.glassTone === "tinted" ? "tinted" : "clear";
        root.elementOpacity = root.liquidGlass ? root.liquidGlassOpacity : (isNaN(pct) ? 1.0 : Math.max(0, Math.min(1.0, pct / 100.0)));
    }

    function updateColors() {
        let themeConfig = Config.peekSetting("theme", {});

        if (themeConfig.fontFamily !== undefined) {
            root.fontFamily = themeConfig.fontFamily;
        }
        if (themeConfig.borderRadius !== undefined) {
            root.borderRadius = themeConfig.borderRadius;
        }
        root.syncElementOpacity();

        let customColors = themeConfig.colors || themeConfig.palette || (themeConfig.base !== undefined ? themeConfig : null);

        let isMatugen = root.isMatugenTheme();
        let signature = JSON.stringify([isMatugen, themeConfig.mode, themeConfig.schemeType, customColors, themeConfig.wallpaper, Config.peekSetting("wallpaper", "")]);
        let themeChanged = signature !== root._lastThemeSignature;
        root._lastThemeSignature = signature;

        if (isMatugen) {
            root.applyMatugenColors();
            if (typeof Matugen !== "undefined" && typeof Matugen.generate === "function") {
                let skipped = Matugen.takeSuppressedWallpaper();
                if (themeChanged || skipped !== "") {
                    let wp = skipped || themeConfig.wallpaper || Config.peekSetting("wallpaper", "") || Matugen.lastWallpaper || Wallpaper.getWallpaperPath("");
                    Matugen.generate(wp, themeConfig.mode, themeConfig.schemeType);
                }
            }
            root._readInProgress = false;
        } else {
            root._readInProgress = false;
            if (customColors) {
                root.applyColorObject(customColors);
                if (themeChanged && typeof Matugen !== "undefined" && typeof Matugen.generateFromStatic === "function") {
                    Matugen.generateFromStatic(customColors, themeConfig.mode);
                }
            } else {
                themeWatcher.reload();
            }
        }
    }

    function applyColorObject(c) {
        if (!c) return;

        let resolveHex = function(val) {
            if (!val) return "";
            if (typeof val === "string") return val;
            if (typeof val === "object") {
                if (val.hex) return val.hex;
                if (val.color) return val.color;
                if (val.default && val.default.hex) return val.default.hex;
            }
            return val.toString();
        };

        let names = ["base", "mantle", "crust", "surface0", "surface1", "surface2",
                     "overlay0", "overlay1", "overlay2", "text", "subtext0", "subtext1",
                     "blue", "sapphire", "peach", "green", "red", "mauve", "pink",
                     "yellow", "maroon", "teal"];

        let queue = [];
        for (let i = 0; i < names.length; i++) {
            let hexColor = resolveHex(c[names[i]]);
            if (!hexColor) continue;
            let nextColor = Qt.color(hexColor);
            let slot = (names[i] === "text" || names[i] === "subtext0" || names[i] === "subtext1" || names[i] === "overlay0" || names[i] === "overlay1" || names[i] === "overlay2") ? "_" + names[i] : names[i];
            if (root[slot].toString() !== nextColor.toString()) {
                queue.push({ name: slot, value: nextColor });
            }
        }

        root._colorQueue = queue;
        if (queue.length > 0) {
            colorStepTimer.restart();
        }
    }

    function _flushColorQueue() {
        let n = Math.min(root.colorsPerFrame, root._colorQueue.length);
        for (let i = 0; i < n; i++) {
            let item = root._colorQueue[i];
            root[item.name] = item.value;
        }
        root._colorQueue = root._colorQueue.slice(n);
    }

    FrameAnimation {
        id: colorStepTimer
        onTriggered: {
            root._flushColorQueue();
            if (root._colorQueue.length === 0) stop();
        }
    }

    FileView {
        id: matugenColorsWatcher
        path: root.matugenConfigPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let txt = text().trim();
            if (txt !== "") {
                try {
                    let c = JSON.parse(txt);
                    let target = c && c.colors ? c.colors : c;
                    if (target) {
                        root.matugenColors = target;
                        if (root.isMatugenTheme()) {
                            root.applyColorObject(target);
                        }
                    }
                } catch(e) {}
            }
        }
    }

    FileView {
        id: themeWatcher
        path: root.configPath.startsWith("~") ? (Quickshell.env("HOME") ?? "") + root.configPath.slice(1) : root.configPath
        watchChanges: false

        onLoaded: {
            root._readInProgress = false;
            let txt = text().trim();
            if (txt !== "") {
                try {
                    let c = JSON.parse(txt);
                    let target = c && c.colors ? c.colors : c;
                    if (target) {
                        if (root.isMatugenTheme()) {
                            root.matugenColors = target;
                        }
                        root.applyColorObject(target);
                    }
                } catch(e) {}
            }
        }
    }

    Component.onCompleted: {
        root._readInProgress = true;
        root.updateColors();
        root.updateActiveFontLoader();
    }
}
