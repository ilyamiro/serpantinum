import QtQuick
import "../../../reusables"
import "../../../"
import "../../"

BarFaceBase {
    id: root

    readonly property color moduleAccent: themeAccent("privacy")
    readonly property bool isBottomBar: barWindow ? (barWindow.barPosition === "bottom") : false
    readonly property bool cameraActive: isPreview || Privacy.cameraApps.length > 0
    readonly property bool microphoneActive: isPreview || Privacy.microphoneApps.length > 0
    readonly property int itemCount: moduleActive ? Number(cameraActive) + Number(microphoneActive) : 0

    readonly property string privacyStyle: String(readSetting("privacyStyle", "", "icon"))
    readonly property bool isButton: privacyStyle === "button"
    readonly property bool isPill: privacyStyle === "pill"
    readonly property bool isDot: privacyStyle === "dot"

    readonly property color fillColor: isCompact ? Qt.lighter(moduleAccent, 1.08) : moduleAccent
    readonly property real buttonSize: s(isCompact ? 28 : 30)
    readonly property real buttonRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
    readonly property real iconSize: isButton || isPill ? s(isCompact ? 14 : 15) : s(isCompact ? 15 : 16)
    readonly property real itemSize: isButton ? buttonSize : (isDot ? s(isCompact ? 8 : 9) : iconSize)
    readonly property real itemSpacing: isButton ? s(4) : s(isCompact ? 8 : 10)
    readonly property real pillPadding: isPill ? s(isCompact ? 8 : 9) : 0
    readonly property real iconPadding: isButton || isPill ? s(isCompact ? 4 : 5) : s(isCompact ? 10 : 12)

    property bool showLayout: false
    property real targetLength: itemCount > 0 ? (itemCount * itemSize + (itemCount - 1) * itemSpacing + (pillPadding + iconPadding) * 2) : 0
    property bool isFaceVisible: showLayout && targetLength > 0

    implicitWidth: isVertical ? (parent ? parent.width : 0) : targetLength
    implicitHeight: isVertical ? targetLength : (parent ? parent.height : 0)

    SubscriptionGate {
        target: Privacy
        wanted: root.moduleActive && !root.isPreview
    }

    Component.onDestruction: if (!isPreview) PrivacyMenuController.hide()
    onModuleActiveChanged: if (!moduleActive && !isPreview) PrivacyMenuController.hide()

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

    Rectangle {
        visible: root.isPill
        anchors.centerIn: parent
        width: root.isVertical ? root.buttonSize : root.targetLength - root.iconPadding * 2
        height: root.isVertical ? root.targetLength - root.iconPadding * 2 : root.buttonSize
        radius: root.buttonRadius
        color: root.fillColor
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

                readonly property bool hovered: indicatorMouse.containsMouse

                width: root.itemSize
                height: root.itemSize
                visible: modelData === "camera" ? root.cameraActive : root.microphoneActive
                opacity: hovered || root.isButton || root.isPill ? 1.0 : (root.isCompact ? 0.9 : 0.8)
                scale: hovered ? (root.isButton ? 1.05 : 1.15) : 1.0

                Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                Rectangle {
                    visible: root.isButton || root.isDot
                    anchors.fill: parent
                    radius: root.isDot ? width / 2 : root.buttonRadius
                    color: root.fillColor
                }

                Item {
                    id: glyphBox
                    anchors.centerIn: parent
                    width: root.iconSize
                    height: root.iconSize

                    Text {
                        visible: !root.isDot
                        anchors.centerIn: parent
                        text: indicator.modelData === "camera" ? "󰕧" : "󰍬"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.iconSize
                        color: root.isButton || root.isPill ? ThemeBackend.base : root.moduleAccent
                    }
                }

                MouseArea {
                    id: indicatorMouse
                    anchors.fill: parent
                    anchors.margins: -root.s(4)
                    hoverEnabled: true
                    enabled: !root.isPreview

                    onEntered: {
                        let pt = root.anchorPointFor(glyphBox);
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
