import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"
import "../reusables/guide"
import "plugins"

GuideTab {
    id: idleTabRoot

    property var expandedActionMap: ({})
    property string crawlingIdleAction: ""
    property bool crawlingIdleBox: false
    property int _crawlIdx: 0

    function crawlStep() {
        if (!idleEnabled) {
            if (!crawlingIdleBox) {
                crawlingIdleBox = true;
                return true;
            }
        }
        if (_crawlIdx < actionIdsList.length) {
            crawlingIdleAction = actionIdsList[_crawlIdx++];
            return true;
        }
        crawlingIdleAction = "";
        crawlingIdleBox = false;
        _crawlIdx = 0;
        return false;
    }

    Connections {
        target: idleTabRoot.rootObj || null
        ignoreUnknownSignals: true
        function onHighlightTokenChanged() {
            let sid = idleTabRoot.rootObj ? String(idleTabRoot.rootObj.highlightedSettingId || "") : "";
            if (sid.indexOf("idle_") !== 0) return;
            let rest = sid.slice(5);
            for (let i = 0; i < idleTabRoot.actionIdsList.length; i++) {
                let aid = idleTabRoot.actionIdsList[i];
                if (rest.indexOf(aid + "_") === 0) {
                    if (!idleTabRoot.expandedActionMap[aid]) {
                        let map = Object.assign({}, idleTabRoot.expandedActionMap);
                        map[aid] = true;
                        idleTabRoot.expandedActionMap = map;
                    }
                    return;
                }
            }
        }
    }

    function toggleActionExpanded(id) {
        let map = Object.assign({}, idleTabRoot.expandedActionMap);
        map[id] = !map[id];
        idleTabRoot.expandedActionMap = map;
    }

    property var defaultIdleSettings: ({
        "enabled": false,
        "manualInhibit": false,
        "lockOnSleep": true,
        "actions": {
            "dim": {
                "id": "dim",
                "name": "Dim Screen",
                "timeout": 120,
                "enabled": true,
                "respectInhibitors": true,
                "mprisInhibit": true,
                "warningTimeout": 0,
                "warningCommand": "",
                "beforeCommand": "",
                "resumeCommand": "",
                "isCustom": false
            },
            "lock": {
                "id": "lock",
                "name": "Lock Session",
                "timeout": 300,
                "enabled": true,
                "respectInhibitors": true,
                "mprisInhibit": true,
                "warningTimeout": 10,
                "warningCommand": "",
                "beforeCommand": "",
                "resumeCommand": "",
                "isCustom": false
            },
            "dpms": {
                "id": "dpms",
                "name": "Display Off (DPMS)",
                "timeout": 360,
                "enabled": true,
                "respectInhibitors": true,
                "mprisInhibit": true,
                "warningTimeout": 0,
                "warningCommand": "",
                "beforeCommand": "",
                "resumeCommand": "",
                "isCustom": false
            },
            "suspend": {
                "id": "suspend",
                "name": "System Suspend",
                "timeout": 600,
                "enabled": true,
                "respectInhibitors": true,
                "mprisInhibit": true,
                "warningTimeout": 30,
                "warningCommand": "",
                "isCustom": false
            }
        },
        "customActions": []
    })

    ConfigSection {
        id: idleCfg
        section: "idle"
        defaults: idleTabRoot.defaultIdleSettings
    }

    readonly property var idleSettings: idleCfg.values
    readonly property bool idleEnabled: Boolean(idleSettings.enabled !== undefined ? idleSettings.enabled : false)
    readonly property bool manualInhibit: Boolean(idleSettings.manualInhibit !== undefined ? idleSettings.manualInhibit : false)
    readonly property bool lockOnSleep: Boolean(idleSettings.lockOnSleep !== undefined ? idleSettings.lockOnSleep : true)

    property var actionIdsList: ["dim", "lock", "dpms", "suspend"]

    function refreshActionIds() {
        let list = ["dim", "lock", "dpms", "suspend"];
        let customs = (idleSettings && idleSettings.customActions && Array.isArray(idleSettings.customActions)) ? idleSettings.customActions : [];
        for (let i = 0; i < customs.length; i++) {
            if (customs[i] && customs[i].id) {
                list.push(customs[i].id);
            }
        }
        let current = idleTabRoot.actionIdsList;
        let same = (current && current.length === list.length);
        if (same) {
            for (let j = 0; j < list.length; j++) {
                if (current[j] !== list[j]) {
                    same = false;
                    break;
                }
            }
        }
        if (!same) {
            idleTabRoot.actionIdsList = list;
        }
    }

    onIdleSettingsChanged: refreshActionIds()

    function isCustomAction(actId) {
        return actId !== "dim" && actId !== "lock" && actId !== "dpms" && actId !== "suspend";
    }

    function getActionData(actId) {
        if (!actId) return null;
        if (actId === "dim" || actId === "lock" || actId === "dpms" || actId === "suspend") {
            let acts = (idleSettings && idleSettings.actions) ? idleSettings.actions : defaultIdleSettings.actions;
            let def = defaultIdleSettings.actions[actId] || {};
            let act = (acts && acts[actId]) ? acts[actId] : {};
            return Object.assign({}, def, act);
        }
        let customs = (idleSettings && idleSettings.customActions && Array.isArray(idleSettings.customActions)) ? idleSettings.customActions : [];
        for (let i = 0; i < customs.length; i++) {
            if (customs[i] && customs[i].id === actId) {
                return customs[i];
            }
        }
        return null;
    }

    function getActionTimeout(act) {
        if (!act || act.timeout === undefined || act.timeout === null || isNaN(act.timeout) || act.timeout <= 0) {
            if (act && act.id === "dim") return 120;
            if (act && act.id === "lock") return 300;
            if (act && act.id === "dpms") return 360;
            if (act && act.id === "suspend") return 600;
            return 300;
        }
        return Math.max(1, Math.round(Number(act.timeout)));
    }

    function isActionPipelineValid(actionObj) {
        if (!actionObj) return true;
        let id = (actionObj.id || "").toLowerCase();
        let builtInOrder = ["dim", "lock", "dpms", "suspend"];
        let idx = builtInOrder.indexOf(id);
        if (idx === -1) return true;

        let acts = (idleSettings && idleSettings.actions) ? idleSettings.actions : defaultIdleSettings.actions;
        let myTimeout = idleTabRoot.getActionTimeout(actionObj);

        for (let j = idx + 1; j < builtInOrder.length; j++) {
            let nextKey = builtInOrder[j];
            let nextAct = (acts && acts[nextKey]) ? Object.assign({}, defaultIdleSettings.actions[nextKey], acts[nextKey]) : defaultIdleSettings.actions[nextKey];
            let nextEnabled = nextAct && nextAct.enabled !== undefined ? nextAct.enabled : true;
            if (nextEnabled) {
                let nextTimeout = idleTabRoot.getActionTimeout(nextAct);
                if (myTimeout >= nextTimeout) return false;
            }
        }
        return true;
    }

    function getActionTitle(act, actId) {
        let id = actId || (act ? act.id : "");
        if (id === "dim") return I18n.t("guide.idle.dim.title", "Dim Screen");
        if (id === "lock") return I18n.t("guide.idle.lock.title", "Lock Session");
        if (id === "dpms") return I18n.t("guide.idle.dpms.title", "Display Off (DPMS)");
        if (id === "suspend") return I18n.t("guide.idle.suspend.title", "System Suspend");
        return (act && act.name) ? act.name : I18n.t("guide.idle.custom_action_fallback", "Custom Action");
    }

    function getActionDescription(act, actId) {
        let id = actId || (act ? act.id : "");
        if (id === "dim") return I18n.t("guide.idle.dim.desc", "Reduce screen brightness before locking");
        if (id === "lock") return I18n.t("guide.idle.lock.desc", "Lock the session after a period of inactivity");
        if (id === "dpms") return I18n.t("guide.idle.dpms.desc", "Turn off monitor display signal");
        if (id === "suspend") return I18n.t("guide.idle.suspend.desc", "Suspend the system to sleep mode");
        return (act && act.desc) ? act.desc : ((act && act.command) ? act.command : I18n.t("guide.idle.custom_action_desc", "Custom timeout action and command"));
    }

    function getDefaultResumeCommand(actId) {
        if (actId === "dpms") return Compositor.dpmsCommand(true);
        return I18n.t("guide.idle.resume_command.placeholder", "Resume command");
    }

    function saveCustomAction(actionObj) {
        let sanitizeId = (actionObj.id || "").replace(/[^a-zA-Z0-9_\-]/g, "").trim();
        if (sanitizeId === "") sanitizeId = "action_" + Date.now();
        actionObj.id = sanitizeId;
        actionObj.isCustom = true;

        let customs = Array.isArray(idleSettings.customActions) ? idleSettings.customActions.slice() : [];
        let idx = customs.findIndex(a => a && a.id === sanitizeId);
        if (idx !== -1) {
            customs[idx] = actionObj;
        } else {
            customs.push(actionObj);
        }
        idleCfg.set("customActions", customs);
        idleTabRoot.refreshActionIds();
    }

    function deleteCustomAction(actionId) {
        if (!Array.isArray(idleSettings.customActions)) return;
        let next = idleSettings.customActions.filter(a => a && a.id !== actionId);
        idleCfg.set("customActions", next);
        idleTabRoot.refreshActionIds();
    }

    function createNewAction() {
        let newId = "custom_" + Date.now();
        let newAction = {
            "id": newId,
            "name": I18n.t("guide.idle.custom_action_default", "New Action"),
            "desc": "",
            "timeout": 300,
            "enabled": true,
            "respectInhibitors": true,
            "mprisInhibit": false,
            "warningTimeout": 0,
            "warningCommand": "",
            "command": "",
            "beforeCommand": "",
            "resumeCommand": "",
            "isCustom": true
        };
        idleTabRoot.saveCustomAction(newAction);
    }

    function updateActionProps(actionId, isCustom, props) {
        if (!props) return;
        let keys = Object.keys(props);
        if (keys.length === 0) return;

        if (isCustom) {
            let customs = Array.isArray(idleSettings.customActions) ? idleSettings.customActions.map(a => Object.assign({}, a)) : [];
            let target = customs.find(a => a && a.id === actionId);
            if (!target) return;
            let changed = false;
            for (let i = 0; i < keys.length; i++) {
                let k = keys[i];
                let v = props[k];
                if (k === "timeout" && (isNaN(v) || v <= 0)) continue;
                if (target[k] !== v) {
                    target[k] = v;
                    changed = true;
                }
            }
            if (changed) idleCfg.set("customActions", customs);
            return;
        }

        let actions = Object.assign({}, defaultIdleSettings.actions, idleSettings.actions || {});
        let target = Object.assign({}, defaultIdleSettings.actions[actionId] || {}, actions[actionId] || {});
        let changed = false;
        for (let i = 0; i < keys.length; i++) {
            let k = keys[i];
            let v = props[k];
            if (k === "timeout" && (isNaN(v) || v <= 0)) continue;
            if (target[k] !== v) {
                target[k] = v;
                changed = true;
            }
        }
        if (changed) {
            actions[actionId] = target;
            idleCfg.set("actions", actions);
        }
    }

    function updateActionProp(actionId, isCustom, propKey, value) {
        let props = {};
        props[propKey] = value;
        updateActionProps(actionId, isCustom, props);
    }

    function updateRootSetting(propKey, value) {
        idleCfg.set(propKey, value);
    }

    Component.onCompleted: {
        idleTabRoot.refreshActionIds();
    }

    Component {
        id: actionCardDelegate
        SettingsRow {
            id: actionCard
            required property var modelData
            required property int index

            rootObj: idleTabRoot.rootObj
            Layout.fillWidth: true

            property string actId: typeof modelData === "string" ? modelData : (modelData ? (modelData.id || "") : "")
            property bool isCustomAct: idleTabRoot.isCustomAction(actId)
            property var actData: idleTabRoot.getActionData(actId)

            property bool isExpanded: !!idleTabRoot.expandedActionMap[actId]
            property int holdOpenCount: 0
            readonly property bool isCardOpen: isExpanded || holdOpenCount > 0
            readonly property bool isOpen: isCardOpen

            function holdOpen() {
                holdOpenCount++;
            }
            function releaseOpen() {
                if (holdOpenCount > 0) holdOpenCount--;
            }

            property bool actEnabled: actData && actData.enabled !== undefined ? actData.enabled : true
            property int actTimeout: idleTabRoot.getActionTimeout(actData)
            property int actWarningTimeout: actData && actData.warningTimeout !== undefined && actData.warningTimeout !== null ? Math.max(0, Number(actData.warningTimeout)) : 0
            property bool actRespectInhibitors: actData && actData.respectInhibitors !== undefined ? actData.respectInhibitors : true
            property bool actMprisInhibit: actData && actData.mprisInhibit !== undefined ? actData.mprisInhibit : true
            property string actCmd: actData ? (actData.command || "") : ""
            property string actWarningCmd: actData ? (actData.warningCommand || "") : ""
            property string actBeforeCmd: actData ? (actData.beforeCommand || "") : ""
            property string actResumeCmd: actData ? (actData.resumeCommand || "") : ""
            property string actTitle: idleTabRoot.getActionTitle(actData, actId)
            property string actDesc: idleTabRoot.getActionDescription(actData, actId)
            property bool isPipelineValid: idleTabRoot.isActionPipelineValid(actData)

            readonly property string actIcon: {
                if (actId === "dim") return "󰃛";
                if (actId === "lock") return "󰌾";
                if (actId === "dpms") return "󰍹";
                if (actId === "suspend") return "󰒲";
                return "󰆍";
            }

            settingId: "idle_action_" + actId
            searchKeywords: actId + " idle timeout power action"
            title: isCustomAct ? "" : actTitle
            description: isCustomAct ? "" : actDesc
            icon: isCustomAct ? "" : actIcon
            showIcon: !isCustomAct
            iconSize: 32
            iconFontSize: 16
            iconAccentColor: ThemeBackend.surface0
            iconTextColor: "#ffffff"

            baseColor: Qt.alpha(ThemeBackend.surface0, 0.4)
            borderColor: isPipelineValid ? Qt.alpha(ThemeBackend.surface1, 0.4) : Qt.alpha(ThemeBackend.red, 0.6)
            borderWidth: 1
            horizontalPadding: rootObj.s(12)
            verticalPadding: rootObj.s(10)
            spacing: rootObj.s(12)
            innerSpacing: actionCard.isCardOpen ? rootObj.s(12) : 0
            Behavior on innerSpacing { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
            bottomSpacing: 0

            customLeftContent: actionCard.isCustomAct ? customLeftRowComponent : null

            Component {
                id: customLeftRowComponent
                RowLayout {
                    Layout.fillWidth: true
                    spacing: rootObj.s(8)

                    Input {
                        Layout.preferredWidth: rootObj.s(160)
                        Layout.alignment: Qt.AlignVCenter
                        implicitHeight: rootObj.s(32)
                        text: (actionCard.actData && actionCard.actData.name) ? actionCard.actData.name : ""
                        placeholderText: I18n.t("guide.idle.action_name_placeholder", "Action Name")
                        fontPixelSize: rootObj.s(12)
                        baseColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.text
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        cornerRadius: ThemeBackend.borderRadius
                        onTextEdited: function(t) { actionCard.queuePropUpdate("name", t); }
                        onAccepted: function(t) { actionCard.commitPropUpdate("name", typeof t === "string" ? t : text); }
                        onHasFocusChanged: if (!hasFocus) actionCard.flushPendingProps()
                    }

                    Input {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        implicitHeight: rootObj.s(32)
                        text: actionCard.actCmd
                        placeholderText: I18n.t("guide.idle.command_placeholder", "Command to run")
                        baseColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.text
                        subTextColor: ThemeBackend.subtext0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        onTextEdited: function(t) { actionCard.queuePropUpdate("command", t); }
                        onAccepted: function(t) { actionCard.commitPropUpdate("command", typeof t === "string" ? t : text); }
                        onHasFocusChanged: if (!hasFocus) actionCard.flushPendingProps()
                    }
                }
            }

            titleBadge: Component {
                Rectangle {
                    visible: !actionCard.isPipelineValid && actionCard.actEnabled
                    implicitWidth: invalidBadgeText.implicitWidth + rootObj.s(8)
                    implicitHeight: rootObj.s(18)
                    radius: rootObj.s(4)
                    color: Qt.alpha(ThemeBackend.red, 0.15)

                    Text {
                        id: invalidBadgeText
                        anchors.centerIn: parent
                        text: I18n.t("guide.idle.order_violation", "Order")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(10)
                        font.bold: true
                        color: ThemeBackend.red
                    }
                }
            }

            property var pendingProps: ({})

            Timer {
                id: cardDebounceTimer
                interval: 250
                repeat: false
                onTriggered: actionCard.flushPendingProps()
            }

            function queuePropUpdate(propKey, value) {
                let next = Object.assign({}, actionCard.pendingProps);
                next[propKey] = value;
                actionCard.pendingProps = next;
                cardDebounceTimer.restart();
            }

            function commitPropUpdate(propKey, value) {
                let next = Object.assign({}, actionCard.pendingProps);
                next[propKey] = value;
                actionCard.pendingProps = next;
                actionCard.flushPendingProps();
            }

            function flushPendingProps() {
                cardDebounceTimer.stop();
                let props = actionCard.pendingProps;
                if (!props || Object.keys(props).length === 0) return;
                actionCard.pendingProps = ({});
                idleTabRoot.updateActionProps(actionCard.actId, actionCard.isCustomAct, props);
            }

            Component.onDestruction: actionCard.flushPendingProps()

            NumberSelector {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: rootObj.s(115)
                implicitHeight: rootObj.s(32)
                from: 10
                to: 7200
                stepSize: 10
                decimals: 0
                suffix: "s"
                value: actionCard.actTimeout
                baseColor: ThemeBackend.surface0
                accentColor: ThemeBackend.mauve
                buttonColor: ThemeBackend.surface1
                buttonTextColor: ThemeBackend.text
                textColor: ThemeBackend.text
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                cornerRadius: ThemeBackend.borderRadius
                fontFamily: ThemeBackend.fontFamily
                fontPixelSize: rootObj.s(11)
                onValueChanged: function(val) {
                    let num = (typeof val === "number" && !isNaN(val)) ? val : value;
                    let rounded = Math.round(num);
                    if (!isNaN(rounded) && rounded >= 10 && rounded <= 7200 && actionCard.actTimeout !== rounded) {
                        actionCard.queuePropUpdate("timeout", rounded);
                    }
                }
            }

            Toggle {
                Layout.alignment: Qt.AlignVCenter
                checked: actionCard.actEnabled
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: function(c) {
                    idleTabRoot.updateActionProp(actionCard.actId, actionCard.isCustomAct, "enabled", c);
                }
            }

            DeleteButton {
                visible: actionCard.isCustomAct
                Layout.alignment: Qt.AlignVCenter
                size: rootObj.s(28)
                cornerRadius: rootObj.s(8)
                iconFontSize: rootObj.s(14)
                onClicked: {
                    idleTabRoot.deleteCustomAction(actionCard.actId);
                }
            }

            FlipIcon {
                Layout.alignment: Qt.AlignVCenter
                size: rootObj.s(28)
                cornerRadius: rootObj.s(8)
                accentColor: ThemeBackend.surface0
                iconColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                autoToggle: false
                flipped: actionCard.isCardOpen
                onClicked: {
                    idleTabRoot.toggleActionExpanded(actionCard.actId);
                }
            }

            bottomContent: Item {
                id: expandableSettingsWrapper
                Layout.fillWidth: true
                readonly property bool isGroupSubWrapper: true
                readonly property var ownerGroup: actionCard
                clip: true
                visible: actionCard.isCardOpen || implicitHeight > 0
                opacity: actionCard.isCardOpen ? 1.0 : 0.0
                property real openProgress: actionCard.isCardOpen ? 1 : 0
                implicitHeight: (expandedInnerLoader.item ? expandedInnerLoader.item.implicitHeight : 0) * openProgress

                Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                Behavior on openProgress { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                Loader {
                    id: expandedInnerLoader
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    active: actionCard.isCardOpen || expandableSettingsWrapper.openProgress > 0.001 || idleTabRoot.crawlingIdleAction === actionCard.actId
                    sourceComponent: ColumnLayout {
                        spacing: rootObj.s(6)

                        SettingsRow {
                            rootObj: idleTabRoot.rootObj
                            settingId: "idle_" + actionCard.actId + "_respect_inhibitors"
                            searchKeywords: "respect inhibitors lock " + actionCard.actId
                            baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                            icon: "󰌿"
                            iconSize: 28
                            iconFontSize: 14
                            title: I18n.t("guide.idle.respect_inhibitors.title", "Respect App Inhibitors")
                            description: I18n.t("guide.idle.respect_inhibitors.desc", "Honor Wayland idle inhibitor locks from applications")
                            titlePixelSize: 12
                            descriptionPixelSize: 10
                            verticalPadding: rootObj.s(10)

                            Toggle {
                                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                checked: actionCard.actRespectInhibitors
                                accentColor: ThemeBackend.mauve
                                baseColor: ThemeBackend.surface1
                                handleColor: ThemeBackend.crust
                                handleOffColor: ThemeBackend.text
                                onToggled: function(c) {
                                    idleTabRoot.updateActionProp(actionCard.actId, actionCard.isCustomAct, "respectInhibitors", c);
                                }
                            }
                        }

                        SettingsRow {
                            rootObj: idleTabRoot.rootObj
                            settingId: "idle_" + actionCard.actId + "_mpris_inhibit"
                            searchKeywords: "mpris media audio video inhibit " + actionCard.actId
                            baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                            icon: "󰝚"
                            iconSize: 28
                            iconFontSize: 14
                            title: I18n.t("guide.idle.mpris_inhibit.title", "Inhibit on Media")
                            description: I18n.t("guide.idle.mpris_inhibit.desc", "Prevent idle trigger while MPRIS audio/video is playing")
                            titlePixelSize: 12
                            descriptionPixelSize: 10
                            verticalPadding: rootObj.s(10)

                            Toggle {
                                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                checked: actionCard.actMprisInhibit
                                accentColor: ThemeBackend.mauve
                                baseColor: ThemeBackend.surface1
                                handleColor: ThemeBackend.crust
                                handleOffColor: ThemeBackend.text
                                onToggled: function(c) {
                                    idleTabRoot.updateActionProp(actionCard.actId, actionCard.isCustomAct, "mprisInhibit", c);
                                }
                            }
                        }

                        SettingsRow {
                            rootObj: idleTabRoot.rootObj
                            settingId: "idle_" + actionCard.actId + "_warning_command"
                            searchKeywords: "warning command offset notify " + actionCard.actId
                            baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                            icon: "󰀪"
                            iconSize: 28
                            iconFontSize: 14
                            title: I18n.t("guide.idle.warning_command.title", "Warning Command")
                            description: I18n.t("guide.idle.warning_command.desc", "Offset and command to execute before action")
                            titlePixelSize: 12
                            descriptionPixelSize: 10
                            verticalPadding: rootObj.s(10)
                            controlSpacing: rootObj.s(6)

                            Input {
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: rootObj.s(220)
                                implicitHeight: rootObj.s(30)
                                text: actionCard.actWarningCmd
                                placeholderText: I18n.t("guide.idle.warning_command.placeholder", "Warning command")
                                baseColor: ThemeBackend.surface0
                                accentColor: ThemeBackend.mauve
                                textColor: ThemeBackend.text
                                subTextColor: ThemeBackend.subtext0
                                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                                cornerRadius: ThemeBackend.borderRadius
                                fontPixelSize: rootObj.s(11)
                                onTextEdited: function(t) { actionCard.queuePropUpdate("warningCommand", t); }
                                onAccepted: function(t) { actionCard.commitPropUpdate("warningCommand", typeof t === "string" ? t : text); }
                                onHasFocusChanged: if (!hasFocus) actionCard.flushPendingProps()
                            }

                            NumberSelector {
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: rootObj.s(90)
                                implicitHeight: rootObj.s(30)
                                from: 0
                                to: Math.max(0, actionCard.actTimeout - 5)
                                stepSize: 5
                                decimals: 0
                                suffix: "s"
                                value: actionCard.actWarningTimeout
                                baseColor: ThemeBackend.surface0
                                accentColor: ThemeBackend.mauve
                                buttonColor: ThemeBackend.surface1
                                buttonTextColor: ThemeBackend.text
                                textColor: ThemeBackend.text
                                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                                cornerRadius: ThemeBackend.borderRadius
                                fontFamily: ThemeBackend.fontFamily
                                fontPixelSize: rootObj.s(11)
                                onValueChanged: function(val) {
                                    let num = (typeof val === "number" && !isNaN(val)) ? val : value;
                                    let rounded = Math.max(0, Math.round(num));
                                    if (!isNaN(rounded) && actionCard.actWarningTimeout !== rounded) {
                                        actionCard.queuePropUpdate("warningTimeout", rounded);
                                    }
                                }
                            }
                        }

                        SettingsRow {
                            visible: actionCard.actId !== "suspend"
                            rootObj: idleTabRoot.rootObj
                            settingId: "idle_" + actionCard.actId + "_before_command"
                            searchKeywords: "before command trigger " + actionCard.actId
                            baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                            icon: "󰆍"
                            iconSize: 28
                            iconFontSize: 14
                            title: I18n.t("guide.idle.before_command.title", "Before Command")
                            description: I18n.t("guide.idle.before_command.desc", "Executed right before the action triggers")
                            titlePixelSize: 12
                            descriptionPixelSize: 10
                            verticalPadding: rootObj.s(10)

                            Input {
                                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                implicitWidth: rootObj.s(280)
                                implicitHeight: rootObj.s(30)
                                text: actionCard.actBeforeCmd
                                placeholderText: I18n.t("guide.idle.before_command.placeholder", "Before action command")
                                baseColor: ThemeBackend.surface0
                                accentColor: ThemeBackend.mauve
                                textColor: ThemeBackend.text
                                subTextColor: ThemeBackend.subtext0
                                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                                cornerRadius: ThemeBackend.borderRadius
                                fontPixelSize: rootObj.s(11)
                                onTextEdited: function(t) { actionCard.queuePropUpdate("beforeCommand", t); }
                                onAccepted: function(t) { actionCard.commitPropUpdate("beforeCommand", typeof t === "string" ? t : text); }
                                onHasFocusChanged: if (!hasFocus) actionCard.flushPendingProps()
                            }
                        }

                        SettingsRow {
                            visible: actionCard.actId !== "suspend"
                            rootObj: idleTabRoot.rootObj
                            settingId: "idle_" + actionCard.actId + "_resume_command"
                            searchKeywords: "resume command wake activity " + actionCard.actId
                            baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                            icon: "󰑐"
                            iconSize: 28
                            iconFontSize: 14
                            title: I18n.t("guide.idle.resume_command.title", "Resume Command")
                            description: I18n.t("guide.idle.resume_command.desc", "Executed when user activity resumes")
                            titlePixelSize: 12
                            descriptionPixelSize: 10
                            verticalPadding: rootObj.s(10)

                            Input {
                                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                implicitWidth: rootObj.s(280)
                                implicitHeight: rootObj.s(30)
                                text: actionCard.actResumeCmd
                                placeholderText: idleTabRoot.getDefaultResumeCommand(actionCard.actId)
                                baseColor: ThemeBackend.surface0
                                accentColor: ThemeBackend.mauve
                                textColor: ThemeBackend.text
                                subTextColor: ThemeBackend.subtext0
                                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                                cornerRadius: ThemeBackend.borderRadius
                                fontPixelSize: rootObj.s(11)
                                onTextEdited: function(t) { actionCard.queuePropUpdate("resumeCommand", t); }
                                onAccepted: function(t) { actionCard.commitPropUpdate("resumeCommand", typeof t === "string" ? t : text); }
                                onHasFocusChanged: if (!hasFocus) actionCard.flushPendingProps()
                            }
                        }
                    }
                }
            }
        }
    }

    GuideScrollView {
        rootObj: idleTabRoot.rootObj

            SettingsBlob {
                SettingsRow {
                    rootObj: idleTabRoot.rootObj
                    settingId: "idle_enabled"
                    searchKeywords: "idle enable system power sleep timeout"
                    icon: "󰒲"
                    title: I18n.t("guide.idle.enabled.title", "Enable Idle System")
                    description: I18n.t("guide.idle.enabled.desc", "Activate power management and lock timeouts")

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: idleTabRoot.idleEnabled
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(c) { idleTabRoot.updateRootSetting("enabled", c); }
                    }
                }

                SettingsRow {
                    rootObj: idleTabRoot.rootObj
                    settingId: "idle_lock_on_sleep"
                    searchKeywords: "lock sleep suspend lid close hibernate"
                    icon: "󰌾"
                    title: I18n.t("guide.idle.lock_on_sleep.title", "Lock before sleep")
                    description: I18n.t("guide.idle.lock_on_sleep.desc", "Lock the session before the system suspends, such as when closing the lid")

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: idleTabRoot.lockOnSleep
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(c) { idleTabRoot.updateRootSetting("lockOnSleep", c); }
                    }
                }

                SettingsRow {
                    rootObj: idleTabRoot.rootObj
                    settingId: "idle_manual_inhibit"
                    searchKeywords: "do not disturb keep awake inhibit idle sleep"
                    visible: idleTabRoot.idleEnabled
                    icon: "󰅶"
                    title: I18n.t("guide.idle.manual_inhibit.title", "Do Not Disturb (Keep Awake)")
                    description: I18n.t("guide.idle.manual_inhibit.desc", "Manually prevent the system from idling")

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: idleTabRoot.manualInhibit
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(c) { idleTabRoot.updateRootSetting("manualInhibit", c); }
                    }
                }
            }

            Loader {
                id: actionsBoxLoader
                Layout.fillWidth: true
                active: idleTabRoot.idleEnabled || idleTabRoot.crawlingIdleBox
                visible: idleTabRoot.idleEnabled
                sourceComponent: Rectangle {
                    implicitHeight: actionsBoxCol.implicitHeight + rootObj.s(24)
                    radius: ThemeBackend.borderRadius
                    color: gf1.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

                    GlassFill {
                        id: gf1
                        anchors.fill: parent
                        radius: parent.radius
                        tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
                        tintAmount: 0.25
                    }

                    ColumnLayout {
                        id: actionsBoxCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: rootObj.s(12)
                        spacing: rootObj.s(10)

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: rootObj.s(12)

                            IconButton {
                                enabled: false
                                size: rootObj.s(32)
                                Layout.preferredWidth: rootObj.s(32)
                                Layout.preferredHeight: rootObj.s(32)
                                Layout.alignment: Qt.AlignVCenter
                                cornerRadius: ThemeBackend.borderRadius
                                buttonIcon: "󰔛"
                                iconFontSize: rootObj.s(16)
                                accentColor: ThemeBackend.surface0
                                textColor: "#ffffff"
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignVCenter
                                spacing: rootObj.s(2)

                                Text {
                                    Layout.fillWidth: true
                                    text: I18n.t("guide.idle.actions_header.title", "Idle Timeout Objects")
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: rootObj.s(14)
                                    color: ThemeBackend.text
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: I18n.t("guide.idle.actions_header.desc", "Configure timeouts, built-in triggers, and custom commands")
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: rootObj.s(11)
                                    color: ThemeBackend.subtext0
                                    elide: Text.ElideRight
                                }
                            }

                            IconButton {
                                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                size: rootObj.s(32)
                                Layout.preferredWidth: rootObj.s(32)
                                Layout.preferredHeight: rootObj.s(32)
                                cornerRadius: rootObj.s(8)
                                buttonIcon: "󰐕"
                                iconFontSize: rootObj.s(14)
                                accentColor: ThemeBackend.surface0
                                textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                                onClicked: {
                                    idleTabRoot.createNewAction();
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: rootObj.s(8)

                            Repeater {
                                model: idleTabRoot.actionIdsList
                                delegate: actionCardDelegate
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.topMargin: rootObj.s(2)
                            wrapMode: Text.WordWrap
                            horizontalAlignment: Text.AlignHCenter
                            text: I18n.t("guide.idle.pipeline_notice", "Order: Dim Screen < Lock Session < Display Off < Suspend. Actions violating this order are excluded.")
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(10)
                            color: Qt.alpha(ThemeBackend.subtext0, 0.6)
                        }
                    }
                }
            }

            PluginCards { page: "idle"; tab: idleTabRoot }
        }
    }
