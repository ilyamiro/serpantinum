pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "../"

Item {
    id: root

    property var liveNotifs: ({})
    property int popupCounter: 0
    property bool isStartup: true
    property bool sysPanelOpen: false
    property bool _isBatchUpdating: false
    readonly property int maxHistory: 150

    ListModel { id: historyModel }
    ListModel { id: popupsModel }
    ListModel { id: groupedHistoryModel }

    property alias globalNotificationHistory: historyModel
    property alias activePopupsModel: popupsModel
    property alias groupedHistory: groupedHistoryModel

    property var _resolveCache: ({})
    property var manualAliasTable: ({
        "telegram": "org.telegram.desktop",
        "discord": "discord",
        "slack": "slack",
        "spotify": "spotify"
    })

    readonly property var notificationTypes: [
        { id: "weather", file: "Weather.qml", minTimeoutMs: 0, appNames: ["weather"], imagePattern: /weather-kind-/ },
        { id: "battery", file: "Battery.qml", minTimeoutMs: 10000, appNames: [], imagePattern: /battery-kind-/ },
        { id: "screenshot", file: "Screenshot.qml", minTimeoutMs: 0, appNames: ["screenshot", "screen recorder"], imagePattern: null },
        { id: "update", file: "Update.qml", minTimeoutMs: 0, appNames: ["update", "updater", "serpantinum updater"], imagePattern: null },
        { id: "bluetooth", file: "Bluetooth.qml", minTimeoutMs: 0, appNames: ["bluetooth"], imagePattern: null }
    ]

    function resolveType(notif, basePrefix) {
        let prefix = (basePrefix !== undefined && basePrefix !== null) ? String(basePrefix) : "types/";
        let app = notif ? String(notif.appName || notif.displayName || "").toLowerCase().trim() : "";
        let img = notif ? String(notif.image || notif.imagePath || "") : "";
        for (let i = 0; i < root.notificationTypes.length; i++) {
            let desc = root.notificationTypes[i];
            let appMatch = desc.appNames.indexOf(app) !== -1;
            let imgMatch = desc.imagePattern ? desc.imagePattern.test(img) : false;
            if (appMatch || imgMatch) {
                return {
                    id: desc.id,
                    componentUrl: prefix + desc.file,
                    minTimeoutMs: desc.minTimeoutMs
                };
            }
        }
        return {
            id: "default",
            componentUrl: prefix + "Default.qml",
            minTimeoutMs: 0
        };
    }

    signal popupAdded(int uid, var notif)

    onSysPanelOpenChanged: {
        if (sysPanelOpen) {
            popupsModel.clear();
            _resolveCache = {};
        }
    }

    Timer {
        id: startupGraceTimer
        interval: 500
        running: true
        onTriggered: root.isStartup = false
    }

    function resolveApp(n) {
        if (!n) return { groupKey: "system", displayName: "System", icon: "", desktopEntry: null };

        let withIcon = app => Object.assign({}, app, { icon: n.appIcon || n.iconPath || app.icon });
        let rawAppName = n.appName || "";
        let appName = rawAppName.toLowerCase().trim();
        appName = appName.replace(/\s*(canary|beta|nightly|-git|git|dev|development)\s*$/g, "");

        let desktopEntry = (n.desktopEntry || "").trim();
        let key = (desktopEntry + "|" + appName);
        if (_resolveCache[key] !== undefined) return withIcon(_resolveCache[key]);

        let entry = null;
        if (desktopEntry) {
            entry = DesktopEntries.byId(desktopEntry);
        }
        if (!entry && appName) {
            let alias = manualAliasTable[appName];
            if (alias) {
                entry = DesktopEntries.byId(alias);
            } else {
                entry = DesktopEntries.heuristicLookup(rawAppName);
            }
        }

        let resolved = {
            groupKey: entry ? entry.id : (appName || "system"),
            displayName: entry ? entry.name : (rawAppName || I18n.t("notifications.types.default.system", "System")),
            icon: entry ? entry.icon : "",
            desktopEntry: entry
        };
        _resolveCache[key] = resolved;
        return withIcon(resolved);
    }

    function markGroupRead(groupKey) {
        let changed = false;
        for (let i = 0; i < historyModel.count; i++) {
            let nData = historyModel.get(i);
            if (!nData) continue;
            let resolved = resolveApp(nData);
            let gKey = resolved.groupKey;
            if (nData.urgency === 2) {
                gKey += "_crit_" + nData.uid;
            }
            if (gKey === groupKey && !nData.read) {
                historyModel.setProperty(i, "read", true);
                changed = true;
            }
        }
        if (changed) rebuildGroups();
    }

    function markAsRead(uid) {
        let changed = false;
        for (let i = 0; i < historyModel.count; i++) {
            let nData = historyModel.get(i);
            if (nData && nData.uid === uid && !nData.read) {
                historyModel.setProperty(i, "read", true);
                changed = true;
                break;
            }
        }
        if (changed) rebuildGroups();
    }

    function rebuildGroups() {
        let groupedMap = {};
        let newOrder = [];

        for (let i = 0; i < historyModel.count; i++) {
            let nData = historyModel.get(i);
            if (!nData) continue;
            let n = root.liveNotifs[nData.uid] || nData.notif;
            let resolved = resolveApp(n || nData);
            let gKey = resolved.groupKey;

            if (nData.urgency === 2) {
                gKey += "_crit_" + nData.uid;
            }

            if (!groupedMap[gKey]) {
                groupedMap[gKey] = {
                    groupKey: gKey,
                    displayName: resolved.displayName,
                    icon: resolved.icon,
                    members: [],
                    count: 0,
                    unreadCount: 0,
                    latestSummary: nData.summary,
                    latestBody: nData.body,
                    latestTimestamp: (n && n.timestamp) ? n.timestamp : (nData.timestamp || Date.now())
                };
                newOrder.push(gKey);
            }

            let ts = (n && n.timestamp) ? n.timestamp : (nData.timestamp || Date.now());
            if (ts >= groupedMap[gKey].latestTimestamp) {
                groupedMap[gKey].latestTimestamp = ts;
                groupedMap[gKey].latestSummary = nData.summary;
                groupedMap[gKey].latestBody = nData.body;
            }

            groupedMap[gKey].members.push({
                "appName": nData.appName,
                "summary": nData.summary,
                "body": nData.body,
                "iconPath": nData.iconPath,
                "image": nData.image,
                "imagePath": nData.imagePath,
                "actionsJson": nData.actionsJson,
                "hasActions": nData.hasActions,
                "uid": nData.uid,
                "timestamp": ts,
                "urgency": nData.urgency,
                "read": nData.read
            });
            groupedMap[gKey].count = groupedMap[gKey].members.length;
            if (!nData.read) {
                groupedMap[gKey].unreadCount++;
            }
        }

        for (let i = groupedHistoryModel.count - 1; i >= 0; i--) {
            let item = groupedHistoryModel.get(i);
            if (!item || !groupedMap[item.groupKey]) {
                groupedHistoryModel.remove(i, 1);
            }
        }

        for (let i = 0; i < newOrder.length; i++) {
            let gKey = newOrder[i];
            let gData = groupedMap[gKey];
            let itemsJsonStr = JSON.stringify(gData.members);

            let existingIndex = -1;
            for (let j = 0; j < groupedHistoryModel.count; j++) {
                let item = groupedHistoryModel.get(j);
                if (item && item.groupKey === gKey) {
                    existingIndex = j;
                    break;
                }
            }

            let modelEntry = {
                "groupKey": gKey,
                "displayName": gData.displayName,
                "icon": gData.icon,
                "count": gData.count,
                "unreadCount": gData.unreadCount,
                "latestSummary": gData.latestSummary,
                "latestBody": gData.latestBody,
                "latestTimestamp": gData.latestTimestamp,
                "itemsJson": itemsJsonStr
            };

            if (existingIndex === -1) {
                groupedHistoryModel.insert(i, modelEntry);
            } else {
                if (existingIndex !== i && existingIndex < groupedHistoryModel.count && i < groupedHistoryModel.count) {
                    groupedHistoryModel.move(existingIndex, i, 1);
                }
                let item = groupedHistoryModel.get(i);
                if (item) {
                    if (item.displayName !== modelEntry.displayName) item.displayName = modelEntry.displayName;
                    if (item.icon !== modelEntry.icon) item.icon = modelEntry.icon;
                    if (item.count !== modelEntry.count) item.count = modelEntry.count;
                    if (item.unreadCount !== modelEntry.unreadCount) item.unreadCount = modelEntry.unreadCount;
                    if (item.latestSummary !== modelEntry.latestSummary) item.latestSummary = modelEntry.latestSummary;
                    if (item.latestBody !== modelEntry.latestBody) item.latestBody = modelEntry.latestBody;
                    if (item.latestTimestamp !== modelEntry.latestTimestamp) item.latestTimestamp = modelEntry.latestTimestamp;
                    if (item.itemsJson !== modelEntry.itemsJson) item.itemsJson = modelEntry.itemsJson;
                }
            }
        }
    }

    Connections {
        target: historyModel
        function onCountChanged() {
            if (!root._isBatchUpdating) {
                root.rebuildGroups();
            }
        }
    }

    function trimHistory() {
        while (historyModel.count > root.maxHistory) {
            let uid = historyModel.get(historyModel.count - 1).uid;
            let n = root.liveNotifs[uid];
            delete root.liveNotifs[uid];
            historyModel.remove(historyModel.count - 1, 1);
            if (n) n.expire();
        }
    }

    function clearNotifications(): void {
        root._isBatchUpdating = true;
        for (let key in root.liveNotifs) {
            let n = root.liveNotifs[key];
            if (n) {
                if (typeof n.dismiss === "function") {
                    n.dismiss();
                } else if (typeof n.close === "function") {
                    n.close();
                }
            }
        }
        root.liveNotifs = {};
        historyModel.clear();
        popupsModel.clear();
        groupedHistoryModel.clear();
        root._isBatchUpdating = false;
    }

    function dismissNotification(uid) {
        if (!historyModel || historyModel.count === 0) return;
        let n = root.liveNotifs[uid];
        delete root.liveNotifs[uid];

        if (n) {
            if (typeof n.dismiss === "function") n.dismiss();
            else if (typeof n.close === "function") n.close();
        }

        for (let i = 0; i < historyModel.count; i++) {
            let nData = historyModel.get(i);
            if (nData && nData.uid === uid) {
                historyModel.remove(i, 1);
                break;
            }
        }
    }

    function dismissGroup(groupKey) {
        if (!historyModel || historyModel.count === 0) return;
        root._isBatchUpdating = true;
        for (let i = historyModel.count - 1; i >= 0; i--) {
            let nData = historyModel.get(i);
            if (!nData) continue;
            let n = root.liveNotifs[nData.uid] || nData.notif;
            let resolved = resolveApp(n || nData);
            let gKey = resolved.groupKey;
            
            if (nData.urgency === 2) {
                gKey += "_crit_" + nData.uid;
            }

            if (gKey === groupKey) {
                delete root.liveNotifs[nData.uid];
                if (n) {
                    if (typeof n.dismiss === "function") n.dismiss();
                    else if (typeof n.close === "function") n.close();
                }
                if (i < historyModel.count) {
                    historyModel.remove(i, 1);
                }
            }
        }
        root._isBatchUpdating = false;
        rebuildGroups();
    }

    function invokeAction(n, identifier) {
        if (!n || !n.actions) return;
        let id = String(identifier || "");
        for (let i = 0; i < n.actions.length; i++) {
            if (n.actions[i].identifier === id) {
                n.actions[i].invoke();
                break;
            }
        }
        if (id.startsWith("open-folder:")) {
            let dir = "";
            try {
                dir = decodeURIComponent(id.substring(12));
            } catch (e) { console.warn("NotificationManager: decoding folder path failed", e); }
            if (dir !== "") {
                AppMatcher.execDetached(["bash", "-c", "if command -v ski >/dev/null 2>&1; then exec ski \"$1\"; else exec xdg-open \"$1\"; fi", "_", dir + "/"]);
            }
        } else if (id.startsWith("open-settings:")) {
            Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/settings.sh", "open", id.substring(14)]);
        } else if (id.startsWith("plugin:")) {
            PluginManager.pressNotice(id);
        }
    }

    function notificationData(n, uid) {
        let extractedActions = [];
        if (n.actions) {
            for (let i = 0; i < n.actions.length; i++) {
                extractedActions.push({
                    "id": n.actions[i].identifier || "",
                    "text": n.actions[i].text || n.actions[i].name || I18n.t("notifications.types.default.action", "Action")
                });
            }
        }

        let imageVal = (n.image ? n.image.toString() : "") || (n.imagePath ? n.imagePath.toString() : "") || (n.appIcon ? n.appIcon.toString() : "");

        return {
            "appName":     n.appName !== "" ? n.appName : "System",
            "summary":     n.summary !== "" ? n.summary : I18n.t("notifications.types.default.fallback_summary", "Notification"),
            "body":        n.body !== "" ? n.body : "",
            "iconPath":    n.appIcon !== "" ? n.appIcon : "",
            "image":       imageVal,
            "imagePath":   imageVal,
            "actionsJson": JSON.stringify(extractedActions),
            "hasActions":  extractedActions.length > 0,
            "uid":         uid,
            "notif":       n,
            "timestamp":   Date.now(),
            "urgency":     n.urgency,
            "read":        false
        };
    }

    function popupData(notifData) {
        let resolved = resolveApp(notifData.notif);
        return {
            "uid":           notifData.uid,
            "latestUid":     notifData.uid,
            "uidsJson":      JSON.stringify([notifData.uid]),
            "groupKey":      resolved.groupKey,
            "appName":       resolved.displayName,
            "displayName":   resolved.displayName,
            "icon":          resolved.icon || notifData.iconPath,
            "image":         notifData.image,
            "imagePath":     notifData.imagePath,
            "summary":       notifData.summary,
            "body":          notifData.body,
            "combinedBody":  notifData.body,
            "messagesJson":  JSON.stringify(notifData.body !== "" ? [notifData.body] : []),
            "messagesCount": 1,
            "iconPath":      notifData.iconPath,
            "actionsJson":   notifData.actionsJson,
            "hasActions":    notifData.hasActions,
            "notif":         notifData.notif,
            "urgency":       notifData.urgency,
            "timestamp":     notifData.timestamp
        };
    }

    function showPopup(notifData) {
        if (root.isStartup || root.sysPanelOpen) return;
        popupsModel.insert(0, root.popupData(notifData));
        root.popupAdded(notifData.uid, notifData.notif);
    }

    function indexOfUid(model, uid) {
        for (let i = 0; i < model.count; i++) {
            if (model.get(i).uid === uid) return i;
        }
        return -1;
    }

    function refreshNotification(uid) {
        let n = root.liveNotifs[uid];
        let index = root.indexOfUid(historyModel, uid);
        if (!n || index === -1) return;

        let notifData = root.notificationData(n, uid);
        let textChanged = historyModel.get(index).summary !== notifData.summary || historyModel.get(index).body !== notifData.body;
        historyModel.set(index, notifData);
        historyModel.move(index, 0, 1);
        root.rebuildGroups();

        let popupIndex = root.indexOfUid(popupsModel, uid);
        if (popupIndex !== -1) {
            popupsModel.set(popupIndex, root.popupData(notifData));
        } else if (textChanged) {
            root.showPopup(notifData);
        }
    }

    function removePopup(uid) {
        if (!popupsModel || popupsModel.count === 0) return;
        for (let i = popupsModel.count - 1; i >= 0; i--) {
            let p = popupsModel.get(i);
            if (!p) continue;
            let matches = (p.uid === uid || p.latestUid === uid);
            if (!matches && p.uidsJson) {
                try {
                    let uList = JSON.parse(p.uidsJson);
                    if (Array.isArray(uList) && uList.indexOf(uid) !== -1) {
                        matches = true;
                    }
                } catch (e) { console.warn("NotificationManager: parsing grouped notification ids failed", e); }
            }
            if (matches) {
                if (i < popupsModel.count) {
                    popupsModel.remove(i, 1);
                }
                break;
            }
        }
    }

    Process {
        running: true
        command: ["serpantinum-core", "notifications", "claim", String(Quickshell.processId)]
    }

    NotificationServer {
        id: globalNotificationServer
        bodySupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: (n) => {
            n.tracked = true;

            root.popupCounter++;
            let currentUid = root.popupCounter;
            root.liveNotifs[currentUid] = n;

            let refresh = () => root.refreshNotification(currentUid);
            [n.summaryChanged, n.bodyChanged, n.imageChanged, n.appIconChanged, n.actionsChanged, n.urgencyChanged].forEach(changed => changed.connect(() => Qt.callLater(refresh)));

            if (n.closed) {
                n.closed.connect(() => {
                    if (root.liveNotifs[currentUid]) {
                        delete root.liveNotifs[currentUid];
                        for (let i = 0; i < historyModel.count; i++) {
                            let item = historyModel.get(i);
                            if (item && item.uid === currentUid) {
                                historyModel.remove(i, 1);
                                break;
                            }
                        }
                    }
                });
            }

            let notifData = root.notificationData(n, currentUid);

            root._isBatchUpdating = true;
            historyModel.insert(0, notifData);
            root.trimHistory();
            root._isBatchUpdating = false;
            root.rebuildGroups();

            root.showPopup(notifData);
        }
    }
}
