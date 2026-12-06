import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../"
import "../reusables"
import "../reusables/buttons"
import "../reusables/guide"

GuideTab {
    id: gesturesTabRoot

    ConfigSection {
        id: gesturesCfg
        section: "gestures"
        defaults: Gestures.defaultSettings
    }

    readonly property var cfg: gesturesCfg.values
    readonly property bool gesturesEnabled: cfg.enabled !== undefined ? Boolean(cfg.enabled) : true
    readonly property real sensitivity: {
        let s = Number(cfg.sensitivity !== undefined ? cfg.sensitivity : 1.0);
        return isNaN(s) ? 1.0 : Math.max(0.4, Math.min(2.5, s));
    }
    readonly property bool workspaceSwipe: cfg.workspaceSwipe !== undefined ? Boolean(cfg.workspaceSwipe) : true
    readonly property bool workspaceSwipeCreateNew: cfg.workspaceSwipeCreateNew !== undefined ? Boolean(cfg.workspaceSwipeCreateNew) : true
    readonly property int workspaceSwipeDistance: {
        let d = Number(cfg.workspaceSwipeDistance !== undefined ? cfg.workspaceSwipeDistance : 250);
        return isNaN(d) ? 250 : Math.max(80, Math.min(800, Math.round(d)));
    }
    readonly property bool isHyprland: Compositor.name === "hyprland"
    readonly property bool isSupported: Gestures.isSupportedCompositor

    readonly property var actionLabels: {
        let _lang = I18n.currentLang;
        let out = [];
        let cat = Gestures.actionCatalog;
        for (let i = 0; i < cat.length; i++) {
            out.push(I18n.t(cat[i].labelKey, cat[i].fallback));
        }
        return out;
    }

    property var openDropdowns: []

    function actionIndex(actionId) {
        let cat = Gestures.actionCatalog;
        for (let i = 0; i < cat.length; i++) {
            if (cat[i].id === actionId) return i;
        }
        return 0;
    }

    function actionIdAt(index) {
        let cat = Gestures.actionCatalog;
        if (index >= 0 && index < cat.length) return cat[index].id;
        return "none";
    }

    function fingerGroup(groupKey) {
        let defGroup = Gestures.defaultSettings[groupKey] || {};
        let rawGroup = (cfg && cfg[groupKey] && typeof cfg[groupKey] === "object") ? cfg[groupKey] : {};
        return Object.assign({}, defGroup, rawGroup);
    }

    function fingerAction(groupKey, dir) {
        let g = fingerGroup(groupKey);
        return String(g[dir] !== undefined ? g[dir] : "none");
    }

    function fingerCustomCommand(groupKey, dir) {
        let g = fingerGroup(groupKey);
        let key = dir + "Command";
        return String(g[key] !== undefined ? g[key] : "");
    }

    function setFingerProp(groupKey, key, value) {
        let nextGroup = fingerGroup(groupKey);
        if (nextGroup[key] === value) return;
        nextGroup[key] = value;
        gesturesCfg.set(groupKey, nextGroup);
    }

    function resetDefaults() {
        let defs = Gestures.defaultSettings;
        gesturesCfg.setMany({
            "enabled": defs.enabled,
            "sensitivity": defs.sensitivity,
            "workspaceSwipe": defs.workspaceSwipe,
            "workspaceSwipeCreateNew": defs.workspaceSwipeCreateNew,
            "workspaceSwipeDistance": defs.workspaceSwipeDistance,
            "threeFinger": Object.assign({}, defs.threeFinger),
            "fourFinger": Object.assign({}, defs.fourFinger)
        });
    }

    onVisibleChanged: {
        if (!visible) {
            gesturesCfg.flush();
            for (let i = 0; i < openDropdowns.length; i++) {
                try {
                    if (openDropdowns[i] && openDropdowns[i].isOpen) openDropdowns[i].closePopup();
                } catch (e) {}
            }
        }
    }

    component SwipeDirectionRow: SettingsGroup {
        id: dirGroup
        required property string groupKey
        required property string fingerSlug
        required property string direction
        required property string rowTitle
        required property string rowDescription
        required property string rowIcon
        required property string sectionTitle

        readonly property string currentAction: gesturesTabRoot.fingerAction(groupKey, direction)
        readonly property string currentCommand: gesturesTabRoot.fingerCustomCommand(groupKey, direction)
        readonly property bool isCustom: currentAction === "custom"

        rootObj: gesturesTabRoot.rootObj
        settingId: "gestures_" + fingerSlug + "_" + direction
        section: dirGroup.sectionTitle
        searchKeywords: "gesture touchpad swipe " + fingerSlug + " " + direction + " " + currentAction + " fingers trackpad"
        icon: dirGroup.rowIcon
        title: dirGroup.rowTitle
        description: dirGroup.rowDescription
        expanded: dirGroup.isCustom
        forceOpen: customCmdRow.tempVisible

        Dropdown {
            id: actionDropdown
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: rootObj.s(210)
            implicitHeight: rootObj.s(32)
            options: gesturesTabRoot.actionLabels
            currentIndex: gesturesTabRoot.actionIndex(dirGroup.currentAction)
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface0
            hoverColor: ThemeBackend.surface1
            dropdownColor: ThemeBackend.surface0
            borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
            textColor: ThemeBackend.text
            activeTextColor: ThemeBackend.crust
            cornerRadius: ThemeBackend.borderRadius
            fontPixelSize: rootObj.s(11)

            Component.onCompleted: {
                let list = gesturesTabRoot.openDropdowns.slice();
                list.push(actionDropdown);
                gesturesTabRoot.openDropdowns = list;
            }
            Component.onDestruction: {
                let list = gesturesTabRoot.openDropdowns.filter(d => d !== actionDropdown);
                gesturesTabRoot.openDropdowns = list;
            }

            onSelected: function(index, value) {
                let actId = gesturesTabRoot.actionIdAt(index);
                gesturesTabRoot.setFingerProp(dirGroup.groupKey, dirGroup.direction, actId);
            }
        }

        subSettings: [
            SettingsRow {
                id: customCmdRow
                property bool tempVisible: false
                rootObj: gesturesTabRoot.rootObj
                settingId: "gestures_" + dirGroup.fingerSlug + "_" + dirGroup.direction + "_command"
                section: dirGroup.sectionTitle
                searchKeywords: "custom command shell script gesture " + dirGroup.fingerSlug + " " + dirGroup.direction
                icon: "󰆍"
                iconSize: 28
                iconFontSize: 14
                baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                title: I18n.t("guide.gestures.custom_command.title", "Custom command")
                description: I18n.t("guide.gestures.custom_command.desc", "Shell command to run when this swipe triggers")
                titlePixelSize: 12
                descriptionPixelSize: 10
                verticalPadding: rootObj.s(10)

                Input {
                    id: cmdInput
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    implicitWidth: rootObj.s(260)
                    implicitHeight: rootObj.s(30)
                    text: dirGroup.currentCommand
                    placeholderText: I18n.t("guide.gestures.custom_command.placeholder", "e.g. kitty or wpctl ...")
                    baseColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)

                    onAccepted: function(finalText) {
                        let val = typeof finalText === "string" ? finalText : text;
                        gesturesTabRoot.setFingerProp(dirGroup.groupKey, dirGroup.direction + "Command", val);
                    }
                    onHasFocusChanged: {
                        if (!hasFocus) {
                            gesturesTabRoot.setFingerProp(dirGroup.groupKey, dirGroup.direction + "Command", text);
                        }
                    }
                }
            }
        ]
    }

    GuideScrollView {
        rootObj: gesturesTabRoot.rootObj
        spacing: rootObj.s(8)

        SettingsBlob {
            visible: !gesturesTabRoot.isSupported

            SettingsRow {
                rootObj: gesturesTabRoot.rootObj
                searchable: false
                icon: "󰀨"
                iconAccentColor: Qt.alpha(ThemeBackend.peach, 0.2)
                iconTextColor: ThemeBackend.peach
                title: I18n.t("guide.gestures.unsupported.title", "Compositor handles gestures natively")
                description: I18n.t(
                    "guide.gestures.unsupported.desc",
                    "Dynamic touchpad swipe bindings are supported on Hyprland and Sway. Your current compositor (" + Compositor.name + ") manages gestures internally."
                )
                wrapText: true
            }
        }

        SettingsBlob {
            SettingsRow {
                rootObj: gesturesTabRoot.rootObj
                settingId: "gestures_enabled"
                searchKeywords: "gestures touchpad trackpad swipe enable disable laptop fingers"
                icon: "󰟸"
                title: I18n.t("guide.gestures.enabled.title", "Enable touchpad gestures")
                description: I18n.t("guide.gestures.enabled.desc", "Configure multi-finger touchpad swipe actions for workspaces, volume, and shortcuts")

                Toggle {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    checked: gesturesTabRoot.gesturesEnabled
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface1
                    handleColor: ThemeBackend.crust
                    handleOffColor: ThemeBackend.text
                    onToggled: function(c) { gesturesCfg.set("enabled", c); }
                }
            }

            SettingsRow {
                rootObj: gesturesTabRoot.rootObj
                settingId: "gestures_sensitivity"
                searchKeywords: "gesture sensitivity speed threshold swipe distance"
                icon: "󰍽"
                title: I18n.t("guide.gestures.sensitivity.title", "Gesture sensitivity")
                description: I18n.t("guide.gestures.sensitivity.desc", "Adjust swipe responsiveness for continuous volume and workspace gestures")
                enabled: gesturesTabRoot.gesturesEnabled
                opacity: gesturesTabRoot.gesturesEnabled ? 1.0 : 0.45

                Draggable {
                    id: sensitivitySlider
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    Layout.rightMargin: rootObj.s(8)
                    implicitWidth: rootObj.s(180)
                    implicitHeight: rootObj.s(18)
                    from: 50
                    to: 200
                    stepSize: 5
                    defaultValue: 100
                    showValueBubble: true
                    valueFormatter: function(v) { return Math.round(v) + "%" }
                    value: Math.round(gesturesTabRoot.sensitivity * 100)
                    backgroundColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    handleColor: ThemeBackend.text
                    handleBorderColor: ThemeBackend.mantle
                    onMoved: function(val) {
                        let nextSens = Math.round(val) / 100.0;
                        if (Math.abs(gesturesTabRoot.sensitivity - nextSens) > 0.001) {
                            gesturesCfg.setDebounced("sensitivity", nextSens, 150);
                        }
                    }
                    onDragFinished: {
                        gesturesCfg.flush();
                    }
                }
            }

            SettingsRow {
                visible: gesturesTabRoot.isHyprland
                rootObj: gesturesTabRoot.rootObj
                settingId: "gestures_workspace_swipe"
                searchKeywords: "workspace swipe 1:1 smooth animation touchpad hyprland"
                icon: "󰍹"
                title: I18n.t("guide.gestures.workspace_swipe.title", "Smooth 1:1 workspace swipe")
                description: I18n.t("guide.gestures.workspace_swipe.desc", "Follow finger movement 1:1 when left and right swipes are set to switch workspaces")
                enabled: gesturesTabRoot.gesturesEnabled
                opacity: gesturesTabRoot.gesturesEnabled ? 1.0 : 0.45

                Toggle {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    checked: gesturesTabRoot.workspaceSwipe
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface1
                    handleColor: ThemeBackend.crust
                    handleOffColor: ThemeBackend.text
                    onToggled: function(c) { gesturesCfg.set("workspaceSwipe", c); }
                }
            }

            SettingsRow {
                visible: gesturesTabRoot.isHyprland && gesturesTabRoot.workspaceSwipe
                rootObj: gesturesTabRoot.rootObj
                settingId: "gestures_workspace_create_new"
                searchKeywords: "workspace swipe create new empty end"
                icon: "󰐕"
                title: I18n.t("guide.gestures.workspace_create_new.title", "Create new workspace on swipe")
                description: I18n.t("guide.gestures.workspace_create_new.desc", "Swiping past the last workspace creates a new empty workspace")
                enabled: gesturesTabRoot.gesturesEnabled
                opacity: gesturesTabRoot.gesturesEnabled ? 1.0 : 0.45

                Toggle {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    checked: gesturesTabRoot.workspaceSwipeCreateNew
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface1
                    handleColor: ThemeBackend.crust
                    handleOffColor: ThemeBackend.text
                    onToggled: function(c) { gesturesCfg.set("workspaceSwipeCreateNew", c); }
                }
            }

            SettingsRow {
                visible: gesturesTabRoot.isHyprland && gesturesTabRoot.workspaceSwipe
                rootObj: gesturesTabRoot.rootObj
                settingId: "gestures_workspace_distance"
                searchKeywords: "workspace swipe distance pixels travel threshold"
                icon: "󰘖"
                title: I18n.t("guide.gestures.workspace_distance.title", "Workspace swipe distance")
                description: I18n.t("guide.gestures.workspace_distance.desc", "Travel distance in pixels required to complete a workspace swipe")
                enabled: gesturesTabRoot.gesturesEnabled
                opacity: gesturesTabRoot.gesturesEnabled ? 1.0 : 0.45

                NumberSelector {
                    id: distanceSelector
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    implicitWidth: rootObj.s(150)
                    implicitHeight: rootObj.s(32)
                    from: 80
                    to: 600
                    stepSize: 10
                    decimals: 0
                    suffix: "px"
                    value: gesturesTabRoot.workspaceSwipeDistance
                    baseColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    buttonColor: ThemeBackend.surface1
                    buttonTextColor: ThemeBackend.text
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontFamily: ThemeBackend.fontFamily
                    fontPixelSize: rootObj.s(11)
                    onValueChanged: function(val) {
                        let num = (typeof val === "number" && !isNaN(val)) ? val : value;
                        let rounded = Math.round(num);
                        if (!isNaN(rounded) && rounded >= 80 && rounded <= 600 && gesturesTabRoot.workspaceSwipeDistance !== rounded) {
                            gesturesCfg.setDebounced("workspaceSwipeDistance", rounded, 150);
                        }
                    }
                    onTriggered: {
                        gesturesCfg.set("workspaceSwipeDistance", Math.round(distanceSelector.value));
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: rootObj.s(4)
            enabled: gesturesTabRoot.gesturesEnabled
            opacity: gesturesTabRoot.gesturesEnabled ? 1.0 : 0.45

            Text {
                Layout.leftMargin: rootObj.s(6)
                Layout.topMargin: rootObj.s(4)
                text: I18n.t("guide.gestures.three_finger.title", "Three-finger swipes")
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(12)
                font.bold: true
                color: ThemeBackend.subtext1
            }

            SettingsBlob {
                SwipeDirectionRow {
                    groupKey: "threeFinger"
                    fingerSlug: "three_finger"
                    direction: "left"
                    rowIcon: "󰁍"
                    sectionTitle: I18n.t("guide.gestures.three_finger.title", "Three-finger swipes")
                    rowTitle: I18n.t("guide.gestures.direction.left.title", "Swipe left")
                    rowDescription: I18n.t("guide.gestures.three_finger.left.desc", "Action for a three-finger swipe left on the touchpad")
                }
                SwipeDirectionRow {
                    groupKey: "threeFinger"
                    fingerSlug: "three_finger"
                    direction: "right"
                    rowIcon: "󰁔"
                    sectionTitle: I18n.t("guide.gestures.three_finger.title", "Three-finger swipes")
                    rowTitle: I18n.t("guide.gestures.direction.right.title", "Swipe right")
                    rowDescription: I18n.t("guide.gestures.three_finger.right.desc", "Action for a three-finger swipe right on the touchpad")
                }
                SwipeDirectionRow {
                    groupKey: "threeFinger"
                    fingerSlug: "three_finger"
                    direction: "up"
                    rowIcon: "󰁝"
                    sectionTitle: I18n.t("guide.gestures.three_finger.title", "Three-finger swipes")
                    rowTitle: I18n.t("guide.gestures.direction.up.title", "Swipe up")
                    rowDescription: I18n.t("guide.gestures.three_finger.up.desc", "Action for a three-finger swipe up on the touchpad")
                }
                SwipeDirectionRow {
                    groupKey: "threeFinger"
                    fingerSlug: "three_finger"
                    direction: "down"
                    rowIcon: "󰁅"
                    sectionTitle: I18n.t("guide.gestures.three_finger.title", "Three-finger swipes")
                    rowTitle: I18n.t("guide.gestures.direction.down.title", "Swipe down")
                    rowDescription: I18n.t("guide.gestures.three_finger.down.desc", "Action for a three-finger swipe down on the touchpad")
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: rootObj.s(4)
            enabled: gesturesTabRoot.gesturesEnabled
            opacity: gesturesTabRoot.gesturesEnabled ? 1.0 : 0.45

            Text {
                Layout.leftMargin: rootObj.s(6)
                Layout.topMargin: rootObj.s(4)
                text: I18n.t("guide.gestures.four_finger.title", "Four-finger swipes")
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(12)
                font.bold: true
                color: ThemeBackend.subtext1
            }

            SettingsBlob {
                SwipeDirectionRow {
                    groupKey: "fourFinger"
                    fingerSlug: "four_finger"
                    direction: "left"
                    rowIcon: "󰁍"
                    sectionTitle: I18n.t("guide.gestures.four_finger.title", "Four-finger swipes")
                    rowTitle: I18n.t("guide.gestures.direction.left.title", "Swipe left")
                    rowDescription: I18n.t("guide.gestures.four_finger.left.desc", "Action for a four-finger swipe left on the touchpad")
                }
                SwipeDirectionRow {
                    groupKey: "fourFinger"
                    fingerSlug: "four_finger"
                    direction: "right"
                    rowIcon: "󰁔"
                    sectionTitle: I18n.t("guide.gestures.four_finger.title", "Four-finger swipes")
                    rowTitle: I18n.t("guide.gestures.direction.right.title", "Swipe right")
                    rowDescription: I18n.t("guide.gestures.four_finger.right.desc", "Action for a four-finger swipe right on the touchpad")
                }
                SwipeDirectionRow {
                    groupKey: "fourFinger"
                    fingerSlug: "four_finger"
                    direction: "up"
                    rowIcon: "󰁝"
                    sectionTitle: I18n.t("guide.gestures.four_finger.title", "Four-finger swipes")
                    rowTitle: I18n.t("guide.gestures.direction.up.title", "Swipe up")
                    rowDescription: I18n.t("guide.gestures.four_finger.up.desc", "Action for a four-finger swipe up on the touchpad")
                }
                SwipeDirectionRow {
                    groupKey: "fourFinger"
                    fingerSlug: "four_finger"
                    direction: "down"
                    rowIcon: "󰁅"
                    sectionTitle: I18n.t("guide.gestures.four_finger.title", "Four-finger swipes")
                    rowTitle: I18n.t("guide.gestures.direction.down.title", "Swipe down")
                    rowDescription: I18n.t("guide.gestures.four_finger.down.desc", "Action for a four-finger swipe down on the touchpad")
                }
            }
        }

        SettingsBlob {
            SettingsRow {
                rootObj: gesturesTabRoot.rootObj
                settingId: "gestures_reset"
                searchKeywords: "gestures reset defaults restore workspace volume"
                icon: "󰑐"
                title: I18n.t("guide.gestures.reset.title", "Reset gesture actions")
                description: I18n.t("guide.gestures.reset.desc", "Restore default three-finger workspace and four-finger volume swipes")

                ClickButton {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    implicitHeight: rootObj.s(32)
                    horizontalPadding: rootObj.s(14)
                    cornerRadius: ThemeBackend.borderRadius
                    buttonText: I18n.t("guide.gestures.reset.button", "Reset defaults")
                    buttonIcon: "󰑐"
                    iconFontSize: rootObj.s(14)
                    textFontSize: rootObj.s(11)
                    accentColor: ThemeBackend.surface0
                    textColor: ThemeBackend.text
                    onClicked: gesturesTabRoot.resetDefaults()
                }
            }
        }
    }
}
