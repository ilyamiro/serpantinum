import QtQuick
import Quickshell
import "../../../reusables"
import "../../../"
import "../../"

BarFaceBase {
    id: root

    property string wellbeingStyle: String(readSetting("wellbeingStyle", "", "pill"))
    readonly property bool isTextStyle: wellbeingStyle === "text"
    readonly property bool isWaveStyle: wellbeingStyle === "wave"
    readonly property bool isRingStyle: wellbeingStyle === "circle" || isWaveStyle
    readonly property bool hasBackground: !isTextStyle && !isRingStyle
    property bool showTime: Boolean(readSetting("wellbeingShowTime", "", true))
    property real lineThickness: Number(readSetting("wellbeingLineThickness", "", 2))

    property color basePrimary: themeAccent("wellbeing")
    property bool showLayout: (!barWindow || isPreview) ? true : false

    SubscriptionGate {
        target: ScreenTime
        wanted: root.moduleActive && root.showLayout
    }

    readonly property int seconds: ScreenTime.totalSeconds
    readonly property int goalSeconds: ScreenTime.dailyLimitSeconds
    readonly property bool hasGoal: goalSeconds > 0
    readonly property real ratio: {
        if (hasGoal) return seconds / goalSeconds;
        return ScreenTime.averageSeconds > 0 ? seconds / ScreenTime.averageSeconds : 0;
    }
    property real shownRatio: Math.max(0, Math.min(1, isNaN(ratio) ? 0 : ratio))
    Behavior on shownRatio { NumberAnimation { duration: 600; easing.type: Easing.OutQuint } }

    property color tone: {
        if (!hasGoal) return basePrimary;
        if (ratio >= 1) return ThemeBackend.red;
        if (ratio >= 0.85) return ThemeBackend.yellow;
        return basePrimary;
    }
    Behavior on tone { ColorAnimation { duration: 300 } }

    readonly property string glyph: String.fromCodePoint(0xF0379)
    readonly property string timeText: {
        let h = Math.floor(seconds / 3600);
        let m = Math.floor((seconds % 3600) / 60);
        if (h > 0 && isVertical) return h + ":" + String(m).padStart(2, "0");
        if (h > 0) return I18n.t("guide.wellbeing.time_hm", { "h": h, "m": m });
        return I18n.t("guide.wellbeing.time_m", { "m": m });
    }

    readonly property real pillThickness: s(isCompact ? 28 : 30)
    readonly property real circleSize: s(isCompact ? 22 : 28)
    readonly property real innerPadding: hasBackground ? s(isVertical ? 6 : (isCompact ? 12 : 14)) : 0
    readonly property real layoutLength: isVertical ? contentLoader.implicitHeight : contentLoader.implicitWidth
    readonly property real contentLength: layoutLength + innerPadding * 2
    property real targetLength: (moduleActive && layoutLength > 0) ? (contentLength + s(isCompact ? 8 : 10)) : 0
    property bool isFaceVisible: showLayout && targetLength > 0

    function syncImplicitSize() {
        let cross = module ? module.thickness : (parent ? (isVertical ? parent.width : parent.height) : 0);
        implicitWidth = isVertical ? cross : targetLength;
        implicitHeight = isVertical ? targetLength : cross;
    }

    onTargetLengthChanged: syncImplicitSize()
    onIsVerticalChanged: syncImplicitSize()
    onModuleChanged: syncImplicitSize()
    onParentChanged: syncImplicitSize()

    Component.onCompleted: Qt.callLater(root.syncImplicitSize)

    Timer {
        running: root.moduleActive && barWindow && barWindow.isStartupReady && barWindow.isDataReady && !root.showLayout
        interval: 100
        onTriggered: root.showLayout = true
    }

    transform: Translate {
        x: (root.isVertical || root.showLayout) ? 0 : root.s(60)
        y: (!root.isVertical || root.showLayout) ? 0 : root.s(60)
        Behavior on x { NumberAnimation { duration: 800; easing.type: Easing.OutQuint } }
        Behavior on y { NumberAnimation { duration: 800; easing.type: Easing.OutQuint } }
    }

    function openWellbeing() {
        if (root.isPreview) return;
        ShellRouter.toggle("settings", "wellbeing", root.barWindow ? root.barWindow.screen : null);
    }

    component TimeLabel: Text {
        visible: root.showTime
        text: root.timeText
        font.family: ThemeBackend.fontFamily
        font.pixelSize: root.s(root.isVertical ? (root.isCompact ? 9 : 10) : (root.isCompact ? 11 : 12))
        font.bold: true
        color: hoverArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    Component {
        id: lineComponent

        Column {
            spacing: root.s(root.isVertical ? 1 : 2)

            AxisFlow {
                id: lineRow
                anchors.horizontalCenter: parent.horizontalCenter
                vertical: root.isVertical
                horizontalItemAlignment: Grid.AlignHCenter
                verticalItemAlignment: Grid.AlignVCenter
                spacing: root.s(root.isVertical ? 1 : 4)

                Text {
                    text: root.glyph
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(root.isCompact ? 13 : 14)
                    color: root.tone
                }

                TimeLabel {}
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: root.isVertical ? root.s(16) : Math.max(root.s(16), lineRow.implicitWidth)
                height: root.s(2)
                radius: height / 2
                color: Qt.alpha(ThemeBackend.overlay0, 0.35)

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * root.shownRatio
                    radius: parent.radius
                    color: root.tone
                }
            }
        }
    }

    Component {
        id: ringComponent

        AxisFlow {
            vertical: root.isVertical
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            spacing: root.s(root.isVertical ? 2 : (root.isCompact ? 5 : 6))

            Item {
                width: root.circleSize
                height: root.circleSize

                ShaderEffect {
                    anchors.fill: parent
                    property vector2d itemSize: Qt.vector2d(width, height)
                    property real fillRatio: root.shownRatio
                    property real strokeWidth: root.lineThickness * root.s(100) / 100
                    property real useSineWave: root.isWaveStyle ? 1.0 : 0.0
                    property color accentColor: hoverArea.containsMouse ? Qt.lighter(root.tone, 1.15) : root.tone
                    property vector4d params: Qt.vector4d(root.s(0.9), 0.0, 0.0, 0.0)

                    fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/gauges/circular_wave_gauge.frag.qsb"
                }

                Text {
                    anchors.centerIn: parent
                    text: root.glyph
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(root.isCompact ? 10 : 12)
                    color: ThemeBackend.text
                }
            }

            TimeLabel {}
        }
    }

    ClickButton {
        visible: root.hasBackground
        anchors.centerIn: parent
        width: root.isVertical ? root.pillThickness : root.contentLength
        height: root.isVertical ? root.contentLength : root.pillThickness
        cornerRadius: Math.max(0, ThemeBackend.borderRadius - root.s(2))
        horizontalPadding: 0
        buttonText: ""
        accentColor: root.isCompact ? Qt.lighter(ThemeBackend.surface0, 1.18) : ThemeBackend.surface0
        bgOpacity: root.barOpacity
        opacity: root.showLayout ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        onClicked: root.openWellbeing()
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        enabled: !root.hasBackground && !root.isPreview
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.openWellbeing()
    }

    Loader {
        id: contentLoader
        anchors.centerIn: parent
        sourceComponent: root.isRingStyle ? ringComponent : lineComponent
        opacity: root.showLayout ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
    }
}
