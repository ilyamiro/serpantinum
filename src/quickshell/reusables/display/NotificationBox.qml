import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../../"
import "../"
import "../../reusables"
import "../../notifications"

Item {
    id: root
    implicitWidth: 320
    implicitHeight: 300

    function s(val) {
        return Scaler.s(val);
    }

    property var rootContext: null
    property real cornerRadius: Math.min(ThemeBackend.borderRadius, root.s(20))
    property real cardRadius: Math.min(ThemeBackend.borderRadius, root.s(14))
    property color baseColor: ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.04))
    property color borderColor: "transparent"
    property real borderWidth: 0
    property bool hasShadow: false
    property bool standaloneBlur: false
    property var blurScreen: null
    property color shadowColor: Qt.rgba(0, 0, 0, 0.22)
    property real emptyGraphicSize: root.s(148)
    property real contentMargins: root.s(12)
    property string titleText: I18n.t("syspanel.notifications.title")

    property bool dndEnabled: Boolean(Config.rawSettings && Config.rawSettings.notifications && Config.rawSettings.notifications.dnd)
    readonly property bool showEmptyGraphic: (Config.rawSettings && Config.rawSettings.notifications && Config.rawSettings.notifications.showEmptyGraphic !== undefined) ? Boolean(Config.rawSettings.notifications.showEmptyGraphic) : true
    readonly property string emptyGraphicPath: (Config.rawSettings && Config.rawSettings.notifications) ? String(Config.rawSettings.notifications.emptyGraphicPath || "").replace(/^file:\/\//, "") : ""

    property bool isClearingNotifs: false
    property var expandedGroups: ({})

    function setGroupExpanded(key, val) {
        if (!key) return;
        if (val) root.expandedGroups[key] = true;
        else delete root.expandedGroups[key];
    }

    function clearAllNotifs() {
        root.expandedGroups = ({});
        if (typeof NotificationManager.clearAll === "function") {
            NotificationManager.clearAll();
        } else if (typeof NotificationManager.clearHistory === "function") {
            NotificationManager.clearHistory();
        } else if (typeof NotificationManager.clear === "function") {
            NotificationManager.clear();
        } else if (typeof NotificationManager.dismissAll === "function") {
            NotificationManager.dismissAll();
        }

        if (NotificationManager.groupedHistory) {
            if (typeof NotificationManager.dismissGroup === "function" && NotificationManager.groupedHistory.count > 0) {
                while (NotificationManager.groupedHistory.count > 0) {
                    let item = NotificationManager.groupedHistory.get(0);
                    if (item && item.groupKey !== undefined) {
                        NotificationManager.dismissGroup(item.groupKey);
                    } else {
                        break;
                    }
                }
            }
            if (typeof NotificationManager.groupedHistory.clear === "function") {
                NotificationManager.groupedHistory.clear();
            }
        }
        NotificationManager.clearNotifications();
    }

    Timer {
        id: clearFinishTimer
        interval: 300
        repeat: false
        onTriggered: {
            root.clearAllNotifs();
            root.isClearingNotifs = false;
        }
    }

    function animateClear() {
        if (root.isClearingNotifs || !NotificationManager.groupedHistory || NotificationManager.groupedHistory.count === 0) return;
        root.isClearingNotifs = true;

        let visibleDelegates = [];
        for (let i = 0; i < notifList.contentItem.children.length; i++) {
            let child = notifList.contentItem.children[i];
            if (child && typeof child.triggerClearSlide === "function") {
                if (child.y + child.height >= notifList.contentY && child.y <= notifList.contentY + notifList.height) {
                    visibleDelegates.push(child);
                }
            }
        }

        visibleDelegates.sort((a, b) => a.y - b.y);

        if (visibleDelegates.length === 0) {
            root.clearAllNotifs();
            root.isClearingNotifs = false;
            return;
        }

        let step = 50;
        let totalTime = 0;
        for (let i = 0; i < visibleDelegates.length; i++) {
            let d = i * step;
            visibleDelegates[i].triggerClearSlide(d);
            totalTime = d + 220;
        }

        clearFinishTimer.interval = totalTime + 40;
        clearFinishTimer.start();
    }

    Connections {
        target: Config
        function onSettingsLoaded() {
            let n = Config.getSetting("notifications", { "dnd": false });
            root.dndEnabled = Boolean(n && n.dnd);
        }
    }

    Rectangle {
        id: shadowRect
        anchors.fill: parent
        anchors.topMargin: root.s(2)
        anchors.bottomMargin: -root.s(2)
        radius: root.cornerRadius
        color: root.shadowColor
        visible: root.hasShadow && !ThemeBackend.glassActive
    }

    Rectangle {
        id: bgRect
        anchors.fill: parent
        radius: root.cornerRadius
        color: bgGlass.active ? "transparent" : root.baseColor
        clip: true

        GlassFill {
            id: bgGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.surface0
            tintAmount: 0.3
        }

        WallpaperBlur {
            z: -1
            anchors.fill: parent
            radius: parent.radius
            standalone: true
            surfaceEnabled: root.standaloneBlur && root.visible
            screenOverride: root.blurScreen
            useSnapshot: root.blurScreen !== null
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.contentMargins
        spacing: root.s(8)

        RowLayout {
            layoutDirection: I18n.layoutDirection
            Layout.fillWidth: true
            spacing: root.s(8)

            Text {
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: !I18n.rtl ? root.s(4) : 0
                Layout.rightMargin: I18n.rtl ? root.s(4) : 0
                horizontalAlignment: I18n.textAlignment
                text: root.titleText
                font.family: ThemeBackend.fontFamily
                font.weight: Font.Bold
                font.pixelSize: root.s(12)
                color: ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.subtext0
            }

            Item { Layout.fillWidth: true }

            ClickButton {
                id: clearBtn
                Layout.preferredWidth: root.s(80)
                Layout.preferredHeight: root.s(32)
                horizontalPadding: root.s(10)
                cornerRadius: root.s(10)
                buttonText: I18n.t("syspanel.notifications.clear")
                textFontSize: root.s(11)
                buttonIcon: "󰅖"
                iconFontSize: root.s(14)
                accentColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                visible: NotificationManager.groupedHistory && NotificationManager.groupedHistory.count > 0
                enabled: !root.isClearingNotifs

                onTriggered: {
                    root.animateClear();
                }
            }

            ClickButton {
                id: dndBtn
                Layout.preferredWidth: root.s(86)
                Layout.preferredHeight: root.s(32)
                horizontalPadding: root.s(10)
                cornerRadius: root.s(10)
                buttonText: root.dndEnabled ? I18n.t("syspanel.notifications.silent") : I18n.t("syspanel.notifications.mute")
                textFontSize: root.s(11)
                buttonIcon: root.dndEnabled ? "󰂛" : "󰂚"
                iconFontSize: root.s(14)
                accentColor: root.dndEnabled ? ThemeBackend.blue : ThemeBackend.surface1
                textColor: root.dndEnabled ? ThemeBackend.crust : ThemeBackend.text

                onTriggered: {
                    root.dndEnabled = !root.dndEnabled;
                    let n = Config.getSetting("notifications", { "dnd": false });
                    if (typeof n !== "object" || n === null) n = {};
                    n.dnd = root.dndEnabled;
                    Config.setSetting("notifications", n);
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            Loader {
                id: emptyStateLoader
                anchors.centerIn: parent
                active: root.visible && (!NotificationManager.groupedHistory || NotificationManager.groupedHistory.count === 0)
                visible: active
                sourceComponent: Component {
                    ColumnLayout {
                        spacing: root.s(8)

                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: root.showEmptyGraphic ? root.emptyGraphicSize : root.s(48)
                            Layout.preferredHeight: root.showEmptyGraphic ? root.emptyGraphicSize : root.s(48)
                            visible: true

                            ImageBox {
                                id: pushyImg
                                anchors.fill: parent
                                size: root.emptyGraphicSize
                                cornerRadius: root.s(0)
                                imageRadius: root.s(0)
                                readonly property string defaultGif: Festive.decorations ? "pushy-christmas.gif" : "pushy.gif"
                                source: root.emptyGraphicPath !== "" ? ("file://" + root.emptyGraphicPath) : (Caching.serpantinumDir ? ("file://" + Caching.serpantinumDir + "/assets/" + defaultGif) : Qt.resolvedUrl("../../../assets/" + defaultGif))
                                isGif: root.emptyGraphicPath === ""
                                playing: true
                                fillMode: Image.PreserveAspectFit
                                interactive: false
                                visible: root.showEmptyGraphic
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !root.showEmptyGraphic
                                text: "󰂚"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.s(40)
                                color: ThemeBackend.surface2
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: I18n.t("syspanel.notifications.empty")
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Medium
                            font.pixelSize: root.s(12)
                            color: ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.overlay0
                        }
                    }
                }
            }

            ListView {
                id: notifList
                readonly property real glassScrollY: contentY
                anchors.fill: parent
                model: (root.visible || root.isClearingNotifs) ? NotificationManager.groupedHistory : null
                spacing: root.s(12)
                cacheBuffer: Math.round(root.s(120))
                clip: true
                interactive: !root.isClearingNotifs && (contentHeight > height)
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {
                    active: notifList.moving || notifList.movingVertically
                    width: root.s(4)
                    policy: ScrollBar.AsNeeded
                    contentItem: Rectangle { implicitWidth: root.s(4); radius: root.s(2); color: ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.text, 0.45) : ThemeBackend.surface2 }
                }

                add: Transition {
                    NumberAnimation { property: "scale"; from: 0.96; to: 1.0; duration: 250; easing.type: Easing.OutQuint }
                    NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 250; easing.type: Easing.OutQuint }
                }
                remove: Transition {
                    NumberAnimation { property: "opacity"; to: 0.0; duration: 250; easing.type: Easing.OutQuint }
                }

                delegate: Item {
                    id: groupWrapper
                    width: ListView.view ? ListView.view.width : 0
                    height: isSingle ? (singleNotifLoader.item ? singleNotifLoader.item.implicitHeight : 0) : (groupLoader.item ? groupLoader.item.implicitHeight : 0)
                    implicitHeight: height

                    property var memberList: []
                    property string currentItemsJson: typeof itemsJson !== "undefined" ? itemsJson : "[]"
                    property bool draggingV: false

                    property string customType: {
                        let first = (memberList && memberList.length > 0 && memberList[0]) ? memberList[0] : null;
                        let candidate = first || { appName: (typeof displayName !== "undefined" ? displayName : ""), image: "" };
                        let resolved = NotificationManager.resolveType(candidate, "../../notifications/types/");
                        if (resolved.id === "battery") return "system";
                        if (resolved.id !== "default") return resolved.id;
                        let appn = (first && first.appName) ? first.appName : (typeof displayName !== "undefined" ? displayName : "");
                        if (String(appn || "").toLowerCase().trim() === I18n.t("sysnotif.battery.app_name", "System").toLowerCase().trim()) return "system";
                        return "default";
                    }

                    onCurrentItemsJsonChanged: {
                        let arr = [];
                        try { if (currentItemsJson) arr = JSON.parse(currentItemsJson); } catch (e) { console.warn("NotificationBox: parsing items failed", e); }
                        
                        let canReuse = (arr.length === memberList.length);
                        if (canReuse) {
                            for (let i = 0; i < arr.length; i++) {
                                if (arr[i].uid !== memberList[i].uid || arr[i].timestamp !== memberList[i].timestamp) { canReuse = false; break; }
                            }
                        }

                        if (canReuse) {
                            if (isSingle && singleNotifLoader.item && typeof singleNotifLoader.item.forceRead === "function") {
                                singleNotifLoader.item.forceRead(arr[0].read);
                            } else if (!isSingle) {
                                let rep = (groupLoader.item && groupLoader.item.memberRepeaterItem) ? groupLoader.item.memberRepeaterItem : null;
                                if (rep) {
                                    for (let i = 0; i < rep.count; i++) {
                                        let loader = rep.itemAt(i);
                                        if (loader && loader.item && typeof loader.item.forceRead === "function") {
                                            loader.item.forceRead(arr[i].read);
                                        }
                                    }
                                }
                                for (let i = 0; i < arr.length && i < memberList.length; i++) {
                                    memberList[i].read = arr[i].read;
                                }
                            }
                        } else {
                            memberList = arr;
                        }
                    }

                    Component.onCompleted: {
                        let arr = [];
                        try { if (currentItemsJson) arr = JSON.parse(currentItemsJson); } catch (e) { console.warn("NotificationBox: parsing items failed", e); }
                        memberList = arr;
                        if (typeof groupKey !== "undefined" && root.expandedGroups[groupKey]) {
                            isExpanded = true;
                            groupExpandProgress = 1.0;
                        }
                        _ready = true;
                    }

                    property int memberCount: typeof count !== "undefined" ? count : memberList.length
                    property bool isSingle: memberCount === 1
                    property bool _ready: false
                    property bool isExpanded: false
                    onIsExpandedChanged: {
                        if (typeof groupKey !== "undefined") {
                            root.setGroupExpanded(groupKey, isExpanded);
                        }
                    }
                    property real groupExpandProgress: isExpanded ? 1.0 : 0.0
                    Behavior on groupExpandProgress {
                        enabled: groupWrapper._ready && !groupWrapper.draggingV
                        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                    }

                    property real dragX: 0
                    property real dragY: 0
                    property bool isDismissing: false

                    property real clearDelay: 0
                    NumberAnimation {
                        id: clearSlideAnim
                        target: groupWrapper
                        property: "dragX"
                        to: notifList.width * 1.2
                        duration: 250
                        easing.type: Easing.OutQuad
                    }
                    Timer {
                        id: clearSlideTimer
                        interval: groupWrapper.clearDelay
                        onTriggered: clearSlideAnim.start()
                    }
                    function triggerClearSlide(delayMs) {
                        clearDelay = delayMs;
                        clearSlideTimer.start();
                    }

                    transform: Translate {
                        x: groupWrapper.dragX
                        y: groupWrapper.dragY
                    }
                    opacity: Math.max(0.0, 1.0 - (Math.abs(groupWrapper.dragX) / (groupWrapper.width * 0.75)))

                    NumberAnimation {
                        id: groupResetAnim
                        target: groupWrapper
                        property: "dragX"
                        from: groupWrapper.dragX
                        to: 0
                        duration: 250
                        easing.type: Easing.OutCubic
                    }

                    NumberAnimation {
                        id: groupResetAnimY
                        target: groupWrapper
                        property: "dragY"
                        from: groupWrapper.dragY
                        to: 0
                        duration: 250
                        easing.type: Easing.OutCubic
                    }

                    NumberAnimation {
                        id: groupDismissAnim
                        target: groupWrapper
                        property: "dragX"
                        from: groupWrapper.dragX
                        to: 0
                        duration: 250
                        easing.type: Easing.OutQuad
                        onFinished: NotificationManager.dismissGroup(groupKey)
                    }

                    QtObject {
                        id: singleDelegateWrapper
                        property var nData: memberList.length > 0 ? memberList[0] : null
                        property var nUid: nData && nData.uid !== undefined ? nData.uid : -1
                        property var realNotif: NotificationManager.liveNotifs && nUid !== -1 ? NotificationManager.liveNotifs[nUid] : null
                        property bool isPopupContext: false
                        property var actionArray: {
                            try {
                                let aj = nData ? nData.actionsJson : "";
                                return aj ? JSON.parse(aj) : [];
                            } catch (e) {
                                return [];
                            }
                        }
                        function removeThisNotif() {
                            if (nUid !== -1) {
                                NotificationManager.dismissNotification(nUid);
                            }
                        }
                    }

                    Loader {
                        id: singleNotifLoader
                        anchors.left: parent.left
                        anchors.right: parent.right
                        visible: isSingle
                        active: isSingle
                        source: {
                            if (!isSingle) return "";
                            let nData = memberList.length > 0 ? memberList[0] : null;
                            let candidate = nData || { appName: displayName || "", image: "" };
                            return NotificationManager.resolveType(candidate, "../../notifications/types/").componentUrl;
                        }
                        onLoaded: {
                            if (item) {
                                item.root = root.rootContext ? root.rootContext : root;
                                item.delegateWrapper = singleDelegateWrapper;
                                item.model = memberList.length > 0 ? memberList[0] : null;
                                if (item.hasOwnProperty("showIcon")) item.showIcon = true;
                            }
                        }
                    }

                    Binding {
                        target: singleNotifLoader.item
                        property: "model"
                        value: memberList.length > 0 ? memberList[0] : null
                        when: singleNotifLoader.item !== null
                    }

                    Loader {
                        id: groupLoader
                        anchors.left: parent.left
                        anchors.right: parent.right
                        visible: !groupWrapper.isSingle
                        active: !groupWrapper.isSingle
                        sourceComponent: Component {
                            Item {
                                id: groupTransformItem
                                readonly property var memberRepeaterItem: membersLoader.item ? membersLoader.item.repeater : null
                                implicitHeight: groupCol.implicitHeight
                                Behavior on implicitHeight { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                        ColumnLayout {
                            id: groupCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            spacing: root.s(8)

                            Item {
                                id: groupHeaderWrapper
                                Layout.fillWidth: true
                                Layout.preferredHeight: groupStyle.isChristmas ? root.s(72) : root.s(60)

                                Item {
                                    id: groupStyle
                                    visible: false
                                    readonly property string styleType: groupWrapper.customType === "system" ? "battery" : groupWrapper.customType
                                    readonly property string cardStyle: {
                                        let n = Config.rawSettings ? Config.rawSettings.notifications : null;
                                        let v = n ? n[styleType + "Style"] : undefined;
                                        return v ? String(v) : "classic";
                                    }
                                    readonly property bool isChristmas: cardStyle === "christmas"
                                    readonly property bool isMaterial: cardStyle === "material"
                                    readonly property bool styled: isChristmas || isMaterial
                                    function s(v) { return root.s(v); }
                                    readonly property real cardRadius: isChristmas ? Math.max(root.cardRadius, root.s(16)) : (isMaterial ? Math.max(root.cardRadius, root.s(20)) : root.cardRadius)
                                    readonly property real contentTopPad: (groupHeaderWrapper.height - root.s(40)) / 2
                                    readonly property color accentColor: isChristmas ? Festive.green : ThemeBackend.mauve
                                    readonly property bool decorActive: groupHeaderWrapper.visible && root.visible
                                    readonly property bool isHovered: groupHeaderMa.containsMouse
                                    readonly property bool showIcon: true
                                    readonly property int urgency: 1
                                    readonly property real timestamp: typeof latestTimestamp !== "undefined" && latestTimestamp ? latestTimestamp : 1
                                    readonly property color surface: isChristmas ? Qt.tint(ThemeBackend.surface1, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.08)) : (isMaterial ? Qt.tint(ThemeBackend.surface1, Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.07)) : ThemeBackend.surface1)

                                    function loadDecor(loader, file) {
                                        if (file === "") loader.source = "";
                                        else loader.setSource(Qt.resolvedUrl("../../notifications/styles/" + file), { card: groupStyle });
                                    }
                                }

                                Rectangle {
                                    id: groupHeaderMask
                                    anchors.fill: groupHeaderCard
                                    radius: groupStyle.cardRadius
                                    visible: false
                                    layer.enabled: groupStyle.styled && root.visible
                                }

                                Rectangle {
                                    id: groupUnderShadow
                                    visible: !ThemeBackend.glassActive && !groupWrapper.isExpanded && groupWrapper.memberCount > 1
                                    anchors.fill: groupHeaderCard
                                    anchors.topMargin: root.s(1.5)
                                    anchors.bottomMargin: -root.s(1.5)
                                    radius: root.cardRadius
                                    color: Qt.rgba(0, 0, 0, 0.15)
                                    z: -2
                                    opacity: Math.max(0.0, 1.0 - groupWrapper.groupExpandProgress * 2.0)
                                }

                                Rectangle {
                                    id: stackCard1
                                    visible: !groupWrapper.isExpanded && groupWrapper.memberCount > 1
                                    anchors.left: groupHeaderCard.left
                                    anchors.right: groupHeaderCard.right
                                    anchors.top: groupHeaderCard.top
                                    anchors.leftMargin: root.s(4)
                                    anchors.rightMargin: root.s(4)
                                    anchors.topMargin: root.s(4)
                                    height: groupHeaderCard.height
                                    radius: groupStyle.cardRadius
                                    color: stackGlass.active ? "transparent" : ThemeBackend.faded(Qt.darker(ThemeBackend.surface1, 1.08))
                                    z: -1
                                    opacity: Math.max(0.0, 1.0 - groupWrapper.groupExpandProgress * 2.0)

                                    GlassFill {
                                        id: stackGlass
                                        anchors.fill: parent
                                        radius: parent.radius
                                        tintColor: ThemeBackend.surface1
                                        tintAmount: 0.3
                                        press: 0.1
                                    }
                                }

                                Rectangle {
                                    id: groupCardShadow
                                    anchors.fill: groupHeaderCard
                                    anchors.topMargin: Math.max(0, groupWrapper.dragY * 0.4)
                                    anchors.bottomMargin: -Math.max(0, groupWrapper.dragY * 0.4)
                                    radius: root.cardRadius
                                    color: Qt.rgba(0, 0, 0, Math.min(0.18, Math.max(0, groupWrapper.dragY / root.s(3.5)) * 0.18))
                                    visible: groupWrapper.dragY > 0 && !ThemeBackend.glassActive
                                    z: -1
                                }

                                Rectangle {
                                    id: groupHeaderCard
                                    anchors.fill: parent
                                    radius: groupStyle.cardRadius
                                    property color baseColor: (typeof unreadCount !== "undefined" && unreadCount > 0) ? Qt.lighter(groupStyle.surface, 1.05) : groupStyle.surface
                                    layer.enabled: groupStyle.styled && root.visible
                                    layer.smooth: true
                                    layer.effect: MultiEffect {
                                        maskEnabled: true
                                        maskSource: groupHeaderMask
                                        maskThresholdMin: 0.5
                                        maskSpreadAtMin: 1.0
                                    }
                                    color: headerGlass.active ? "transparent" : ThemeBackend.faded((groupHeaderMa.pressed && !groupHeaderMa.draggingH && !groupHeaderMa.draggingV) ? Qt.darker(baseColor, 1.1) : (groupHeaderMa.containsMouse && !groupHeaderMa.draggingH && !groupHeaderMa.draggingV ? Qt.lighter(baseColor, 1.05) : baseColor))
                                    scale: (groupHeaderMa.pressed && !groupHeaderMa.draggingH && !groupHeaderMa.draggingV) ? 0.98 : 1.0
                                    Behavior on color { enabled: !groupHeaderMa.draggingH && !groupHeaderMa.draggingV; ColorAnimation { duration: 150 } }
                                    Behavior on scale { enabled: !groupHeaderMa.draggingH && !groupHeaderMa.draggingV; NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }
                                    clip: true

                                    GlassFill {
                                        id: headerGlass
                                        anchors.fill: parent
                                        radius: parent.radius
                                        tintColor: parent.baseColor
                                        tintAmount: 0.3
                                        press: groupHeaderMa.pressed ? 0.8 : (groupHeaderMa.containsMouse ? 0.2 : 0)
                                        Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                                    }

                                    Loader {
                                        id: groupDecorUnder
                                        anchors.fill: parent
                                        readonly property string file: groupStyle.isChristmas ? "ChristmasUnder.qml" : (groupStyle.isMaterial ? "MaterialDecor.qml" : "")
                                        onFileChanged: groupStyle.loadDecor(groupDecorUnder, file)
                                        Component.onCompleted: groupStyle.loadDecor(groupDecorUnder, file)
                                    }

                                    MouseArea {
                                        id: groupHeaderMa
                                        anchors.fill: parent
                                        z: 0
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        acceptedButtons: Qt.LeftButton
                                        property real startRootX: 0
                                        property real startRootY: 0
                                        property bool draggingH: false
                                        property bool draggingV: false
                                        onDraggingVChanged: groupWrapper.draggingV = draggingV

                                        onPressed: (mouse) => {
                                            let pt = mapToItem(root, mouse.x, mouse.y);
                                            startRootX = pt.x;
                                            startRootY = pt.y;
                                            draggingH = false;
                                            draggingV = false;
                                            groupResetAnim.stop();
                                            groupResetAnimY.stop();
                                        }

                                        onPositionChanged: (mouse) => {
                                            if (!pressed) return;
                                            let pt = mapToItem(root, mouse.x, mouse.y);
                                            let dx = pt.x - startRootX;
                                            let dy = pt.y - startRootY;

                                            if (!draggingH && !draggingV) {
                                                if (Math.abs(dx) > root.s(6) && Math.abs(dx) > Math.abs(dy)) {
                                                    draggingH = true;
                                                    groupHeaderMa.preventStealing = true;
                                                } else if (Math.abs(dy) > root.s(6) && Math.abs(dy) >= Math.abs(dx)) {
                                                    draggingV = true;
                                                    groupHeaderMa.preventStealing = true;
                                                }
                                            }

                                            if (draggingH) {
                                                groupWrapper.dragX = dx;
                                            } else if (draggingV) {
                                                groupWrapper.dragY = dy > 0 ? Math.min(root.s(3.5), Math.sqrt(dy) * root.s(0.5)) : 0;
                                                let targetProg = groupWrapper.isExpanded ? Math.max(0.0, Math.min(1.0, 1.0 + (dy / root.s(90)))) : Math.max(0.0, Math.min(1.0, dy / root.s(90)));
                                                groupWrapper.groupExpandProgress = targetProg;
                                            }
                                        }

                                        onReleased: (mouse) => {
                                            groupHeaderMa.preventStealing = false;
                                            if (draggingH) {
                                                let threshold = groupHeaderCard.width * 0.18;
                                                if (Math.abs(groupWrapper.dragX) > threshold) {
                                                    groupWrapper.isDismissing = true;
                                                    groupDismissAnim.from = groupWrapper.dragX;
                                                    groupDismissAnim.to = groupWrapper.dragX > 0 ? groupHeaderCard.width * 1.2 : -groupHeaderCard.width * 1.2;
                                                    groupDismissAnim.start();
                                                } else {
                                                    groupResetAnim.from = groupWrapper.dragX;
                                                    groupResetAnim.start();
                                                }
                                                draggingH = false;
                                            } else if (draggingV) {
                                                groupResetAnimY.from = groupWrapper.dragY;
                                                groupResetAnimY.start();
                                                if (!groupWrapper.isExpanded && groupWrapper.groupExpandProgress > 0.35) {
                                                    groupWrapper.isExpanded = true;
                                                    NotificationManager.markGroupRead(groupKey);
                                                } else if (groupWrapper.isExpanded && groupWrapper.groupExpandProgress < 0.65) {
                                                    groupWrapper.isExpanded = false;
                                                }
                                                groupWrapper.groupExpandProgress = Qt.binding(() => groupWrapper.isExpanded ? 1.0 : 0.0);
                                                draggingV = false;
                                            } else {
                                                groupWrapper.isExpanded = !groupWrapper.isExpanded;
                                                groupWrapper.groupExpandProgress = Qt.binding(() => groupWrapper.isExpanded ? 1.0 : 0.0);
                                                if (groupWrapper.isExpanded) {
                                                    NotificationManager.markGroupRead(groupKey);
                                                }
                                            }
                                        }

                                        onCanceled: {
                                            groupHeaderMa.preventStealing = false;
                                            if (draggingH) {
                                                groupResetAnim.from = groupWrapper.dragX;
                                                groupResetAnim.start();
                                                draggingH = false;
                                            }
                                            if (draggingV) {
                                                groupResetAnimY.from = groupWrapper.dragY;
                                                groupResetAnimY.start();
                                                groupWrapper.groupExpandProgress = Qt.binding(() => groupWrapper.isExpanded ? 1.0 : 0.0);
                                                draggingV = false;
                                            }
                                        }
                                    }

                                    RowLayout {
                                        layoutDirection: I18n.layoutDirection
                                        z: 1
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.leftMargin: root.s(10)
                                        anchors.rightMargin: root.s(10)
                                        spacing: root.s(10)

                                        Item {
                                            Layout.alignment: Qt.AlignVCenter
                                            Layout.preferredWidth: root.s(40)
                                            Layout.preferredHeight: root.s(40)

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: root.s(10)
                                                visible: !groupStyle.isMaterial
                                                color: groupIconGlass.active ? "transparent" : ThemeBackend.faded(ThemeBackend.surface2)

                                                GlassFill {
                                                    id: groupIconGlass
                                                    anchors.fill: parent
                                                    radius: parent.radius
                                                    tintColor: ThemeBackend.surface2
                                                    tintAmount: 0.35
                                                    tintStrength: 1.0
                                                }
                                            }

                                            Rectangle {
                                                anchors.fill: parent
                                                anchors.margins: root.s(5)
                                                radius: root.s(5)
                                                color: "transparent"
                                                clip: true

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: groupWrapper.customType === "screenshot"
                                                    text: "󰄀"
                                                    font.family: ThemeBackend.iconFont
                                                    font.pixelSize: root.s(22)
                                                    color: ThemeBackend.mauve
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: groupWrapper.customType === "weather"
                                                    text: "󰖕"
                                                    font.family: ThemeBackend.iconFont
                                                    font.pixelSize: root.s(22)
                                                    color: ThemeBackend.peach
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: groupWrapper.customType === "system"
                                                    text: "󰒓"
                                                    font.family: ThemeBackend.iconFont
                                                    font.pixelSize: root.s(22)
                                                    color: ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.subtext0
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: groupWrapper.customType === "update"
                                                    text: "󰚰"
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: root.s(22)
                                                    color: ThemeBackend.green
                                                }

                                                Image {
                                                    id: groupHeaderIcon
                                                    anchors.fill: parent
                                                    source: {
                                                        if (groupWrapper.customType !== "default") return "";
                                                        let ic = "";
                                                        if (typeof icon !== "undefined" && icon) {
                                                            ic = icon;
                                                        } else if (typeof appIcon !== "undefined" && appIcon) {
                                                            ic = appIcon;
                                                        } else if (groupWrapper.memberList && groupWrapper.memberList.length > 0) {
                                                            let first = groupWrapper.memberList[0];
                                                            if (first) {
                                                                ic = first.appIcon || first.icon || first.iconPath || "";
                                                            }
                                                        }
                                                        return AppMatcher.iconSource(ic);
                                                    }
                                                    sourceSize: Qt.size(48, 48)
                                                    fillMode: Image.PreserveAspectFit
                                                    visible: groupWrapper.customType === "default" && status === Image.Ready && source !== "" && !AppMatcher.iconMissing(groupHeaderIcon)
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    anchors.horizontalCenterOffset: 1
                                                    anchors.verticalCenterOffset: -1
                                                    visible: groupWrapper.customType === "default" && !groupHeaderIcon.visible
                                                    text: "󰋽"
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: root.s(22)
                                                    color: ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.subtext0
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignVCenter
                                            spacing: root.s(2)

                                            RowLayout {
                                                layoutDirection: I18n.layoutDirection
                                                Layout.fillWidth: true
                                                spacing: root.s(4)

                                                Text {
                                                    text: displayName
                                                    font.family: ThemeBackend.fontFamily
                                                    font.weight: Font.Bold
                                                    font.pixelSize: root.s(13)
                                                    color: ThemeBackend.text
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    text: "·"
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: root.s(11)
                                                    color: ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.subtext1
                                                    visible: opacity > 0.001
                                                    opacity: Math.max(0.0, 1.0 - groupWrapper.groupExpandProgress * 2.0)
                                                }

                                                Text {
                                                    id: headerTimeLabel
                                                    property string timeText: ""
                                                    function updateTimeText() {
                                                        let timestamp = latestTimestamp || Date.now();
                                                        let diff = Math.floor((Date.now() - timestamp) / 1000);
                                                        if (diff < 60) timeText = "now";
                                                        else if (diff < 3600) { let m = Math.floor(diff / 60); timeText = m + "m"; }
                                                        else if (diff < 86400) { let h = Math.floor(diff / 3600); timeText = h + "h"; }
                                                        else { let d = Math.floor(diff / 86400); timeText = d + "d"; }
                                                    }
                                                    Timer { interval: 30000; running: parent.visible && root.visible; repeat: true; onTriggered: parent.updateTimeText() }
                                                    onVisibleChanged: if (visible) updateTimeText()
                                                    Component.onCompleted: updateTimeText()
                                                    text: timeText
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: root.s(11)
                                                    color: ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.subtext1
                                                    visible: opacity > 0.001
                                                    opacity: Math.max(0.0, 1.0 - groupWrapper.groupExpandProgress * 2.0)
                                                }

                                                Item { Layout.fillWidth: true }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: {
                                                    if (latestSummary && latestBody) return latestSummary + ": " + latestBody;
                                                    if (latestBody) return latestBody;
                                                    if (latestSummary) return latestSummary;
                                                    return "";
                                                }
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: root.s(11)
                                                color: ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.subtext0
                                                elide: Text.ElideRight
                                                maximumLineCount: 1
                                                visible: opacity > 0.001 && text !== ""
                                                opacity: Math.max(0.0, 1.0 - groupWrapper.groupExpandProgress * 2.0)
                                                Layout.preferredHeight: (1.0 - groupWrapper.groupExpandProgress) * implicitHeight
                                                clip: true
                                            }
                                        }

                                        RowLayout {
                                            Layout.alignment: Qt.AlignVCenter
                                            spacing: root.s(8)

                                            Item {
                                                Layout.preferredWidth: Math.max(root.s(30), countText.implicitWidth + root.s(10))
                                                Layout.preferredHeight: root.s(30)

                                                Rectangle {
                                                    anchors.fill: parent
                                                    radius: root.s(8)
                                                    color: countGlass.active ? "transparent" : ThemeBackend.faded(ThemeBackend.surface2)

                                                    GlassFill {
                                                        id: countGlass
                                                        anchors.fill: parent
                                                        radius: parent.radius
                                                        tintColor: ThemeBackend.surface2
                                                        tintAmount: 0.35
                                                        tintStrength: 1.0
                                                    }
                                                }

                                                Text {
                                                    id: countText
                                                    anchors.centerIn: parent
                                                    text: groupWrapper.memberCount
                                                    font.family: ThemeBackend.fontFamily
                                                    font.weight: Font.Bold
                                                    font.pixelSize: root.s(12)
                                                    color: ThemeBackend.text
                                                }

                                                Rectangle {
                                                    width: root.s(8)
                                                    height: root.s(8)
                                                    radius: root.s(4)
                                                    color: ThemeBackend.red
                                                    anchors.top: parent.top
                                                    anchors.right: parent.right
                                                    anchors.topMargin: -root.s(2)
                                                    anchors.rightMargin: -root.s(2)
                                                    visible: typeof unreadCount !== "undefined" && unreadCount > 0
                                                }
                                            }

                                            FlipIcon {
                                                id: groupExpandButton
                                                Layout.preferredWidth: size
                                                Layout.preferredHeight: size
                                                size: root.s(30)
                                                cornerRadius: root.s(8)
                                                accentColor: ThemeBackend.surface2
                                                iconColor: (isHoveredOrHighlighted || ThemeBackend.liquidGlass) ? ThemeBackend.text : ThemeBackend.subtext1
                                                autoToggle: false
                                                flipped: groupWrapper.groupExpandProgress > 0.5
                                                onClicked: {
                                                    groupWrapper.isExpanded = !groupWrapper.isExpanded;
                                                    groupWrapper.groupExpandProgress = Qt.binding(() => groupWrapper.isExpanded ? 1.0 : 0.0);
                                                    if (groupWrapper.isExpanded) {
                                                        NotificationManager.markGroupRead(groupKey);
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Loader {
                                        id: groupDecorOver
                                        anchors.fill: parent
                                        z: 2
                                        readonly property string file: groupStyle.isChristmas ? "ChristmasOver.qml" : ""
                                        onFileChanged: groupStyle.loadDecor(groupDecorOver, file)
                                        Component.onCompleted: groupStyle.loadDecor(groupDecorOver, file)
                                    }
                                }
                            }

                            Item {
                                id: expandedMembersContainer
                                Layout.fillWidth: true
                                Layout.preferredHeight: (membersLoader.item ? membersLoader.item.implicitHeight : 0) * groupWrapper.groupExpandProgress
                                implicitHeight: (membersLoader.item ? membersLoader.item.implicitHeight : 0) * groupWrapper.groupExpandProgress
                                opacity: Math.max(0.0, (groupWrapper.groupExpandProgress - 0.15) / 0.85)
                                visible: groupWrapper.groupExpandProgress > 0.001
                                clip: true

                                Loader {
                                    id: membersLoader
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    active: groupWrapper.isExpanded || groupWrapper.groupExpandProgress > 0.001
                                    sourceComponent: Component {
                                        RowLayout {
                                            id: membersRowLayout
                                            readonly property alias repeater: memberRepeater
                                            layoutDirection: I18n.layoutDirection
                                            spacing: root.s(8)

                                            Item {
                                                Layout.preferredWidth: root.s(14)
                                                Layout.fillHeight: true

                                                Rectangle {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    anchors.top: parent.top
                                                    anchors.bottom: parent.bottom
                                                    anchors.bottomMargin: root.s(8)
                                                    width: Math.max(1, root.s(2))
                                                    radius: root.s(1)
                                                    color: ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.text, 0.35) : Qt.rgba(ThemeBackend.surface2.r, ThemeBackend.surface2.g, ThemeBackend.surface2.b, 0.7)
                                                }
                                            }

                                            ColumnLayout {
                                                id: membersCol
                                                Layout.fillWidth: true
                                                spacing: root.s(8)

                                                Repeater {
                                                    id: memberRepeater
                                                    model: groupWrapper.memberList

                                                    delegate: Loader {
                                                        id: memberNotifLoader
                                                        Layout.fillWidth: true

                                                        property var memberData: modelData
                                                        property var memberUid: memberData && memberData.uid !== undefined ? memberData.uid : -1

                                                        QtObject {
                                                            id: memberDelegateWrapper
                                                            property var nData: memberData
                                                            property var nUid: memberUid
                                                            property var realNotif: NotificationManager.liveNotifs && memberUid !== -1 ? NotificationManager.liveNotifs[memberUid] : null
                                                            property bool isPopupContext: false
                                                            property var actionArray: {
                                                                try {
                                                                    let aj = memberData ? memberData.actionsJson : "";
                                                                    return aj ? JSON.parse(aj) : [];
                                                                } catch (e) {
                                                                    return [];
                                                                }
                                                            }
                                                            function removeThisNotif() {
                                                                if (memberUid !== -1) {
                                                                    NotificationManager.dismissNotification(memberUid);
                                                                }
                                                            }
                                                        }

                                                        source: {
                                                            if (!memberData) return "";
                                                            return NotificationManager.resolveType({
                                                                appName: memberData.appName || displayName || "",
                                                                image: memberData.image || memberData.imagePath || ""
                                                            }, "../../notifications/types/").componentUrl;
                                                        }

                                                        onLoaded: {
                                                            if (item) {
                                                                item.root = root.rootContext ? root.rootContext : root;
                                                                item.delegateWrapper = memberDelegateWrapper;
                                                                item.model = memberData;
                                                                if (item.hasOwnProperty("showIcon")) item.showIcon = true;
                                                            }
                                                        }

                                                        Binding {
                                                            target: memberNotifLoader.item
                                                            property: "model"
                                                            value: memberData
                                                            when: memberNotifLoader.item !== null
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                        }
                    }
                }
            }
        }
    }
}
