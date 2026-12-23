import QtQuick
import "../../reusables"
import "../../"
import ".."
import "../../widgets/faces/timer"

Item {
    id: root

    property int requestedLayoutTemplate: 1
    property bool isActiveTab: typeof isCurrentTarget !== "undefined" ? isCurrentTarget : true
    property string safeActiveEdge: typeof activeEdge !== "undefined" ? activeEdge : "left"

    function s(val) {
        return typeof scaleFunc === "function" ? scaleFunc(val) : val;
    }

    property real baseW: s(380)
    property real baseL: s(330)

    property real preferredWidth: (root.safeActiveEdge === "bottom" || root.safeActiveEdge === "top") ? baseL + 50 : baseW
    property real preferredExtraLength: (root.safeActiveEdge === "bottom" || root.safeActiveEdge === "top") ? baseW : baseL

    property real counterRotation: {
        if (root.safeActiveEdge === "right") return 180;
        if (root.safeActiveEdge === "bottom") return 90;
        if (root.safeActiveEdge === "top") return -90;
        return 0;
    }

    property bool widgetVisible: parent !== null && parent.visible !== undefined ? parent.visible : true
    readonly property bool christmasRunning: Festive.decorations && root.widgetVisible && root.isActiveTab

    property int tabMode: 0
    property bool tabTouched: false

    function syncTab() {
        if (!tabTouched) tabMode = FocusTimer.activeMode;
    }

    Component.onCompleted: syncTab()

    Connections {
        target: FocusTimer
        function onStateLoadedChanged() { root.syncTab(); }
    }

    property var interceptedShortcuts: tabMode === 0 ? timerPanel.interceptedShortcuts : ["Return", "Enter"]

    function handleEscape() {
        if (root.tabMode === 0 && timerPanel.isEditingTime) {
            root.forceActiveFocus();
            return true;
        }
        return false;
    }

    Item {
        id: orientedRoot
        anchors.centerIn: parent
        width: (root.counterRotation % 180 !== 0) ? parent.height : parent.width
        height: (root.counterRotation % 180 !== 0) ? parent.width : parent.height
        rotation: root.counterRotation
        clip: true

        readonly property var activeTabSegment: {
            let opts = tabBar.options;
            let count = opts ? opts.length : 0;
            let idx = tabBar.currentIndex;
            let totalW = tabBar.width;
            if (count <= 0 || idx < 0 || idx >= count || totalW <= 0) {
                return { x: 0, w: 0 };
            }
            let alloc = tabBar.allocatedWidths;
            let hasAlloc = alloc && alloc.length === count;
            let segW = hasAlloc ? alloc[idx] : (totalW / count);
            let before = 0;
            for (let i = 0; i < idx; i++) {
                before += hasAlloc ? alloc[i] : (totalW / count);
            }
            let segX = I18n.rtl ? Math.max(0, totalW - before - segW) : before;
            return { x: segX, w: segW };
        }

        Loader {
            id: tabBarGlowLoader
            z: 9
            active: Festive.decorations
            readonly property real cu: Math.max(0.5, tabBar.height / 28)
            property real glideX: orientedRoot.activeTabSegment.x
            property real glideW: orientedRoot.activeTabSegment.w
            Behavior on glideX { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
            Behavior on glideW { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
            width: glideW + 40 * cu
            height: tabBar.height + 24 * cu
            x: tabBar.x + glideX - 20 * cu
            y: tabBar.y - 12 * cu
            sourceComponent: Component {
                FloatingControlGlow {
                    anchors.fill: parent
                    targetWidth: tabBarGlowLoader.glideW
                    targetHeight: tabBar.height
                    padX: 40 * tabBarGlowLoader.cu
                    padY: 24 * tabBarGlowLoader.cu
                    tintColor: Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.28))
                    active: true
                    running: root.christmasRunning
                    peakAlpha: 0.38
                    midAlpha: 0.17
                }
            }
        }

        Switch {
            id: tabBar
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.topMargin: root.s(12)
            width: root.s(270)
            height: root.s(36)
            z: 10
            options: [
                I18n.t("quickactions.timer.tabs.timer"),
                I18n.t("quickactions.timer.tabs.stopwatch"),
                I18n.t("quickactions.timer.tabs.pomodoro")
            ]
            Binding { target: tabBar; property: "currentIndex"; value: root.tabMode }
            accentColor: Festive.decorations ? Festive.green : ThemeBackend.mauve
            baseColor: Festive.decorations ? Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.16)) : ThemeBackend.surface0
            textColor: ThemeBackend.text
            activeTextColor: Festive.decorations ? Festive.cream : ThemeBackend.mantle
            cornerRadius: ThemeBackend.borderRadius
            fontPixelSize: Math.round(root.s(12))
            bgOpacity: ThemeBackend.elementOpacity
            onToggled: index => {
                root.tabTouched = true;
                root.tabMode = index;
                FocusTimer.setActiveMode(index);
            }
        }

        Loader {
            id: tabBarDecorLoader
            z: 11
            active: Festive.decorations
            x: tabBar.x
            y: tabBar.y
            width: tabBar.width
            height: tabBar.height
            sourceComponent: Component {
                FloatingSwitchChristmasDecor {
                    anchors.fill: parent
                    segX: orientedRoot.activeTabSegment.x
                    segW: orientedRoot.activeTabSegment.w
                    running: root.christmasRunning
                    cornerRadius: tabBar.cornerRadius
                }
            }
        }

        Loader {
            id: timerFaceUnderLoader
            anchors.top: tabBar.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            z: -1
            enabled: false
            active: Festive.decorations
            sourceComponent: Component {
                TimerChristmasDecor {
                    fixedMode: root.tabMode
                    running: root.christmasRunning
                    overlay: false
                    panelItem: root.tabMode === 1 ? stopwatchPanel : (root.tabMode === 2 ? pomodoroPanel : timerPanel)
                }
            }
        }

        FocusTimerPanel {
            id: timerPanel
            anchors.top: tabBar.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            visible: root.tabMode === 0
            opacity: visible ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 250 } }
            scaleFn: root.s
            isActiveTab: root.isActiveTab
            widgetVisible: root.widgetVisible
            persistView: true
        }

        FocusStopwatchPanel {
            id: stopwatchPanel
            anchors.top: tabBar.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            visible: root.tabMode === 1
            opacity: visible ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 250 } }
            scaleFn: root.s
            isActiveTab: root.isActiveTab
            widgetVisible: root.widgetVisible
        }

        FocusPomodoroPanel {
            id: pomodoroPanel
            anchors.top: tabBar.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            visible: root.tabMode === 2
            opacity: visible ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 250 } }
            scaleFn: root.s
            isActiveTab: root.isActiveTab
            widgetVisible: root.widgetVisible
        }

        Loader {
            id: timerFaceOverLoader
            anchors.top: tabBar.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            z: 5
            enabled: false
            active: Festive.decorations
            sourceComponent: Component {
                TimerChristmasDecor {
                    fixedMode: root.tabMode
                    running: root.christmasRunning
                    overlay: true
                    panelItem: root.tabMode === 1 ? stopwatchPanel : (root.tabMode === 2 ? pomodoroPanel : timerPanel)
                }
            }
        }
    }
}
