{ lib, pkgs, ... }:
with lib;
let
  jsonFreeform = (pkgs.formats.json { }).type;

  freeform = options: types.submodule {
    freeformType = jsonFreeform;
    inherit options;
  };

  mkOpt = type: description: mkOption {
    type = types.nullOr type;
    default = null;
    inherit description;
  };

  generalSubmodule = freeform {
    language = mkOpt types.str "UI language code.";
    avatarPath = mkOpt types.str "Path to the avatar image shown in the shell.";
    wallpaperDir = mkOpt types.str "Directory for wallpapers.";
    workspaceCount = mkOpt types.ints.positive "Default number of workspaces.";
    muteSfx = mkOpt types.bool "Mute UI sound effects.";
    sfxVolume = mkOpt (types.ints.between 0 100) "UI sound effect volume, 0-100.";
    screenshotCaptureOnRelease = mkOpt types.bool "Capture screenshot region immediately on mouse release.";
    weatherInterval = mkOpt types.ints.positive "Minutes between weather refreshes.";
    weatherUnit = mkOpt (types.enum [ "metric" "imperial" "standard" ]) "Units for weather display.";
    quickactions = mkOpt types.bool "Show the quick actions panel.";
    autoUpdate = mkOpt types.bool "Download updates in the background and install them when the shell restarts.";
    location = mkOption {
      type = freeform {
        city = mkOpt types.str "Location city name.";
        timezone = mkOpt types.str "Location timezone, e.g. \"Europe/Berlin\".";
        latitude = mkOpt (types.either types.number types.str) "Latitude coordinate.";
        longitude = mkOpt (types.either types.number types.str) "Longitude coordinate.";
      };
      default = { };
    };
  };

  barSubmodule = freeform {
    position = mkOpt (types.enum [ "left" "right" "top" "bottom" ]) "Which screen edge the bar docks to.";
    monitors = mkOpt (types.listOf types.str) "Monitor output names on which to display the bar. Null or unset shows the bar on all monitors; an empty list hides it on all monitors.";
    width = mkOpt types.ints.positive "Bar thickness in pixels or percentage.";
    opacity = mkOpt (types.ints.between 0 100) "Bar background opacity, 0-100.";
    style = mkOpt (types.enum [ "solid" "fill" "modular" ]) "Bar visual style.";
    distinctPills = mkOpt types.bool "Render distinct background pills for bar modules in solid/fill style.";
    centerByEdges = mkOpt types.bool "Keep equal margins on both ends of the bar instead of centering by the middle module.";
    autohide = mkOpt types.bool "Auto-hide the bar when not in use.";
    autohideTimeout = mkOpt types.ints.positive "Milliseconds of inactivity before the bar autohides.";
    workspaceCount = mkOpt types.ints.positive "Number of workspace indicators to show.";
    hideEmptyWorkspaces = mkOpt types.bool "Hide unoccupied workspace indicators in the bar.";
    workspacesStyle = mkOpt (types.enum [ "pills" "numbers" "pacman" "morph" "trace" "christmas" ]) "Workspace module display style.";
    timeStyle = mkOpt (types.enum [ "classic" "material" "badge" "pill" "christmas" ]) "Time module display style.";
    timeShowDate = mkOpt types.bool "Display date text alongside clock in time module.";
    visBarCount = mkOpt (types.ints.between 4 32) "Number of visualizer frequency bars.";
    visAlignment = mkOpt (types.enum [ "center" "left" "right" "top" "bottom" ]) "Visualizer alignment within the bar.";
    visContinuous = mkOpt types.bool "Render the visualizer as a continuous wave instead of discrete bars.";
    sysmonStyle = mkOpt (types.enum [ "wave" "circle" "christmas" ]) "System monitor display style.";
    sysmonLineThickness = mkOpt (types.numbers.between 1 5) "Line thickness of the system monitor rings (wave and circle styles).";
    sysmonStats = mkOpt (types.listOf (types.enum [ "cpu" "ram" "temp" "disk" ])) "Resource metrics shown by the system monitor.";
    wellbeingStyle = mkOpt (types.enum [ "pill" "text" "circle" "wave" ]) "Screen time module display style.";
    wellbeingLineThickness = mkOpt (types.numbers.between 1 5) "Line thickness of the wellbeing ring (circle and wave styles).";
    wellbeingShowTime = mkOpt types.bool "Show today's screen time next to the wellbeing icon.";
    batStyle = mkOpt (types.enum [ "classic" "minimal" "text" "button" "christmas" ]) "Battery module display style.";
    batShowPercent = mkOpt types.bool "Show the battery charge percentage.";
    batShowIcon = mkOpt types.bool "Show the battery icon.";
    wifiStyle = mkOpt (types.enum [ "button" "text" "christmas" ]) "Network module display style.";
    wifiShowIcon = mkOpt types.bool "Show the network signal icon.";
    wifiShowName = mkOpt types.bool "Show the connected network name.";
    btStyle = mkOpt (types.enum [ "button" "text" "christmas" ]) "Bluetooth module display style.";
    btShowIcon = mkOpt types.bool "Show the Bluetooth status icon.";
    btShowName = mkOpt types.bool "Show the connected Bluetooth device name.";
    volStyle = mkOpt (types.enum [ "button" "text" "circle" "wave" "christmas" ]) "Volume module display style.";
    volShowIcon = mkOpt types.bool "Show the volume speaker icon.";
    volShowPercent = mkOpt types.bool "Show the volume percentage.";
    volLineThickness = mkOpt (types.numbers.between 1 5) "Line thickness of the volume ring (circle and wave styles).";
    micStyle = mkOpt (types.enum [ "button" "text" "circle" "wave" "christmas" ]) "Microphone module display style.";
    micShowIcon = mkOpt types.bool "Show the microphone icon.";
    micShowPercent = mkOpt types.bool "Show the microphone volume percentage.";
    micLineThickness = mkOpt (types.numbers.between 1 5) "Line thickness of the microphone ring (circle and wave styles).";
    kbStyle = mkOpt (types.enum [ "button" "text" "christmas" ]) "Keyboard layout module display style.";
    kbShowIcon = mkOpt types.bool "Show the keyboard layout icon.";
    mediaInfoMode = mkOpt (types.enum [ "duration" "author" ]) "Secondary line of the media module: song duration or author.";
    mediaWidth = mkOpt (types.ints.between 80 400) "Width of the media module text area on top and bottom bars, in pixels.";
    mediaShowIcon = mkOpt types.bool "Show the album art or music icon in the media module.";
    mediaShowControls = mkOpt types.bool "Show the previous, play and next buttons in the media module.";
    mediaHideWhenIdle = mkOpt types.bool "Hide the media module while nothing is playing.";
    mediaStyle = mkOpt (types.enum [ "classic" "ambient" "christmas" "mini" ]) "Media module display style.";
    mediaShowTime = mkOpt types.bool "Show the playback time in the mini media style. The album art stays visible when this is off.";
    mediaTimeMode = mkOpt (types.enum [ "elapsed" "remaining" ]) "Time shown by the mini media style: time passed or time left.";
    weatherStyle = mkOpt (types.enum [ "default" "christmas" ]) "Weather module display style.";
    weatherShowIcon = mkOpt types.bool "Show the weather condition icon next to the temperature.";
    dockApps = mkOpt (types.listOf (types.attrsOf types.anything)) "Pinned applications displayed in the bar dock module.";
    dockIconsOnly = mkOpt types.bool "Hide the background tile behind each app icon in the bar dock.";
    dockEnableScrolling = mkOpt types.bool "Limit visible items and allow scrolling in the bar dock.";
    dockVisibleElements = mkOpt (types.ints.between 1 20) "Number of bar dock items visible at the same time when scrolling is enabled.";
    dockFocusRunning = mkOpt types.bool "Focus an existing window instead of launching a new instance when clicking a bar dock app.";
    dockShowRunningIndicators = mkOpt types.bool "Show running dot or pill indicators on open bar dock apps.";
    dockShowRunningApps = mkOpt types.bool "Display unpinned running applications in the bar dock.";
    dockRunningScope = mkOpt (types.enum [ "auto" "all" "output" "workspace" ]) "Filter running windows displayed and controlled by the bar dock.";
    groupColors = mkOpt (types.attrsOf types.str) "Hex accent colors keyed by grouped module pill ID, e.g. { g_sysmon = \"#ffb59c\"; }.";
    time = mkOption {
      type = freeform {
        format = mkOpt types.str ''Clock format, e.g. "HH:mm:ss".'';
      };
      default = { };
    };
    modules = mkOption {
      type = freeform {
        left = mkOpt (types.listOf (types.either types.str (types.listOf types.str))) "Modules in the left bar section.";
        center = mkOpt (types.listOf (types.either types.str (types.listOf types.str))) "Modules in the center bar section.";
        right = mkOpt (types.listOf (types.either types.str (types.listOf types.str))) "Modules in the right bar section.";
      };
      default = { };
      description = ''
        Which modules render in each bar section, in order. An entry
        is either a bare module name ("workspaces") or a nested list
        to cluster icons together.
      '';
    };
  };

  dockSubmodule = freeform {
    enabled = mkOpt types.bool "Enable floating application dock.";
    position = mkOpt (types.enum [ "bottom" "top" "left" "right" ]) "Screen edge to anchor the dock.";
    onTop = mkOpt types.bool "Keep dock on top of application windows.";
    elementSize = mkOpt types.ints.positive "Dimension of individual app buttons in pixels.";
    floating = mkOpt types.bool "Detach dock from screen edge with rounded corners.";
    opacity = mkOpt (types.ints.between 0 100) "Dock background opacity, 0-100.";
    exclusive = mkOpt types.bool "Prevent windows from taking space occupied by the dock.";
    exclusiveMode = mkOpt types.bool "Alias for exclusive.";
    autohide = mkOpt types.bool "Hide dock when not hovering over screen edge.";
    smartAutohide = mkOpt types.bool "Auto-hide dock only when windows are open.";
    autohideTimeout = mkOpt types.ints.positive "Duration in milliseconds before hiding dock.";
    editing = mkOpt types.bool "Whether dock is in editing mode.";
    apps = mkOpt (types.listOf jsonFreeform) "List of configured applications pinned to the dock.";
    overrideBoundsCorrection = mkOpt types.bool "Override out-of-screen-bounds size correction.";
    enableScrolling = mkOpt types.bool "Enable element scrolling on the dock.";
    visibleElements = mkOpt types.ints.positive "Number of visible dock elements when scrolling is enabled.";
    hoverScale = mkOpt types.ints.positive "Hover magnification percentage (e.g. 120).";
    cascadeScale = mkOpt types.bool "Cascading magnification on neighboring icons.";
    iconsOnly = mkOpt types.bool "Hide the box behind each app, leaving only the icon.";
    focusRunning = mkOpt types.bool "Clicking a running application focuses its existing window.";
    showRunningIndicators = mkOpt types.bool "Show indicator dots beneath running applications.";
    showRunningApps = mkOpt types.bool "Automatically add unpinned running applications to the dock.";
    runningScope = mkOpt (types.enum [ "auto" "workspace" "all" ]) "Which running applications the dock lists.";
  };

  launcherSubmodule = freeform {
    position = mkOpt (types.enum [ "top" "bottom" "left" "right" "center" ]) "Screen position for the application launcher.";
    width = mkOpt types.ints.positive "Width of the launcher window in pixels.";
    itemCount = mkOpt types.ints.positive "Number of search results displayed simultaneously.";
    terminalCommand = mkOpt types.str "Terminal execution prefix command.";
    smartRanking = mkOpt types.bool "Rank apps and widgets by usage frequency and recency.";
  };

  osdSubmodule = freeform {
    horizontalPosition = mkOpt (types.ints.between 0 100) "Horizontal position percentage across the screen.";
    verticalPosition = mkOpt (types.ints.between 0 100) "Vertical position percentage across the screen.";
    orientation = mkOpt (types.enum [ "horizontal" "vertical" ]) "Orientation of OSD bar.";
    showCapsLock = mkOpt types.bool "Show OSD notification on Caps Lock toggle.";
    showNumLock = mkOpt types.bool "Show OSD notification on Num Lock toggle.";
    showAirplane = mkOpt types.bool "Show OSD notification on Airplane mode toggle.";
    showKeyboardLayout = mkOpt types.bool "Show OSD notification on keyboard layout switch.";
    attachToBar = mkOpt types.bool "Snap OSD popups to the status bar in solid or fill mode.";
  };

  widgetsSubmodule = freeform {
    hideBarInRedactor = mkOpt types.bool "Automatically hide the bar when editing widgets in redactor mode.";
  };

  themeSubmodule = freeform {
    fontFamily = mkOpt types.str "UI font family.";
    borderRadius = mkOpt types.ints.unsigned "Corner radius used across the shell, in pixels.";
    activePreset = mkOpt types.str "Name of the active theme preset.";
    matugen = mkOpt types.bool "Auto-generate colors from the current wallpaper.";
    mode = mkOpt types.str "Color scheme mode (dark or light).";
    schemeType = mkOpt types.str "Matugen scheme type.";
    apps = mkOpt (types.listOf types.str) "Apps recolored with the shell palette (ids from the App theming page).";
    colors = mkOption {
      type = types.attrsOf types.str;
      default = { };
      description = "Catppuccin-shaped hex palette (base, crust, mantle, text, surface0..2, ...). Any key name is accepted.";
    };
  };

  inputsSubmodule = freeform {
    passwordReveal = mkOpt types.bool "Show a reveal toggle inside password fields.";
  };

  gestureFingerGroupSubmodule = freeform {
    left = mkOpt types.str "Action ID triggered on left swipe.";
    right = mkOpt types.str "Action ID triggered on right swipe.";
    up = mkOpt types.str "Action ID triggered on up swipe.";
    down = mkOpt types.str "Action ID triggered on down swipe.";
    leftCommand = mkOpt types.str "Custom shell command when left swipe is set to \"custom\".";
    rightCommand = mkOpt types.str "Custom shell command when right swipe is set to \"custom\".";
    upCommand = mkOpt types.str "Custom shell command when up swipe is set to \"custom\".";
    downCommand = mkOpt types.str "Custom shell command when down swipe is set to \"custom\".";
  };

  gesturesSubmodule = freeform {
    enabled = mkOpt types.bool "Enable dynamic touchpad swipe gestures.";
    sensitivity = mkOpt (types.numbers.between 0.4 2.5) "Sensitivity multiplier for touchpad swipe gestures.";
    workspaceSwipe = mkOpt types.bool "Use smooth 1:1 workspace swiping when left and right are bound to workspace switching (Hyprland).";
    workspaceSwipeCreateNew = mkOpt types.bool "Create a new empty workspace when swiping past the last workspace (Hyprland).";
    workspaceSwipeDistance = mkOpt (types.ints.between 80 800) "Travel distance in pixels required to complete a 1:1 workspace swipe (Hyprland).";
    threeFinger = mkOption {
      type = gestureFingerGroupSubmodule;
      default = { };
      description = "Actions for three-finger touchpad swipes.";
    };
    fourFinger = mkOption {
      type = gestureFingerGroupSubmodule;
      default = { };
      description = "Actions for four-finger touchpad swipes.";
    };
  };

  idleActionSubmodule = freeform {
    id = mkOpt types.str "Identifier for this idle action.";
    name = mkOpt types.str "Display name for this idle action.";
    desc = mkOpt types.str "Description of this idle action.";
    enabled = mkOpt types.bool "Whether this idle action is active.";
    timeout = mkOpt types.ints.positive "Seconds of inactivity before this action fires.";
    respectInhibitors = mkOpt types.bool "Skip this action while an idle inhibitor is held.";
    mprisInhibit = mkOpt types.bool "Also suppress this action while media is playing.";
    command = mkOpt types.str "Custom command instead of the built-in action. Empty uses the default.";
    beforeCommand = mkOpt types.str "Command executed right before the action triggers.";
    resumeCommand = mkOpt types.str "Command to run when returning from this action.";
    warningTimeout = mkOpt types.ints.unsigned "Seconds of warning before the action fires, 0 disables it.";
    warningCommand = mkOpt types.str "Offset command to execute when the warning period begins.";
    isCustom = mkOpt types.bool "Whether this action is user-created.";
  };

  idleSubmodule = freeform {
    enabled = mkOpt types.bool "Master switch for the idle system.";
    manualInhibit = mkOpt types.bool "Whether manually toggling \"inhibit idle\" is exposed to the user.";
    actions = mkOption {
      type = freeform {
        dim = mkOption { type = idleActionSubmodule; default = { }; };
        dpms = mkOption { type = idleActionSubmodule; default = { }; };
        lock = mkOption { type = idleActionSubmodule; default = { }; };
        suspend = mkOption { type = idleActionSubmodule; default = { }; };
      };
      default = { };
    };
    customActions = mkOpt (types.listOf jsonFreeform) "Extra idle actions beyond the four built-in ones.";
  };

  notificationsSubmodule = freeform {
    dnd = mkOpt types.bool "Do Not Disturb - suppress notification popups.";
    position = mkOpt (types.either (types.enum [ "top right" "top center" "top left" "bottom right" "bottom center" "bottom left" "custom" ]) types.str) "Corner or edge of the screen notifications appear in.";
    horizontalPosition = mkOpt (types.ints.between 0 100) "Horizontal position percentage across the screen.";
    verticalPosition = mkOpt (types.ints.between 0 100) "Vertical position percentage across the screen.";
    sound = mkOpt types.bool "Play a sound on incoming notifications.";
    soundFile = mkOpt types.str "Path to the notification sound file.";
    showEmptyGraphic = mkOpt types.bool "Show an image in the notification center when notification history is clear.";
    emptyGraphicPath = mkOpt types.str "Absolute path to a custom image for the empty notification center; empty uses the bundled sleeping cat.";
    timeoutLow = mkOpt types.ints.unsigned "Seconds low urgency popups stay on screen (0 = never expire).";
    timeoutNormal = mkOpt types.ints.unsigned "Seconds normal urgency popups stay on screen (0 = never expire).";
    timeoutCritical = mkOpt types.ints.unsigned "Seconds critical urgency popups stay on screen (0 = never expire).";
    overrideAppTimeouts = mkOpt types.bool "Ignore timeouts requested by apps and always use the configured per-urgency timeouts.";
  };

  monitorSubmodule = freeform {
    enabled = mkOpt types.bool "Whether this output is used by the shell.";
    powerEnabled = mkOpt types.bool "Whether the monitor output display is powered on.";
    scale = mkOpt (types.either types.int types.float) "Display scale factor.";
    auto = mkOpt types.bool "Let Serpantinum auto-manage this output instead of using the fields above.";
    temperature = mkOpt types.int "Colour-temperature override for this output.";
  };

  displaySubmodule = freeform {
    monitors = mkOption {
      type = types.attrsOf monitorSubmodule;
      default = { };
      description = ''Per-monitor overrides keyed by output name, e.g. "eDP-1" or "DP-2".'';
    };
  };

in
{
  settingsSubmodule = freeform {
    general = mkOption { type = generalSubmodule; default = { }; };
    bar = mkOption { type = barSubmodule; default = { }; };
    dock = mkOption { type = dockSubmodule; default = { }; };
    launcher = mkOption { type = launcherSubmodule; default = { }; };
    osd = mkOption { type = osdSubmodule; default = { }; };
    widgets = mkOption { type = widgetsSubmodule; default = { }; };
    theme = mkOption { type = themeSubmodule; default = { }; };
    idle = mkOption { type = idleSubmodule; default = { }; };
    inputs = mkOption { type = inputsSubmodule; default = { }; };
    gestures = mkOption { type = gesturesSubmodule; default = { }; };
    notifications = mkOption { type = notificationsSubmodule; default = { }; };
    display = mkOption { type = displaySubmodule; default = { }; };
    wallpaperDir = mkOpt types.str ''
      Directory Serpantinum reads wallpapers from.
    '';
    wallpaper_dir = mkOpt types.str ''
      Alias for wallpaperDir.
    '';
  };
}
