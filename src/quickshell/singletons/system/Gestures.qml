pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../../"

Item {
    id: root

    property bool _started: false
    property bool _forceNextApply: false
    property string _lastAppliedJson: ""

    readonly property var defaultSettings: ({
        "enabled": true,
        "sensitivity": 1.0,
        "workspaceSwipe": true,
        "workspaceSwipeCreateNew": true,
        "workspaceSwipeDistance": 250,
        "threeFinger": {
            "left": "workspace_next",
            "right": "workspace_prev",
            "up": "none",
            "down": "none",
            "leftCommand": "",
            "rightCommand": "",
            "upCommand": "",
            "downCommand": ""
        },
        "fourFinger": {
            "left": "none",
            "right": "none",
            "up": "volume_up",
            "down": "volume_down",
            "leftCommand": "",
            "rightCommand": "",
            "upCommand": "",
            "downCommand": ""
        }
    })

    readonly property var _allActionCatalog: [
        { id: "none", labelKey: "guide.gestures.actions.none", fallback: "None" },
        { id: "workspace_next", labelKey: "guide.gestures.actions.workspace_next", fallback: "Next workspace" },
        { id: "workspace_prev", labelKey: "guide.gestures.actions.workspace_prev", fallback: "Previous workspace" },
        { id: "volume_up", labelKey: "guide.gestures.actions.volume_up", fallback: "Volume up" },
        { id: "volume_down", labelKey: "guide.gestures.actions.volume_down", fallback: "Volume down" },
        { id: "volume_mute", labelKey: "guide.gestures.actions.volume_mute", fallback: "Toggle audio mute" },
        { id: "mic_mute", labelKey: "guide.gestures.actions.mic_mute", fallback: "Toggle microphone mute" },
        { id: "media_play_pause", labelKey: "guide.gestures.actions.media_play_pause", fallback: "Play / Pause media" },
        { id: "media_next", labelKey: "guide.gestures.actions.media_next", fallback: "Next media track" },
        { id: "media_prev", labelKey: "guide.gestures.actions.media_prev", fallback: "Previous media track" },
        { id: "brightness_up", labelKey: "guide.gestures.actions.brightness_up", fallback: "Brightness up" },
        { id: "brightness_down", labelKey: "guide.gestures.actions.brightness_down", fallback: "Brightness down" },
        { id: "close_window", labelKey: "guide.gestures.actions.close_window", fallback: "Close window" },
        { id: "fullscreen", labelKey: "guide.gestures.actions.fullscreen", fallback: "Toggle fullscreen" },
        { id: "maximize", labelKey: "guide.gestures.actions.maximize", fallback: "Toggle maximize", compositors: ["hyprland"] },
        { id: "toggle_float", labelKey: "guide.gestures.actions.toggle_float", fallback: "Toggle floating" },
        { id: "cycle_next", labelKey: "guide.gestures.actions.cycle_next", fallback: "Focus next window" },
        { id: "cycle_prev", labelKey: "guide.gestures.actions.cycle_prev", fallback: "Focus previous window" },
        { id: "launcher", labelKey: "guide.gestures.actions.launcher", fallback: "Toggle launcher" },
        { id: "clipboard", labelKey: "guide.gestures.actions.clipboard", fallback: "Toggle clipboard" },
        { id: "settings", labelKey: "guide.gestures.actions.settings", fallback: "Toggle settings" },
        { id: "calendar", labelKey: "guide.gestures.actions.calendar", fallback: "Toggle calendar" },
        { id: "system", labelKey: "guide.gestures.actions.system", fallback: "Toggle system panel" },
        { id: "wallpaper", labelKey: "guide.gestures.actions.wallpaper", fallback: "Toggle wallpaper picker" },
        { id: "volume_panel", labelKey: "guide.gestures.actions.volume_panel", fallback: "Toggle volume panel" },
        { id: "screenshot", labelKey: "guide.gestures.actions.screenshot", fallback: "Take screenshot" },
        { id: "lock", labelKey: "guide.gestures.actions.lock", fallback: "Lock screen" },
        { id: "custom", labelKey: "guide.gestures.actions.custom", fallback: "Custom command" }
    ]

    readonly property var actionCatalog: _allActionCatalog.filter(function(item) {
        return !item.compositors || item.compositors.indexOf(Compositor.name) !== -1;
    })

    readonly property bool isSupportedCompositor: Compositor.name === "hyprland" || Compositor.name === "sway"

    function ensureStarted() {
        if (!root._started) {
            root._started = true;
            if (typeof Config !== "undefined" && Config.dataReady) {
                root.scheduleApply(50, true);
            }
        }
    }

    function _mergeFingerGroup(rawGroup, defGroup) {
        let g = (rawGroup && typeof rawGroup === "object") ? rawGroup : {};
        return {
            left: String(g.left !== undefined ? g.left : defGroup.left),
            right: String(g.right !== undefined ? g.right : defGroup.right),
            up: String(g.up !== undefined ? g.up : defGroup.up),
            down: String(g.down !== undefined ? g.down : defGroup.down),
            leftCommand: String(g.leftCommand !== undefined ? g.leftCommand : defGroup.leftCommand),
            rightCommand: String(g.rightCommand !== undefined ? g.rightCommand : defGroup.rightCommand),
            upCommand: String(g.upCommand !== undefined ? g.upCommand : defGroup.upCommand),
            downCommand: String(g.downCommand !== undefined ? g.downCommand : defGroup.downCommand)
        };
    }

    function resolvedSettings() {
        let raw = (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.gestures)
            ? Config.rawSettings.gestures
            : {};
        if (!raw || typeof raw !== "object") raw = {};
        let sens = Number(raw.sensitivity !== undefined ? raw.sensitivity : defaultSettings.sensitivity);
        if (isNaN(sens)) sens = defaultSettings.sensitivity;
        sens = Math.max(0.4, Math.min(2.5, Math.round(sens * 100) / 100));

        let dist = Number(raw.workspaceSwipeDistance !== undefined ? raw.workspaceSwipeDistance : defaultSettings.workspaceSwipeDistance);
        if (isNaN(dist)) dist = defaultSettings.workspaceSwipeDistance;
        dist = Math.max(80, Math.min(800, Math.round(dist)));

        return {
            enabled: raw.enabled !== undefined ? Boolean(raw.enabled) : defaultSettings.enabled,
            sensitivity: sens,
            workspaceSwipe: raw.workspaceSwipe !== undefined ? Boolean(raw.workspaceSwipe) : defaultSettings.workspaceSwipe,
            workspaceSwipeCreateNew: raw.workspaceSwipeCreateNew !== undefined ? Boolean(raw.workspaceSwipeCreateNew) : defaultSettings.workspaceSwipeCreateNew,
            workspaceSwipeDistance: dist,
            threeFinger: _mergeFingerGroup(raw.threeFinger, defaultSettings.threeFinger),
            fourFinger: _mergeFingerGroup(raw.fourFinger, defaultSettings.fourFinger)
        };
    }

    function _luaQuote(str) {
        let s = String(str || "");
        s = s.replace(/\\/g, "\\\\")
             .replace(/"/g, "\\\"")
             .replace(/\n/g, "\\n")
             .replace(/\r/g, "\\r")
             .replace(/\t/g, "\\t");
        return "\"" + s + "\"";
    }

    function _shellQuote(str) {
        return "'" + String(str || "").replace(/'/g, "'\\''") + "'";
    }

    function _shellCommandForAction(actionId, customCmd) {
        switch (actionId) {
        case "volume_up": return "serpantinum volume raise";
        case "volume_down": return "serpantinum volume lower";
        case "volume_mute": return "serpantinum volume mute-toggle";
        case "mic_mute": return "serpantinum volume mic-toggle";
        case "media_play_pause": return "playerctl play-pause";
        case "media_next": return "playerctl next";
        case "media_prev": return "playerctl previous";
        case "brightness_up": return "serpantinum brightness raise";
        case "brightness_down": return "serpantinum brightness lower";
        case "launcher": return "serpantinum msg toggle launcher";
        case "clipboard": return "serpantinum msg toggle clipboard";
        case "settings": return "serpantinum msg toggle settings";
        case "calendar": return "serpantinum msg toggle calendar";
        case "system": return "serpantinum msg toggle system";
        case "wallpaper": return "serpantinum msg toggle wallpaper";
        case "volume_panel": return "serpantinum msg toggle volume";
        case "screenshot": return "serpantinum screenshot";
        case "lock": return "serpantinum lock";
        case "custom": return String(customCmd || "").trim();
        default: return "";
        }
    }

    function _hyprLuaExprForAction(actionId, customCmd) {
        switch (actionId) {
        case "none": return "";
        case "workspace_next": return 'hl.dsp.focus({ workspace = "m+1" })';
        case "workspace_prev": return 'hl.dsp.focus({ workspace = "m-1" })';
        case "close_window": return "hl.dsp.window.close()";
        case "fullscreen": return 'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })';
        case "maximize": return 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })';
        case "toggle_float": return 'hl.dsp.window.float({ action = "toggle" })';
        case "cycle_next": return "hl.dsp.window.cycle_next()";
        case "cycle_prev": return "hl.dsp.window.cycle_next({ prev = true })";
        default: {
            let cmd = _shellCommandForAction(actionId, customCmd);
            return cmd !== "" ? ("hl.dsp.exec_cmd(" + _luaQuote(cmd) + ")") : "";
        }
        }
    }

    function _hyprLangDispatcherForAction(actionId, customCmd) {
        switch (actionId) {
        case "none": return "";
        case "workspace_next": return "workspace, m+1";
        case "workspace_prev": return "workspace, m-1";
        case "close_window": return "killactive, ";
        case "fullscreen": return "fullscreen, 0";
        case "maximize": return "fullscreen, 1";
        case "toggle_float": return "togglefloating, ";
        case "cycle_next": return "cyclenext, ";
        case "cycle_prev": return "cyclenext, prev";
        default: {
            let cmd = _shellCommandForAction(actionId, customCmd);
            return cmd !== "" ? ("exec, " + cmd) : "";
        }
        }
    }

    function _swayCommandForAction(actionId, customCmd) {
        switch (actionId) {
        case "none": return "";
        case "workspace_next": return "workspace next";
        case "workspace_prev": return "workspace prev";
        case "close_window": return "kill";
        case "fullscreen": return "fullscreen toggle";
        case "maximize": return "";
        case "toggle_float": return "floating toggle";
        case "cycle_next": return "focus next";
        case "cycle_prev": return "focus prev";
        default: {
            let cmd = _shellCommandForAction(actionId, customCmd);
            return cmd !== "" ? ("exec " + cmd) : "";
        }
        }
    }

    function _isVolumePair(a, b) {
        return (a === "volume_up" && b === "volume_down") || (a === "volume_down" && b === "volume_up");
    }

    function _isBrightnessPair(a, b) {
        return (a === "brightness_up" && b === "brightness_down") || (a === "brightness_down" && b === "brightness_up");
    }

    function _isWorkspacePair(a, b) {
        return (a === "workspace_next" && b === "workspace_prev") || (a === "workspace_prev" && b === "workspace_next");
    }

    function _nativeWorkspaceInvert(cfg, groups) {
        for (let i = 0; i < groups.length; i++) {
            let g = groups[i].data;
            if (cfg.workspaceSwipe && _isWorkspacePair(g.left, g.right)) {
                return g.left === "workspace_next";
            }
        }
        return true;
    }

    function _usesNativeWorkspaceSwipe(cfg, g, invertSwipe) {
        return Boolean(cfg.workspaceSwipe && _isWorkspacePair(g.left, g.right) && ((g.left === "workspace_next") === invertSwipe));
    }

    function _buildHyprlandLua(cfg) {
        let lines = [];
        lines.push("if _G._serp_gestures then");
        lines.push("  for _, g in ipairs(_G._serp_gestures) do");
        lines.push('    pcall(hl.gesture, { fingers = g.fingers, direction = g.direction, scale = g.scale, action = "unset" })');
        lines.push("  end");
        lines.push("end");
        lines.push("for _, f in ipairs({3, 4}) do");
        lines.push('  for _, d in ipairs({"horizontal", "vertical", "left", "right", "up", "down"}) do');
        lines.push('    pcall(hl.gesture, { fingers = f, direction = d, action = "unset" })');
        lines.push("  end");
        lines.push("end");
        lines.push("_G._serp_gestures = {}");

        if (!cfg.enabled) {
            return lines.join("\n");
        }

        let groups = [
            { fingers: 3, data: cfg.threeFinger },
            { fingers: 4, data: cfg.fourFinger }
        ];

        let invertSwipe = _nativeWorkspaceInvert(cfg, groups);

        let effDistance = Math.max(60, Math.min(1000, Math.round(cfg.workspaceSwipeDistance / cfg.sensitivity)));
        lines.push("hl.config({");
        lines.push("  gestures = {");
        lines.push("    workspace_swipe_distance = " + effDistance + ",");
        lines.push("    workspace_swipe_create_new = " + (cfg.workspaceSwipeCreateNew ? "true" : "false") + ",");
        lines.push("    workspace_swipe_invert = " + (invertSwipe ? "true" : "false") + ",");
        lines.push("  },");
        lines.push("})");

        lines.push("local function _serp_swipe_step(axis, axis_sign, step_px, max_steps, pos_cmd, neg_cmd)");
        lines.push("  local acc = 0");
        lines.push("  local last_ms = 0");
        lines.push("  return {");
        lines.push("    start = function() acc = 0; last_ms = 0 end,");
        lines.push("    update = function(ev)");
        lines.push("      if not ev or not ev.delta then return end");
        lines.push('      local raw = (axis == "y") and ev.delta.y or ev.delta.x');
        lines.push("      acc = acc + (raw * axis_sign)");
        lines.push("      local now = ev.time_ms or 0");
        lines.push("      if acc >= step_px and (now == 0 or now - last_ms >= 20) then");
        lines.push("        local steps = math.min(max_steps, math.floor(acc / step_px))");
        lines.push("        acc = acc - steps * step_px");
        lines.push("        last_ms = now");
        lines.push('        local cmd = string.find(pos_cmd, "%%d") and string.format(pos_cmd, steps) or pos_cmd');
        lines.push("        hl.dispatch(hl.dsp.exec_cmd(cmd))");
        lines.push("      elseif acc <= -step_px and (now == 0 or now - last_ms >= 20) then");
        lines.push("        local steps = math.min(max_steps, math.floor((-acc) / step_px))");
        lines.push("        acc = acc + steps * step_px");
        lines.push("        last_ms = now");
        lines.push('        local cmd = string.find(neg_cmd, "%%d") and string.format(neg_cmd, steps) or neg_cmd');
        lines.push("        hl.dispatch(hl.dsp.exec_cmd(cmd))");
        lines.push("      end");
        lines.push("    end,");
        lines.push("  }");
        lines.push("end");

        lines.push("local function _serp_reg(fingers, dir, action)");
        lines.push("  local ok = pcall(hl.gesture, { fingers = fingers, direction = dir, action = action })");
        lines.push("  if ok then table.insert(_G._serp_gestures, { fingers = fingers, direction = dir }) end");
        lines.push("end");

        let volStepPx = Math.max(2, Math.round(6 / cfg.sensitivity));
        let briStepPx = Math.max(6, Math.round(18 / cfg.sensitivity));
        let volUpFmt = "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ %d%%+";
        let volDownFmt = "wpctl set-volume @DEFAULT_AUDIO_SINK@ %d%%-";
        let briUpCmd = "serpantinum brightness raise";
        let briDownCmd = "serpantinum brightness lower";

        function emitDiscrete(fingers, dir, actionId, customCmd) {
            let expr = _hyprLuaExprForAction(actionId, customCmd);
            if (expr === "") return;
            lines.push("_serp_reg(" + fingers + ", " + _luaQuote(dir) + ", function() hl.dispatch(" + expr + ") end)");
        }

        for (let i = 0; i < groups.length; i++) {
            let f = groups[i].fingers;
            let g = groups[i].data;

            if (_usesNativeWorkspaceSwipe(cfg, g, invertSwipe)) {
                lines.push("_serp_reg(" + f + ', "horizontal", "workspace")');
            } else if (_isVolumePair(g.left, g.right)) {
                let posCmd = g.right === "volume_up" ? volUpFmt : volDownFmt;
                let negCmd = g.left === "volume_up" ? volUpFmt : volDownFmt;
                lines.push("_serp_reg(" + f + ', "left", _serp_swipe_step("x", 1, ' + volStepPx + ", 5, " + _luaQuote(posCmd) + ", " + _luaQuote(negCmd) + "))");
                lines.push("_serp_reg(" + f + ', "right", _serp_swipe_step("x", 1, ' + volStepPx + ", 5, " + _luaQuote(posCmd) + ", " + _luaQuote(negCmd) + "))");
            } else if (_isBrightnessPair(g.left, g.right)) {
                let posCmd = g.right === "brightness_up" ? briUpCmd : briDownCmd;
                let negCmd = g.left === "brightness_up" ? briUpCmd : briDownCmd;
                lines.push("_serp_reg(" + f + ', "left", _serp_swipe_step("x", 1, ' + briStepPx + ", 1, " + _luaQuote(posCmd) + ", " + _luaQuote(negCmd) + "))");
                lines.push("_serp_reg(" + f + ', "right", _serp_swipe_step("x", 1, ' + briStepPx + ", 1, " + _luaQuote(posCmd) + ", " + _luaQuote(negCmd) + "))");
            } else {
                emitDiscrete(f, "left", g.left, g.leftCommand);
                emitDiscrete(f, "right", g.right, g.rightCommand);
            }

            if (_isVolumePair(g.up, g.down)) {
                let posCmd = g.up === "volume_up" ? volUpFmt : volDownFmt;
                let negCmd = g.down === "volume_up" ? volUpFmt : volDownFmt;
                lines.push("_serp_reg(" + f + ', "up", _serp_swipe_step("y", -1, ' + volStepPx + ", 5, " + _luaQuote(posCmd) + ", " + _luaQuote(negCmd) + "))");
                lines.push("_serp_reg(" + f + ', "down", _serp_swipe_step("y", -1, ' + volStepPx + ", 5, " + _luaQuote(posCmd) + ", " + _luaQuote(negCmd) + "))");
            } else if (_isBrightnessPair(g.up, g.down)) {
                let posCmd = g.up === "brightness_up" ? briUpCmd : briDownCmd;
                let negCmd = g.down === "brightness_up" ? briUpCmd : briDownCmd;
                lines.push("_serp_reg(" + f + ', "up", _serp_swipe_step("y", -1, ' + briStepPx + ", 1, " + _luaQuote(posCmd) + ", " + _luaQuote(negCmd) + "))");
                lines.push("_serp_reg(" + f + ', "down", _serp_swipe_step("y", -1, ' + briStepPx + ", 1, " + _luaQuote(posCmd) + ", " + _luaQuote(negCmd) + "))");
            } else {
                emitDiscrete(f, "up", g.up, g.upCommand);
                emitDiscrete(f, "down", g.down, g.downCommand);
            }
        }

        return lines.join("\n");
    }

    function _buildHyprlangBatch(cfg) {
        let cmds = [];
        let fingers = [3, 4];
        let dirs = ["horizontal", "vertical", "left", "right", "up", "down"];
        for (let i = 0; i < fingers.length; i++) {
            for (let j = 0; j < dirs.length; j++) {
                cmds.push("keyword gesture " + fingers[i] + ", " + dirs[j] + ", unset");
            }
        }
        if (!cfg.enabled) return cmds.join(" ; ");

        let groups = [
            { fingers: 3, data: cfg.threeFinger },
            { fingers: 4, data: cfg.fourFinger }
        ];

        let invertSwipe = _nativeWorkspaceInvert(cfg, groups);

        let effDistance = Math.max(60, Math.min(1000, Math.round(cfg.workspaceSwipeDistance / cfg.sensitivity)));
        cmds.push("keyword gestures:workspace_swipe_distance " + effDistance);
        cmds.push("keyword gestures:workspace_swipe_create_new " + (cfg.workspaceSwipeCreateNew ? "true" : "false"));
        cmds.push("keyword gestures:workspace_swipe_invert " + (invertSwipe ? "true" : "false"));

        function addDir(f, dir, actionId, customCmd) {
            let dsp = _hyprLangDispatcherForAction(actionId, customCmd);
            if (dsp !== "") {
                cmds.push("keyword gesture " + f + ", " + dir + ", dispatcher, " + dsp);
            }
        }

        for (let i = 0; i < groups.length; i++) {
            let f = groups[i].fingers;
            let g = groups[i].data;
            if (_usesNativeWorkspaceSwipe(cfg, g, invertSwipe)) {
                cmds.push("keyword gesture " + f + ", horizontal, workspace");
            } else {
                addDir(f, "left", g.left, g.leftCommand);
                addDir(f, "right", g.right, g.rightCommand);
            }
            addDir(f, "up", g.up, g.upCommand);
            addDir(f, "down", g.down, g.downCommand);
        }

        return cmds.join(" ; ");
    }

    function _buildSwayScript(cfg) {
        let cmds = [];
        let fingers = [3, 4];
        let dirs = ["left", "right", "up", "down"];
        for (let i = 0; i < fingers.length; i++) {
            for (let j = 0; j < dirs.length; j++) {
                cmds.push("swaymsg unbindgesture swipe:" + fingers[i] + ":" + dirs[j] + " >/dev/null 2>&1 || true");
            }
        }
        if (cfg.enabled) {
            let groups = [
                { fingers: 3, data: cfg.threeFinger },
                { fingers: 4, data: cfg.fourFinger }
            ];
            for (let i = 0; i < groups.length; i++) {
                let f = groups[i].fingers;
                let g = groups[i].data;
                let dirPairs = [
                    ["left", g.left, g.leftCommand],
                    ["right", g.right, g.rightCommand],
                    ["up", g.up, g.upCommand],
                    ["down", g.down, g.downCommand]
                ];
                for (let j = 0; j < dirPairs.length; j++) {
                    let dir = dirPairs[j][0];
                    let act = dirPairs[j][1];
                    let customCmd = dirPairs[j][2];
                    let swayCmd = _swayCommandForAction(act, customCmd);
                    if (swayCmd !== "") {
                        cmds.push("swaymsg bindgesture " + _shellQuote("swipe:" + f + ":" + dir) + " " + _shellQuote(swayCmd) + " >/dev/null 2>&1 || true");
                    }
                }
            }
        }
        return cmds.join("; ");
    }

    function scheduleApply(delayMs, force) {
        if (force) root._forceNextApply = true;
        applyTimer.interval = (delayMs !== undefined && delayMs > 0) ? delayMs : 150;
        applyTimer.restart();
    }

    function applyNow(force) {
        if (typeof Config !== "undefined" && !Config.dataReady) return;
        let cfg = resolvedSettings();
        let serialized = JSON.stringify(cfg);
        if (!force && !root._forceNextApply && serialized === root._lastAppliedJson) return;
        root._forceNextApply = false;
        root._lastAppliedJson = serialized;

        if (Compositor.name === "hyprland") {
            let lua = _buildHyprlandLua(cfg);
            let batch = _buildHyprlangBatch(cfg);
            let useLua = (typeof Hyprland !== "undefined" && Hyprland.usingLua !== false);
            if (useLua) {
                let shCmd = "hyprctl eval " + _shellQuote(lua) + " >/dev/null 2>&1 || hyprctl --batch " + _shellQuote(batch) + " >/dev/null 2>&1";
                _runCommand(["sh", "-c", shCmd]);
            } else {
                _runCommand(["hyprctl", "--batch", batch]);
            }
        } else if (Compositor.name === "sway") {
            let shCmd = _buildSwayScript(cfg);
            _runCommand(["sh", "-c", shCmd]);
        }
    }

    property var _queuedCmd: null

    function _runCommand(cmd) {
        if (applyProc.running) {
            root._queuedCmd = cmd;
            return;
        }
        applyProc.command = cmd;
        applyProc.running = true;
    }

    Process {
        id: applyProc
        running: false
        onExited: {
            if (root._queuedCmd) {
                let next = root._queuedCmd;
                root._queuedCmd = null;
                applyProc.command = next;
                applyProc.running = true;
            }
        }
    }

    Timer {
        id: applyTimer
        interval: 150
        repeat: false
        onTriggered: root.applyNow(false)
    }

    Connections {
        target: (typeof Config !== "undefined") ? Config : null
        function onDataReadyChanged() {
            if (Config.dataReady) root.scheduleApply(50, true);
        }
        function onRawSettingsChanged() {
            if (Config.dataReady) root.scheduleApply(150, false);
        }
        function onSettingsLoaded() {
            if (Config.dataReady) root.scheduleApply(150, false);
        }
    }

    Connections {
        target: (Compositor.name === "hyprland" && typeof Hyprland !== "undefined") ? Hyprland : null
        function onRawEvent(event) {
            if (!event || !event.name) return;
            if (event.name === "configreloaded") {
                root.scheduleApply(150, true);
            }
        }
    }
}
