import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import "../../../reusables"
import "../../../"
import "../../"

BarFaceBase {
    id: root

    readonly property color moduleAccent: themeAccent("tray")

    readonly property bool isBottomBar: barWindow ? (barWindow.barPosition === "bottom") : false
    readonly property bool isRightAligned: module ? module.isRightAligned : true
    property bool isBottomAligned: true
    readonly property bool isEndAligned: isVertical ? isBottomAligned : isRightAligned

    property bool showLayout: false

    readonly property string trayStyle: String(readSetting("trayStyle", "", "default"))
    readonly property bool isChristmas: trayStyle === "christmas"
    readonly property bool isHalloween: trayStyle === "halloween"
    readonly property bool decorRunning: (isChristmas || isHalloween) && showLayout && root.visible && moduleActive && (!barWindow || barWindow.visible !== false)
    readonly property var decorKinds: ["hat", "holly", "snow", "bow", "star", "bell"]
    readonly property var halloweenKinds: ["pumpkin", "bat", "spider", "hat", "ghost", "web"]
    readonly property var christmasByCategory: ({ "music": "bell", "chat": "bow", "games": "hat", "network": "snow", "updates": "star" })
    readonly property var halloweenByCategory: ({ "music": "ghost", "chat": "bat", "games": "pumpkin", "network": "web", "updates": "spider" })
    readonly property var decorTints: [Festive.red, Festive.gold, Festive.blue, Festive.green]

    function itemHash(text) {
        let h = 7;
        for (let i = 0; i < text.length; i++) h = (h * 31 + text.charCodeAt(i)) % 1000003;
        return h;
    }

    function decorCategory(text) {
        let t = text.toLowerCase();
        if (/spotify|music|player|audio|rhythmbox|mpd|easyeffects|pavucontrol|volume/.test(t)) return "music";
        if (/discord|vesktop|telegram|slack|signal|whatsapp|element|mail|thunderbird|chat|teams|zapzap/.test(t)) return "chat";
        if (/steam|game|lutris|heroic|bottles|prism|minecraft/.test(t)) return "games";
        if (/network|nm-applet|wifi|bluetooth|blueman|vpn|syncthing|cloud|dropbox|drive/.test(t)) return "network";
        if (/update|pamac|package|octopi|flatpak|store/.test(t)) return "updates";
        return "";
    }

    function decorKindFor(text, hash) {
        return christmasByCategory[decorCategory(text)] || decorKinds[hash % decorKinds.length];
    }

    function halloweenKindFor(text, hash) {
        return halloweenByCategory[decorCategory(text)] || halloweenKinds[hash % halloweenKinds.length];
    }

    readonly property real iconSize: s(isCompact ? 15 : 16)
    readonly property real itemSpacing: s(isCompact ? 8 : 10)
    readonly property real iconPadding: s(isCompact ? 10 : 12)
    readonly property real totalPadding: iconPadding * 2
    readonly property int itemCount: (moduleActive && trayRepeater.count > 0) ? trayRepeater.count : 0

    property real targetLength: itemCount > 0 ? (itemCount * iconSize + (itemCount - 1) * itemSpacing + totalPadding) : 0
    property bool isFaceVisible: showLayout && targetLength > 0

    implicitWidth: isVertical ? (parent ? parent.width : 0) : targetLength
    implicitHeight: isVertical ? targetLength : (parent ? parent.height : 0)

    Component.onDestruction: {
        TrayMenuController.hide();
    }

    onVisibleChanged: {
        if (!visible) {
            TrayMenuController.hide();
        }
    }

    Connections {
        target: module || null
        function onModuleActiveChanged() {
            if (module && !module.moduleActive) {
                TrayMenuController.hide();
            }
        }
    }

    Connections {
        target: (barWindow && !root.isPreview) ? barWindow : null
        function onPositionChangingChanged() {
            if (barWindow && barWindow.positionChanging) {
                TrayMenuController.hide();
            }
        }
        function onBarPositionChanged() {
            TrayMenuController.hide();
        }
        function onIsRevealedChanged() {
            if (barWindow && !barWindow.isRevealed && !TrayMenuController.menuHovered) {
                TrayMenuController.hide();
            }
        }
    }

    Timer {
        running: root.moduleActive && barWindow && barWindow.isStartupReady && barWindow.isDataReady
        interval: 100
        onTriggered: root.showLayout = true
    }

    transform: Translate {
        x: (root.isVertical || root.showLayout) ? 0 : root.s(60)
        y: (!root.isVertical || root.showLayout) ? 0 : root.s(60)
        Behavior on x {
            enabled: barWindow && barWindow.startupCascadeFinished && !barWindow.positionChanging && (!module || !module.suppressAnimation)
            NumberAnimation { duration: 800; easing.type: Easing.OutQuint }
        }
        Behavior on y {
            enabled: barWindow && barWindow.startupCascadeFinished && !barWindow.positionChanging && (!module || !module.suppressAnimation)
            NumberAnimation { duration: 800; easing.type: Easing.OutQuint }
        }
    }

    AxisFlow {
        id: trayLayout
        vertical: root.isVertical
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        anchors.verticalCenter: root.isVertical ? undefined : parent.verticalCenter
        anchors.left: (root.isVertical || root.isEndAligned) ? undefined : parent.left
        anchors.leftMargin: (root.isVertical || root.isEndAligned) ? 0 : root.iconPadding
        anchors.right: (root.isVertical || !root.isEndAligned) ? undefined : parent.right
        anchors.rightMargin: (root.isVertical || !root.isEndAligned) ? 0 : root.iconPadding
        anchors.horizontalCenter: root.isVertical ? parent.horizontalCenter : undefined
        anchors.top: (!root.isVertical || root.isEndAligned) ? undefined : parent.top
        anchors.topMargin: (!root.isVertical || root.isEndAligned) ? 0 : root.iconPadding
        anchors.bottom: (!root.isVertical || !root.isEndAligned) ? undefined : parent.bottom
        anchors.bottomMargin: (!root.isVertical || !root.isEndAligned) ? 0 : root.iconPadding
        spacing: root.itemSpacing

        Repeater {
            id: trayRepeater
            model: root.moduleActive ? SystemTray.items : null

            onCountChanged: {
                if (count === 0) {
                    TrayMenuController.hide();
                }
            }

            delegate: Item {
                id: trayIcon
                width: root.iconSize
                height: root.iconSize

                readonly property string identity: modelData ? String(modelData.id || "") + " " + String(modelData.title || "") + " " + String(modelData.icon || "") : ""
                readonly property int identityHash: root.itemHash(identity)

                Image {
                    anchors.fill: parent
                    source: modelData.icon || ""
                    fillMode: Image.PreserveAspectFit
                    sourceSize: Qt.size(root.iconSize, root.iconSize)

                    layer.enabled: true
                    layer.smooth: true
                    layer.effect: ShaderEffect {
                        property color accentColor: root.moduleAccent
                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/icon_recolor.frag.qsb"
                    }
                }

                Loader {
                    active: root.isChristmas
                    sourceComponent: TrayChristmasDecor {
                        kind: root.decorKindFor(trayIcon.identity, trayIcon.identityHash)
                        u: root.s(1)
                        iconSize: root.iconSize
                        running: root.decorRunning
                        hovered: trayIcon.isHovered
                        seed: trayIcon.identityHash
                        tint: root.decorTints[(trayIcon.identityHash >> 3) % root.decorTints.length]
                    }
                }

                Loader {
                    active: root.isHalloween
                    sourceComponent: TrayHalloweenDecor {
                        kind: root.halloweenKindFor(trayIcon.identity, trayIcon.identityHash)
                        u: root.s(1)
                        iconSize: root.iconSize
                        running: root.decorRunning
                        hovered: trayIcon.isHovered
                        seed: trayIcon.identityHash
                        tintIndex: trayIcon.identityHash >> 3
                    }
                }

                property bool isHovered: trayMouse.containsMouse
                property bool initAnimTrigger: false
                opacity: initAnimTrigger ? (isHovered ? 1.0 : (root.isCompact ? 0.9 : 0.8)) : 0.0
                scale: initAnimTrigger ? (isHovered ? 1.15 : 1.0) : 0.0

                Component.onCompleted: {
                    if (barWindow && !barWindow.startupCascadeFinished) {
                        trayAnimTimer.interval = index * 45 + 180;
                        if (root.moduleActive) trayAnimTimer.start();
                    } else {
                        initAnimTrigger = true;
                    }
                }

                Component.onDestruction: {
                    if (root.isPreview) return;
                    if (trayMouse.containsMouse) {
                        TrayMenuController.itemExited();
                    }
                    let idStr = (modelData && modelData.id !== undefined && modelData.id !== null && String(modelData.id).length > 0) ? String(modelData.id) : String(index);
                    if (TrayMenuController.activeItemId === idStr) {
                        TrayMenuController.hide();
                    }
                }

                Timer {
                    id: trayAnimTimer
                    running: false
                    repeat: false
                    onTriggered: trayIcon.initAnimTrigger = true
                }

                Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                function openMenu(action) {
                    TrayMenuController.cancelHide();
                    let pt = root.anchorPointFor(trayIcon);
                    let scr = (barWindow && barWindow.screen) ? barWindow.screen : null;
                    let idStr = (modelData && modelData.id !== undefined && modelData.id !== null && String(modelData.id).length > 0) ? String(modelData.id) : String(index);
                    let spanStart = barWindow ? (root.isVertical ? barWindow.currentBarMinY : barWindow.currentBarMinX) : 0;
                    let spanEnd = barWindow ? (root.isVertical ? barWindow.currentBarMaxY : barWindow.currentBarMaxX) : 0;

                    if (action === "toggle") {
                        TrayMenuController.toggle(idStr, scr, pt.x, pt.y, root.isVertical && root.isRightBar, !root.isVertical && root.isBottomBar, root.isVertical, spanStart, spanEnd);
                    } else {
                        TrayMenuController.itemEntered(idStr, scr, pt.x, pt.y, root.isVertical && root.isRightBar, !root.isVertical && root.isBottomBar, root.isVertical, spanStart, spanEnd);
                    }
                }

                MouseArea {
                    id: trayMouse
                    anchors.fill: parent
                    anchors.margins: -root.s(4)
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                    onEntered: {
                        if (root.isPreview) return;
                        trayIcon.openMenu("show");
                    }

                    onExited: {
                        if (root.isPreview) return;
                        TrayMenuController.itemExited();
                    }

                    onClicked: mouse => {
                        if (root.isPreview) return;
                        if (mouse.button === Qt.LeftButton) {
                            if (modelData.isMenuOnly || modelData.onlyMenu) {
                                trayIcon.openMenu("toggle");
                            } else if (typeof modelData.activate === "function") {
                                modelData.activate();
                            }
                        } else if (mouse.button === Qt.MiddleButton) {
                            if (typeof modelData.secondaryActivate === "function") {
                                modelData.secondaryActivate();
                            }
                        } else if (mouse.button === Qt.RightButton) {
                            if (modelData.menu) {
                                trayIcon.openMenu("toggle");
                            } else if (typeof modelData.contextMenu === "function") {
                                modelData.contextMenu(mouse.x, mouse.y);
                            } else if (typeof modelData.activate === "function") {
                                modelData.activate();
                            }
                        }
                    }
                }
            }
        }
    }
}
