import QtQuick
import "../../../reusables"
import "../../../"
import "../../"

BarFaceBase {
    id: root

    readonly property color moduleAccent: themeAccent("privacy")
    readonly property bool isBottomBar: barWindow ? (barWindow.barPosition === "bottom") : false
    readonly property bool cameraActive: Privacy.cameraApps.length > 0
    readonly property bool microphoneActive: Privacy.microphoneApps.length > 0
    readonly property int itemCount: moduleActive ? Number(cameraActive) + Number(microphoneActive) : 0

    readonly property real iconSize: s(isCompact ? 15 : 16)
    readonly property real itemSpacing: s(isCompact ? 8 : 10)
    readonly property real iconPadding: s(isCompact ? 10 : 12)

    property bool showLayout: false
    property real targetLength: itemCount > 0 ? (itemCount * iconSize + (itemCount - 1) * itemSpacing + iconPadding * 2) : 0
    property bool isFaceVisible: showLayout && targetLength > 0

    implicitWidth: isVertical ? (parent ? parent.width : 0) : targetLength
    implicitHeight: isVertical ? targetLength : (parent ? parent.height : 0)

    SubscriptionGate {
        target: Privacy
        wanted: root.moduleActive && !root.isPreview
    }

    Component.onDestruction: PrivacyMenuController.hide()
    onModuleActiveChanged: if (!moduleActive) PrivacyMenuController.hide()

    Connections {
        target: (barWindow && !root.isPreview) ? barWindow : null
        function onPositionChangingChanged() {
            if (barWindow.positionChanging) PrivacyMenuController.hide();
        }
        function onBarPositionChanged() {
            PrivacyMenuController.hide();
        }
        function onIsRevealedChanged() {
            if (!barWindow.isRevealed && !PrivacyMenuController.menuHovered) PrivacyMenuController.hide();
        }
    }

    Timer {
        running: root.moduleActive && barWindow && barWindow.isStartupReady && barWindow.isDataReady
        interval: 100
        onTriggered: root.showLayout = true
    }

    AxisFlow {
        vertical: root.isVertical
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        anchors.centerIn: parent
        spacing: root.itemSpacing

        Repeater {
            model: ["camera", "microphone"]

            delegate: Item {
                id: indicator

                required property string modelData

                width: root.iconSize
                height: root.iconSize
                visible: modelData === "camera" ? root.cameraActive : root.microphoneActive
                opacity: indicatorMouse.containsMouse ? 1.0 : (root.isCompact ? 0.9 : 0.8)
                scale: indicatorMouse.containsMouse ? 1.15 : 1.0

                Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    text: indicator.modelData === "camera" ? "󰕧" : "󰍬"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.iconSize
                    color: root.moduleAccent
                }

                MouseArea {
                    id: indicatorMouse
                    anchors.fill: parent
                    anchors.margins: -root.s(4)
                    hoverEnabled: true
                    enabled: !root.isPreview

                    onEntered: {
                        let pt = root.anchorPointFor(indicator);
                        let bar = root.barWindow;
                        PrivacyMenuController.itemEntered(indicator.modelData, bar.screen, pt.x, pt.y,
                            root.isVertical && root.isRightBar, root.isBottomBar, root.isVertical,
                            root.isVertical ? bar.currentBarMinY : bar.currentBarMinX,
                            root.isVertical ? bar.currentBarMaxY : bar.currentBarMaxX);
                    }
                    onExited: PrivacyMenuController.itemExited()
                }
            }
        }
    }
}
