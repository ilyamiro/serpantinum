import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import "../"
import "../reusables"

Rectangle {
    id: typeRoot
    width: parent ? parent.width : 0
    implicitHeight: visualItem.implicitHeight
    color: "transparent"

    property var model
    property var root
    property var delegateWrapper
    property bool expanded: false
    property real expandProgress: expanded ? 1.0 : 0.0
    Behavior on expandProgress {
        enabled: !cardHover.draggingV
        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
    }

    property bool showIcon: true
    property bool hasAppIcon: false
    readonly property color mutedText: ThemeBackend.liquidGlass ? ThemeBackend.subtext0 : (ThemeBackend.blurBackground ? ThemeBackend.text : ThemeBackend.subtext1)
    readonly property color bodyText: ThemeBackend.blurBackground ? ThemeBackend.text : ThemeBackend.subtext0
    property int urgency: model && typeof model.urgency !== "undefined" ? model.urgency : 1

    readonly property bool isDragging: cardHover.draggingH || cardHover.draggingV
    readonly property bool isHovered: cardHover.containsMouse || cardHover.pressed || isDragging
    readonly property bool isPopup: delegateWrapper && delegateWrapper.isPopupContext ? true : false

    property string styleType: "default"
    property string cardStyle: {
        let n = Config.rawSettings ? Config.rawSettings.notifications : null;
        let v = n ? n[styleType + "Style"] : undefined;
        return v ? String(v) : "classic";
    }
    readonly property bool isChristmas: cardStyle === "christmas"
    readonly property bool isMaterial: cardStyle === "material"
    readonly property bool decorActive: visible && (!Window.window || Window.window.visible)

    property color accentColor: isChristmas ? (urgency === 2 ? Festive.red : Festive.green) : (urgency === 2 ? ThemeBackend.red : (isMaterial ? ThemeBackend.mauve : ThemeBackend.blue))
    property real cardRadius: isChristmas ? Math.max(ThemeBackend.borderRadius, s(16)) : (isMaterial ? Math.max(ThemeBackend.borderRadius, s(20)) : ThemeBackend.borderRadius)
    property real contentTopPad: isChristmas ? s(20) : (isMaterial ? s(12) : s(10))
    property real contentBottomPad: isChristmas ? s(18) : (isMaterial ? s(12) : s(10))
    property color cardSurface: isChristmas ? Qt.tint(ThemeBackend.surface1, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.08)) : (isMaterial ? Qt.tint(ThemeBackend.surface1, Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.07)) : ThemeBackend.surface1)
    property bool roundClip: isChristmas || isMaterial
    property bool iconBoxVisible: !isMaterial
    property bool materialIconFrame: true
    property string dotGlyph: isChristmas ? "\uf2dc" : "•"
    property string dotFont: isChristmas ? ThemeBackend.iconFont : ThemeBackend.fontFamily
    property real dotSize: isChristmas ? s(9) : s(10)
    property color dotColor: isChristmas ? Festive.gold : (isMaterial ? accentColor : mutedText)
    property string decorUnderFile: isChristmas ? "ChristmasUnder.qml" : (isMaterial ? "MaterialDecor.qml" : "")
    property string decorOverFile: isChristmas ? "ChristmasOver.qml" : ""

    function loadStyleDecor(loader, file) {
        if (file === "") loader.source = "";
        else loader.setSource(Qt.resolvedUrl("styles/" + file), { card: typeRoot });
    }
    property string fullSummary: ""
    property string fullBody: ""
    property string combinedBodyText: fullBody
    property int msgCount: 1
    readonly property bool canExpand: fullBody.length > 50 || fullBody.indexOf("\n") !== -1 || !!(delegateWrapper && delegateWrapper.actionArray && delegateWrapper.actionArray.length > 0)

    property alias bgContent: bgContainer.data
    property alias decorUnder: decorUnderContainer.data
    property alias decorOver: decorOverContainer.data
    property bool iconFullBleed: false
    property alias iconArea: iconContainer.data
    property alias headerArea: headerContentContainer.data
    default property alias faceContent: innerLayout.data

    property bool overrideClick: false
    signal cardClicked()

    property real timestamp: model && model.timestamp ? model.timestamp : Date.now()
    property string timeText: ""

    property bool readState: model && typeof model.read !== "undefined" ? Boolean(model.read) : true
    function forceRead(r) { readState = r; }
    onModelChanged: {
        if (model) {
            readState = typeof model.read !== "undefined" ? Boolean(model.read) : true;
        }
    }

    property bool _soundPlayed: false
    property bool _destroyed: false

    Component.onDestruction: _destroyed = true

    function playPopupSound() {
        if (_destroyed || _soundPlayed) return;
        if (!typeRoot.isPopup) return;
        if (Math.abs(Date.now() - typeRoot.timestamp) > 3000) return;
        let cfg = Config.getSetting("notifications", { "sound": true, "soundFile": "", "dnd": false });
        if (cfg.dnd === true) return;
        let soundEnabled = cfg.sound !== undefined ? cfg.sound : true;
        let soundFile = cfg.soundFile !== undefined ? cfg.soundFile : "";
        if (!soundEnabled || soundFile === "") return;

        if (typeof Sounds !== "undefined") {
            _soundPlayed = true;
            Sounds.play(soundFile);
        }
    }

    onDelegateWrapperChanged: {
        Qt.callLater(playPopupSound);
        startLiquidArrive();
    }
    onIsPopupChanged: {
        if (isPopup) Qt.callLater(playPopupSound);
        startLiquidArrive();
    }

    function updateTimeText() {
        let now = new Date();
        let notifDate = new Date(timestamp);
        let diffSec = Math.floor((now.getTime() - notifDate.getTime()) / 1000);

        let fmt = (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.time && Config.rawSettings.bar.time.format !== undefined) ? Config.rawSettings.bar.time.format : "HH:mm";
        let timePart = "HH:mm";
        if (fmt.includes("hh:")) {
            timePart = Qt.formatDateTime(notifDate, "hh:mm AP");
        } else {
            timePart = Qt.formatDateTime(notifDate, "HH:mm");
        }

        if (diffSec < 60) {
            timeText = I18n.t("datetime.just_now");
            return;
        }

        let diffMin = Math.floor(diffSec / 60);
        if (diffMin < 60) {
            timeText = I18n.t("datetime.minutes_ago", { mins: diffMin });
            return;
        }

        let isSameDay = now.getFullYear() === notifDate.getFullYear() &&
                        now.getMonth() === notifDate.getMonth() &&
                        now.getDate() === notifDate.getDate();

        let yesterday = new Date(now);
        yesterday.setDate(yesterday.getDate() - 1);
        let isYesterday = yesterday.getFullYear() === notifDate.getFullYear() &&
                          yesterday.getMonth() === notifDate.getMonth() &&
                          yesterday.getDate() === notifDate.getDate();

        let diffDays = Math.floor(diffSec / 86400);

        if (isSameDay) {
            timeText = timePart;
        } else if (isYesterday) {
            timeText = I18n.t("datetime.yesterday", { time: timePart });
        } else if (diffDays < 7) {
            let dayName = notifDate.toLocaleDateString(Qt.locale(I18n.qtLocaleName), "dddd");
            timeText = dayName + " " + timePart;
        } else {
            timeText = Qt.formatDateTime(notifDate, "yyyy-MM-dd ") + timePart;
        }
    }

    Connections {
        target: typeof Config !== "undefined" ? Config : null
        function onSettingsLoaded() { updateTimeText(); }
    }

    Timer {
        interval: 10000
        running: typeRoot.visible && (!typeRoot.Window.window || typeRoot.Window.window.visible)
        repeat: true
        triggeredOnStart: true
        onTriggered: updateTimeText()
    }

    onTimestampChanged: updateTimeText()
    property real arrive: 0.0
    property bool _arrivePlayed: false
    readonly property real arriveOffsetX: (ThemeBackend.liquidGlass && typeRoot.isPopup)
        ? (typeRoot.arrive * s(56) * ((typeRoot.Window.window && typeRoot.Window.window.isLeft) ? -1 : 1))
        : 0
    readonly property real arriveOpacity: (ThemeBackend.liquidGlass && typeRoot.isPopup) ? (1.0 - typeRoot.arrive * 0.85) : 1.0

    function startLiquidArrive() {
        if (!ThemeBackend.liquidGlass || !typeRoot.isPopup || typeRoot._arrivePlayed) return;
        typeRoot._arrivePlayed = true;
        typeRoot.arrive = 1.0;
        arriveAnim.restart();
    }

    NumberAnimation {
        id: arriveAnim
        target: typeRoot
        property: "arrive"
        from: 1.0
        to: 0.0
        duration: 300
        easing.type: Easing.OutCubic
    }

    Component.onCompleted: {
        updateTimeText();
        Qt.callLater(playPopupSound);
        startLiquidArrive();
    }

    function s(val) { return root && typeof root.s === "function" ? root.s(val) : val; }

    function getActionIcon(idStr, textStr) {
        let i = (idStr || "").toLowerCase();
        let t = (textStr || "").toLowerCase();
        if (i.includes("reply") || t.includes("reply")) return "󰗊";
        if (i.includes("open") || t.includes("open")) return "󰏔";
        if (i.includes("close") || t.includes("close") || i.includes("dismiss") || t.includes("dismiss")) return "󰅖";
        if (i.includes("default")) return "󰍜";
        if (i.includes("accept") || t.includes("accept") || i.includes("join") || t.includes("join")) return "󰄬";
        if (i.includes("decline") || t.includes("decline") || i.includes("reject") || t.includes("reject")) return "󰅖";
        return "󰅂";
    }

    function doClose() {
        var n = delegateWrapper ? delegateWrapper.realNotif : null;
        if (n && typeof n.close === "function") {
            n.close();
        }
        if (delegateWrapper && typeof delegateWrapper.removeThisNotif === "function") {
            delegateWrapper.removeThisNotif();
        }
    }

    RetainableLock {
        object: delegateWrapper && delegateWrapper.realNotif ? delegateWrapper.realNotif : null
        locked: true
    }

    property real dragX: 0
    property real dragY: 0
    property bool isDismissing: false

    NumberAnimation {
        id: cardResetAnim
        target: typeRoot
        property: "dragX"
        from: typeRoot.dragX
        to: 0
        duration: 250
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: cardResetAnimY
        target: typeRoot
        property: "dragY"
        from: typeRoot.dragY
        to: 0
        duration: 250
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: cardDismissAnim
        target: typeRoot
        property: "dragX"
        from: typeRoot.dragX
        duration: 250
        easing.type: Easing.OutQuad
        onFinished: {
            doClose();
        }
    }

    MouseArea {
        id: cardHover
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        property real startRootX: 0
        property real startRootY: 0
        property bool draggingH: false
        property bool draggingV: false

        function getTrackingRoot() {
            if (root && typeof root.mapFromItem === "function") return root;
            if (typeRoot.Window && typeRoot.Window.contentItem) return typeRoot.Window.contentItem;
            return typeRoot;
        }

        onPressed: (mouse) => {
            if (mouse.button === Qt.RightButton) return;
            let r = getTrackingRoot();
            let pt = mapToItem(r, mouse.x, mouse.y);
            startRootX = pt.x;
            startRootY = pt.y;
            draggingH = false;
            draggingV = false;
            cardResetAnim.stop();
            cardResetAnimY.stop();
        }

        onPositionChanged: (mouse) => {
            if (!pressed || pressedButtons !== Qt.LeftButton) return;
            let r = getTrackingRoot();
            let pt = mapToItem(r, mouse.x, mouse.y);
            let dx = pt.x - startRootX;
            let dy = pt.y - startRootY;

            if (!draggingH && !draggingV) {
                if (Math.abs(dx) > s(6) && Math.abs(dx) > Math.abs(dy)) {
                    draggingH = true;
                    cardHover.preventStealing = true;
                } else if (Math.abs(dy) > s(6) && Math.abs(dy) >= Math.abs(dx)) {
                    if (typeRoot.canExpand) {
                        draggingV = true;
                        cardHover.preventStealing = true;
                    }
                }
            }

            if (draggingH) {
                typeRoot.dragX = dx;
            } else if (draggingV && typeRoot.canExpand) {
                typeRoot.dragY = dy > 0 ? Math.min(s(3.5), Math.sqrt(dy) * s(0.5)) : 0;
                let targetProg = typeRoot.expanded ? Math.max(0.0, Math.min(1.0, 1.0 + (dy / s(90)))) : Math.max(0.0, Math.min(1.0, dy / s(90)));
                typeRoot.expandProgress = targetProg;
            }
        }

        onReleased: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                let cfg = Config.getSetting("notifications", {});
                if (!cfg || cfg.rightClickClose !== false) {
                    typeRoot.isDismissing = true;
                    typeRoot.doClose();
                }
                return;
            }
            cardHover.preventStealing = false;
            if (draggingH) {
                let threshold = typeRoot.width * 0.18;
                if (Math.abs(typeRoot.dragX) > threshold) {
                    typeRoot.isDismissing = true;
                    cardDismissAnim.from = typeRoot.dragX;
                    cardDismissAnim.to = typeRoot.dragX > 0 ? typeRoot.width * 1.2 : -typeRoot.width * 1.2;
                    cardDismissAnim.start();
                } else {
                    cardResetAnim.from = typeRoot.dragX;
                    cardResetAnim.start();
                }
                draggingH = false;
            } else if (draggingV) {
                cardResetAnimY.from = typeRoot.dragY;
                cardResetAnimY.start();
                if (typeRoot.canExpand) {
                    if (!typeRoot.expanded && typeRoot.expandProgress > 0.35) {
                        typeRoot.expanded = true;
                    } else if (typeRoot.expanded && typeRoot.expandProgress < 0.65) {
                        typeRoot.expanded = false;
                    }
                }
                typeRoot.expandProgress = Qt.binding(() => typeRoot.expanded ? 1.0 : 0.0);
                draggingV = false;
            } else {
                if (typeRoot.readState === false) {
                    typeRoot.forceRead(true);
                    if (model && typeof model.uid !== "undefined") {
                        NotificationManager.markAsRead(model.uid);
                    }
                }

                if (overrideClick) {
                    typeRoot.cardClicked();
                } else {
                    var n = delegateWrapper ? delegateWrapper.realNotif : null;
                    if (n && n.actions && n.actions.length > 0) {
                        var mainAction = null;
                        for (var i = 0; i < n.actions.length; i++) {
                            if (n.actions[i].identifier === "default") {
                                mainAction = n.actions[i];
                                break;
                            }
                        }
                        if (!mainAction && n.actions.length > 0) {
                            mainAction = n.actions[0];
                        }
                        if (mainAction) {
                            NotificationManager.invokeAction(n, mainAction.identifier);
                        }
                    }
                }
            }
        }

        onCanceled: {
            cardHover.preventStealing = false;
            if (draggingH) {
                cardResetAnim.from = typeRoot.dragX;
                cardResetAnim.start();
                draggingH = false;
            }
            if (draggingV) {
                cardResetAnimY.from = typeRoot.dragY;
                cardResetAnimY.start();
                typeRoot.expandProgress = Qt.binding(() => typeRoot.expanded ? 1.0 : 0.0);
                draggingV = false;
            }
        }
    }

    Rectangle {
        id: cardShadow
        anchors.fill: parent
        anchors.topMargin: s(1.5) + Math.max(0, typeRoot.dragY * 0.4)
        anchors.bottomMargin: -(s(1.5) + Math.max(0, typeRoot.dragY * 0.4))
        radius: visualItem.radius
        color: Qt.rgba(0, 0, 0, 0.12 + Math.min(0.06, Math.max(0, typeRoot.dragY / s(3.5)) * 0.06))
        visible: !ThemeBackend.glassActive
        scale: visualItem.scale
        opacity: visualItem.opacity
        transform: Translate {
            x: typeRoot.dragX
            y: typeRoot.dragY
        }
    }

    TextMetrics {
        id: timeMetrics
        font.family: ThemeBackend.fontFamily
        font.pixelSize: s(11)
        text: typeRoot.timeText
    }

    TextMetrics {
        id: collapsedSummaryMetrics
        font.family: ThemeBackend.fontFamily
        font.weight: Font.Bold
        font.pixelSize: typeRoot.isPopup ? s(13) : s(12)
        text: typeRoot.fullSummary
    }

    readonly property real availableTopWidth: Math.max(0, cardContent.width - (typeRoot.showIcon ? s(50) : 0))
    readonly property real expandBtnSpace: (typeRoot.canExpand ? s(28) + s(6) : 0)
    readonly property real dotSpace: s(18)
    readonly property bool timeOnNextRowCollapsed: (collapsedSummaryMetrics.width + dotSpace + timeMetrics.width + expandBtnSpace) > availableTopWidth

    readonly property var summaryWords: {
        let s = (typeRoot.fullSummary || "").trim();
        return s.length > 0 ? s.split(/\s+/) : [];
    }
    readonly property string summaryPrefix: {
        if (summaryWords.length > 1) {
            return summaryWords.slice(0, summaryWords.length - 1).join(" ");
        }
        return typeRoot.fullSummary;
    }
    readonly property string summaryLastWord: {
        if (summaryWords.length > 1) {
            return summaryWords[summaryWords.length - 1];
        }
        return "";
    }

    Rectangle {
        id: cardMask
        width: visualItem.width
        height: visualItem.height
        radius: visualItem.radius
        visible: false
        layer.enabled: typeRoot.roundClip && typeRoot.visible
    }

    WallpaperBlur {
        id: notifBlur
        z: 0
        anchors.fill: visualItem
        radius: visualItem.radius
        standalone: true
        panelShadow: (ThemeBackend.liquidGlass && typeRoot.isPopup) ? 1.0 : 0.0
        surfaceEnabled: (ThemeBackend.liquidGlass ? typeRoot.isPopup : true) && typeRoot.visible && (!typeRoot.Window.window || typeRoot.Window.window.visible)
        screenOverride: (typeRoot.root && typeRoot.root.glassScreen) ? typeRoot.root.glassScreen : null
        useSnapshot: !!(typeRoot.root && typeRoot.root.glassScreen)
        scale: visualItem.scale
        opacity: visualItem.opacity
        transform: [
            Scale {
                origin.x: visualItem.width / 2
                origin.y: visualItem.height / 2
                xScale: ThemeBackend.liquidGlass ? 1.0 - 0.1 * visualItem.dragFraction : 1.0
                yScale: ThemeBackend.liquidGlass ? 1.0 + 0.03 * visualItem.dragFraction : 1.0
            },
            Translate {
                x: typeRoot.dragX + typeRoot.arriveOffsetX
                y: typeRoot.dragY
                onXChanged: if (ThemeBackend.liquidGlass && notifBlur.active) notifBlur.pokeTrack()
                onYChanged: if (ThemeBackend.liquidGlass && notifBlur.active) notifBlur.pokeTrack()
            }
        ]
    }

    Rectangle {
        id: visualItem
        z: 1
        readonly property Item glassBackdropItem: notifBlur
        readonly property color urgentDeepRed: {
            let h = ThemeBackend.red.hsvHue;
            let sVal = Math.min(0.95, Math.max(0.80, ThemeBackend.red.hsvSaturation * 2.0));
            let vVal = Math.min(0.85, ThemeBackend.red.hsvValue * 0.88);
            return Qt.hsva(h, sVal, vVal, 1.0);
        }
        anchors.fill: parent
        radius: typeRoot.cardRadius
        clip: true
        layer.enabled: typeRoot.roundClip && typeRoot.visible
        layer.smooth: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: cardMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
        implicitHeight: cardContent.implicitHeight + typeRoot.contentTopPad + typeRoot.contentBottomPad

        property color baseColor: typeRoot.readState === false ? Qt.lighter(typeRoot.cardSurface, 1.05) : typeRoot.cardSurface
        color: ThemeBackend.liquidGlass
            ? (notifBlur.active
                ? "transparent"
                : ((cardHover.pressed && !cardHover.draggingH && !cardHover.draggingV) ? ThemeBackend.glassPlatterPressed : (cardHover.containsMouse && !cardHover.draggingH && !cardHover.draggingV ? ThemeBackend.glassPlatterHover : ThemeBackend.glassPlatter)))
            : ThemeBackend.faded((cardHover.pressed && !cardHover.draggingH && !cardHover.draggingV) ? Qt.darker(baseColor, 1.1) : (cardHover.containsMouse && !cardHover.draggingH && !cardHover.draggingV ? Qt.lighter(baseColor, 1.05) : baseColor))
        border.width: (ThemeBackend.liquidGlass && !notifBlur.active) ? 1 : 0
        border.color: ThemeBackend.glassSubtleBorder

        scale: (cardHover.pressed && !cardHover.draggingH && !cardHover.draggingV) ? 0.98 : 1.0

        Behavior on implicitHeight {
            enabled: !cardHover.draggingV
            NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
        }
        Behavior on color { enabled: !ThemeBackend.liquidGlass && !cardHover.draggingH && !cardHover.draggingV; ColorAnimation { duration: 150 } }
        Behavior on scale { enabled: !cardHover.draggingH && !cardHover.draggingV; NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }

        readonly property real dragFraction: Math.min(1.0, Math.abs(typeRoot.dragX) / Math.max(1, typeRoot.width * 0.75))
        transform: [
            Scale {
                origin.x: visualItem.width / 2
                origin.y: visualItem.height / 2
                xScale: ThemeBackend.liquidGlass ? 1.0 - 0.1 * visualItem.dragFraction : 1.0
                yScale: ThemeBackend.liquidGlass ? 1.0 + 0.03 * visualItem.dragFraction : 1.0
            },
            Translate {
                x: typeRoot.dragX + typeRoot.arriveOffsetX
                y: typeRoot.dragY
            }
        ]
        opacity: Math.max(0.0, 1.0 - (Math.abs(typeRoot.dragX) / (typeRoot.width * 0.75))) * typeRoot.arriveOpacity

        Loader {
            id: urgencyGlowLoader
            anchors.fill: parent
            active: typeRoot.urgency === 2
            sourceComponent: Component {
                Item {
                    id: urgencyGlow
                    anchors.fill: parent
                    visible: opacity > 0
                    opacity: typeRoot.urgency === 2 ? pulseFactor : 0.0

                    Behavior on opacity {
                        enabled: !pulseAnim.running
                        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                    }

                    property real pulseFactor: 1.0
                    SequentialAnimation on pulseFactor {
                        id: pulseAnim
                        running: typeRoot.urgency === 2 && typeRoot.decorActive
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.40; duration: 1800; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 1800; easing.type: Easing.InOutSine }
                    }

                    readonly property color deepRed: visualItem.urgentDeepRed

                    Rectangle {
                        anchors.fill: parent
                        radius: visualItem.radius
                        color: Qt.rgba(urgencyGlow.deepRed.r, urgencyGlow.deepRed.g, urgencyGlow.deepRed.b, 0.025)
                    }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: parent.height * 0.55
                        radius: visualItem.radius
                        color: "transparent"
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(urgencyGlow.deepRed.r, urgencyGlow.deepRed.g, urgencyGlow.deepRed.b, 0.11) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: parent.height * 0.55
                        radius: visualItem.radius
                        color: "transparent"
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 1.0; color: Qt.rgba(urgencyGlow.deepRed.r, urgencyGlow.deepRed.g, urgencyGlow.deepRed.b, 0.11) }
                        }
                    }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        width: parent.width * 0.35
                        radius: visualItem.radius
                        color: "transparent"
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Qt.rgba(urgencyGlow.deepRed.r, urgencyGlow.deepRed.g, urgencyGlow.deepRed.b, 0.11) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        width: parent.width * 0.35
                        radius: visualItem.radius
                        color: "transparent"
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 1.0; color: Qt.rgba(urgencyGlow.deepRed.r, urgencyGlow.deepRed.g, urgencyGlow.deepRed.b, 0.11) }
                        }
                    }
                }
            }
        }

        Item {
            id: decorUnderContainer
            anchors.fill: parent

            Loader {
                id: styleUnderLoader
                anchors.fill: parent
                readonly property string file: typeRoot.decorUnderFile
                onFileChanged: typeRoot.loadStyleDecor(styleUnderLoader, file)
                Component.onCompleted: typeRoot.loadStyleDecor(styleUnderLoader, file)
            }
        }

        Item {
            id: bgContainer
            anchors.fill: parent
        }

        ColumnLayout {
            id: cardContent
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: s(10)
            anchors.topMargin: typeRoot.contentTopPad
            spacing: s(4)

            RowLayout {
                Layout.fillWidth: true
                spacing: typeRoot.showIcon ? s(10) : 0
                Layout.alignment: Qt.AlignTop
                layoutDirection: I18n.layoutDirection

                Item {
                    Layout.alignment: Qt.AlignTop
                    Layout.preferredWidth: typeRoot.showIcon ? s(40) : 0
                    Layout.preferredHeight: typeRoot.showIcon ? s(40) : 0
                    visible: typeRoot.showIcon

                    readonly property real boxRadius: ThemeBackend.liquidGlass ? ThemeBackend.concentricRadius(typeRoot.cardRadius, s(10)) : s(10)
                    readonly property real boxPadding: s(5)

                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: s(1.5)
                        anchors.bottomMargin: -s(1.5)
                        radius: parent.boxRadius
                        color: Qt.rgba(0, 0, 0, 0.12)
                        visible: !ThemeBackend.glassActive && typeRoot.iconBoxVisible
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: parent.boxRadius
                        visible: typeRoot.iconBoxVisible && (!ThemeBackend.liquidGlass || !typeRoot.hasAppIcon)
                        color: ThemeBackend.liquidGlass
                            ? (typeRoot.urgency === 2 ? Qt.alpha(ThemeBackend.red, 0.24) : Qt.alpha(ThemeBackend.text, 0.08))
                            : ThemeBackend.faded(typeRoot.urgency === 2 ? Qt.tint(ThemeBackend.surface2, Qt.rgba(visualItem.urgentDeepRed.r, visualItem.urgentDeepRed.g, visualItem.urgentDeepRed.b, 0.12)) : ThemeBackend.surface2)

                        Behavior on color { enabled: !ThemeBackend.liquidGlass; ColorAnimation { duration: 250 } }
                    }

                    Rectangle {
                        id: iconContainer
                        anchors.fill: parent
                        anchors.margins: (typeRoot.iconFullBleed || (ThemeBackend.liquidGlass && typeRoot.hasAppIcon)) ? 0 : parent.boxPadding
                        radius: (typeRoot.iconFullBleed || (ThemeBackend.liquidGlass && typeRoot.hasAppIcon)) ? parent.boxRadius : Math.max(0, parent.boxRadius - parent.boxPadding)
                        color: "transparent"
                        clip: true
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: -s(3)
                    spacing: 0

                    Item {
                        id: topHeaderRow
                        Layout.fillWidth: true
                        Layout.preferredHeight: {
                            let singleH = s(28);
                            if (typeRoot.timeOnNextRowCollapsed && typeRoot.expandProgress < 1.0) {
                                let twoLineH = (collapsedTwoLineLoader.item ? collapsedTwoLineLoader.item.implicitHeight : 0) + s(4);
                                return Math.max(singleH, twoLineH) * (1.0 - typeRoot.expandProgress) + singleH * typeRoot.expandProgress;
                            }
                            return singleH;
                        }

                        RowLayout {
                            id: headerContentContainer
                            x: I18n.rtl ? (parent.width - width) : 0
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: s(6)
                            layoutDirection: I18n.layoutDirection
                            opacity: Math.max(0.0, (typeRoot.expandProgress - 0.25) / 0.75)
                            visible: opacity > 0.0
                        }

                        Text {
                            id: collapsedSummary
                            x: I18n.rtl ? (parent.width - width) : 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, Math.min(implicitWidth, parent.width - typeRoot.expandBtnSpace - timeMetrics.width - typeRoot.dotSpace))
                            horizontalAlignment: I18n.textAlignment
                            text: typeRoot.fullSummary
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Bold
                            font.pixelSize: typeRoot.isPopup ? s(13) : s(12)
                            color: ThemeBackend.text
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            opacity: (!typeRoot.timeOnNextRowCollapsed) ? Math.max(0.0, 1.0 - typeRoot.expandProgress * 3.0) : 0.0
                            visible: opacity > 0.0
                        }

                        Text {
                            id: dotLabel
                            x: I18n.rtl ? (collapsedSummary.x - implicitWidth - s(6)) : (collapsedSummary.x + collapsedSummary.width + s(6))
                            anchors.verticalCenter: parent.verticalCenter
                            text: typeRoot.dotGlyph
                            font.family: typeRoot.dotFont
                            font.pixelSize: typeRoot.dotSize
                            color: typeRoot.dotColor
                            opacity: (!typeRoot.timeOnNextRowCollapsed) ? Math.max(0.0, 1.0 - typeRoot.expandProgress * 3.0) : 0.0
                            visible: opacity > 0.0
                        }

                        Text {
                            id: topTimeLabel
                            anchors.verticalCenter: parent.verticalCenter
                            text: typeRoot.timeText
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(11)
                            color: typeRoot.mutedText

                            readonly property real startX: I18n.rtl ? (topHeaderRow.width - collapsedSummary.width - s(12) - dotLabel.implicitWidth - implicitWidth) : (collapsedSummary.width + s(12) + dotLabel.implicitWidth)
                            readonly property real endX: I18n.rtl ? typeRoot.expandBtnSpace : Math.max(0, topHeaderRow.width - typeRoot.expandBtnSpace - implicitWidth)
                            x: typeRoot.timeOnNextRowCollapsed ? endX : (startX + (endX - startX) * typeRoot.expandProgress)

                            opacity: typeRoot.timeOnNextRowCollapsed ? Math.max(0.0, (typeRoot.expandProgress - 0.25) / 0.75) : 1.0
                            visible: opacity > 0.0 && text !== ""
                        }

                        Loader {
                            id: collapsedTwoLineLoader
                            x: I18n.rtl ? (typeRoot.canExpand ? s(28) + s(6) : 0) : 0
                            width: parent.width - (typeRoot.canExpand ? s(28) + s(6) : 0)
                            anchors.verticalCenter: parent.verticalCenter
                            active: typeRoot.timeOnNextRowCollapsed && typeRoot.expandProgress < 1.0
                            opacity: typeRoot.timeOnNextRowCollapsed ? Math.max(0.0, 1.0 - typeRoot.expandProgress * 3.0) : 0.0
                            visible: active && opacity > 0.0
                            sourceComponent: Component {
                                Column {
                                    spacing: s(1)

                                    Text {
                                        width: parent.width
                                        horizontalAlignment: I18n.textAlignment
                                        text: typeRoot.summaryPrefix
                                        font.family: ThemeBackend.fontFamily
                                        font.weight: Font.Bold
                                        font.pixelSize: typeRoot.isPopup ? s(13) : s(12)
                                        color: ThemeBackend.text
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }

                                    Row {
                                        spacing: s(5)
                                        width: parent.width
                                        layoutDirection: I18n.layoutDirection

                                        Text {
                                            text: typeRoot.summaryLastWord
                                            font.family: ThemeBackend.fontFamily
                                            font.weight: Font.Bold
                                            font.pixelSize: typeRoot.isPopup ? s(13) : s(12)
                                            color: ThemeBackend.text
                                            visible: typeRoot.summaryLastWord !== ""
                                        }

                                        Text {
                                            text: typeRoot.dotGlyph
                                            font.family: typeRoot.dotFont
                                            font.pixelSize: typeRoot.dotSize
                                            color: typeRoot.dotColor
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: typeRoot.summaryLastWord !== ""
                                        }

                                        Text {
                                            text: typeRoot.timeText
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: s(11)
                                            color: typeRoot.mutedText
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: typeRoot.timeText !== ""
                                        }
                                    }
                                }
                            }
                        }

                        Loader {
                            id: expandButtonLoader
                            x: I18n.rtl ? 0 : (parent.width - width)
                            anchors.verticalCenter: parent.verticalCenter
                            width: typeRoot.canExpand ? s(28) : 0
                            height: typeRoot.canExpand ? s(28) : 0
                            active: typeRoot.canExpand
                            visible: active
                            sourceComponent: Component {
                                FlipIcon {
                                    size: s(28)
                                    cornerRadius: s(7)
                                    accentColor: ThemeBackend.surface2
                                    iconColor: isHoveredOrHighlighted ? ThemeBackend.text : typeRoot.mutedText
                                    autoToggle: false
                                    flipped: typeRoot.expandProgress > 0.5
                                    onClicked: typeRoot.expanded = !typeRoot.expanded
                                }
                            }
                        }
                    }

                    Item {
                        id: expandedSummaryContainer
                        Layout.fillWidth: true
                        Layout.topMargin: -s(2) * typeRoot.expandProgress
                        Layout.preferredHeight: (typeRoot.fullSummary !== "" && expandedSummaryLoader.item) ? expandedSummaryLoader.item.implicitHeight * Math.min(1.0, typeRoot.expandProgress * 1.1) : 0
                        opacity: Math.max(0.0, (typeRoot.expandProgress - 0.15) / 0.85)
                        visible: opacity > 0.001
                        clip: true

                        Loader {
                            id: expandedSummaryLoader
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            active: typeRoot.fullSummary !== "" && (typeRoot.expanded || typeRoot.expandProgress > 0.001)
                            sourceComponent: Component {
                                Text {
                                    horizontalAlignment: I18n.textAlignment
                                    text: typeRoot.fullSummary
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Bold
                                    font.pixelSize: typeRoot.isPopup ? s(13) : s(12)
                                    color: ThemeBackend.text
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.topMargin: -s(1)
                        Layout.preferredHeight: {
                            if (typeRoot.fullBody === "") return 0;
                            let cH = collapsedBody.implicitHeight;
                            if (typeRoot.expandProgress <= 0.001) return cH;
                            let eH = expandedBodyLoader.item ? expandedBodyLoader.item.implicitHeight : cH;
                            return cH + (eH - cH) * typeRoot.expandProgress;
                        }
                        clip: true
                        visible: typeRoot.fullBody !== ""

                        Text {
                            id: collapsedBody
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            horizontalAlignment: I18n.textAlignment
                            text: typeRoot.fullBody
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Normal
                            font.pixelSize: typeRoot.isPopup ? s(12) : s(11)
                            color: typeRoot.bodyText
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            opacity: Math.max(0.0, 1.0 - typeRoot.expandProgress * 2.5)
                            visible: opacity > 0.001
                        }

                        Loader {
                            id: expandedBodyLoader
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            active: typeRoot.fullBody !== "" && (typeRoot.expanded || typeRoot.expandProgress > 0.001)
                            opacity: Math.max(0.0, (typeRoot.expandProgress - 0.2) / 0.8)
                            visible: active && opacity > 0.001
                            sourceComponent: Component {
                                Text {
                                    horizontalAlignment: I18n.textAlignment
                                    text: typeRoot.fullBody
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Normal
                                    font.pixelSize: typeRoot.isPopup ? s(12) : s(11)
                                    color: typeRoot.bodyText
                                    wrapMode: Text.Wrap
                                    textFormat: Text.StyledText
                                }
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: innerLayout.implicitHeight * typeRoot.expandProgress
                        opacity: Math.max(0.0, (typeRoot.expandProgress - 0.2) / 0.8)
                        visible: opacity > 0.001
                        clip: true

                        ColumnLayout {
                            id: innerLayout
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            spacing: s(2)
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: (actionLayoutLoader.item && delegateWrapper && delegateWrapper.actionArray && delegateWrapper.actionArray.length > 0) ? (actionLayoutLoader.item.implicitHeight + s(12)) * typeRoot.expandProgress : 0
                        opacity: Math.max(0.0, (typeRoot.expandProgress - 0.2) / 0.8)
                        visible: opacity > 0.001
                        clip: true

                        Loader {
                            id: actionLayoutLoader
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.topMargin: s(10)
                            anchors.leftMargin: I18n.rtl ? s(8) : 0
                            anchors.rightMargin: I18n.rtl ? 0 : s(8)
                            active: (typeRoot.expanded || typeRoot.expandProgress > 0.001) && Boolean(delegateWrapper && delegateWrapper.actionArray && delegateWrapper.actionArray.length > 0)
                            sourceComponent: Component {
                                RowLayout {
                                    spacing: s(8)
                                    layoutDirection: I18n.layoutDirection

                                    Item {
                                        Layout.fillWidth: true
                                    }

                                    Repeater {
                                        model: delegateWrapper ? delegateWrapper.actionArray : []
                                        delegate: ClickButton {
                                            readonly property bool isPrimary: index === 0
                                            Layout.minimumWidth: s(84)
                                            Layout.preferredHeight: s(28)
                                            cornerRadius: s(6)
                                            horizontalPadding: s(12)
                                            buttonText: modelData.text || I18n.t("notifications.types.default.action")
                                            textFontSize: typeRoot.isPopup ? s(12) : s(11)
                                            buttonIcon: typeRoot.getActionIcon(modelData.id, modelData.text)
                                            iconFontSize: s(11)
                                            accentColor: isPrimary ? typeRoot.accentColor : ThemeBackend.surface2
                                            textColor: isPrimary ? ThemeBackend.crust : typeRoot.mutedText
                                            onTriggered: {
                                                var n = delegateWrapper ? delegateWrapper.realNotif : null;
                                                NotificationManager.invokeAction(n, modelData.id);
                                                if (delegateWrapper && typeof delegateWrapper.removeThisNotif === "function") {
                                                    delegateWrapper.removeThisNotif();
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

        Item {
            id: decorOverContainer
            anchors.fill: parent

            Loader {
                id: styleOverLoader
                anchors.fill: parent
                readonly property string file: typeRoot.decorOverFile
                onFileChanged: typeRoot.loadStyleDecor(styleOverLoader, file)
                Component.onCompleted: typeRoot.loadStyleDecor(styleOverLoader, file)
            }
        }
    }
}
