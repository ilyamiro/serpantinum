import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../reusables"
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent
    clip: true
    LayoutMirroring.enabled: I18n.rtl
    LayoutMirroring.childrenInherit: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 185
    property real minHeight: 76
    property real maxWidth: 560
    property real maxHeight: 210
    property real minAspect: 1.6
    property real maxAspect: 4.5

    readonly property real k: Math.max(0.65, Math.min(1.8, Math.min(root.width / 280, root.height / 104)))
    function u(v) { return v * root.k; }

    SubscriptionGate {
        target: ScreenTime
        wanted: root.visible && !root.previewMode
    }

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode

    readonly property int totalSeconds: ScreenTime.totalSeconds
    readonly property int averageSeconds: ScreenTime.averageSeconds
    readonly property int goalSeconds: ScreenTime.dailyLimitSeconds
    readonly property bool hasGoal: ScreenTime.hasDailyLimit
    readonly property real ratio: ScreenTime.progressRatio
    readonly property bool overLimit: hasGoal && ratio >= 1

    readonly property real boxRadius: Math.min(root.u(12), Math.max(root.u(6), ThemeBackend.borderRadius))

    property real animTotal: totalSeconds
    Behavior on animTotal { enabled: root.visible && !root.previewMode; NumberAnimation { duration: 700; easing.type: Easing.OutQuint } }

    property real shownRatio: ScreenTime.clampedProgress
    Behavior on shownRatio { enabled: root.visible && !root.previewMode; NumberAnimation { duration: 600; easing.type: Easing.OutQuint } }

    property color tone: {
        if (Festive.decorations) {
            if (hasGoal && ratio >= 1) return Festive.red;
            if (hasGoal && ratio >= 0.85) return Festive.gold;
            return Festive.red;
        }
        if (hasGoal && ratio >= 1) return ThemeBackend.red;
        if (hasGoal && ratio >= 0.85) return ThemeBackend.yellow;
        return ThemeBackend.mauve;
    }
    Behavior on tone { enabled: root.visible && !root.previewMode; ColorAnimation { duration: 300 } }

    readonly property bool showBox: (root.hasGoal || root.averageSeconds > 0) && root.width >= root.u(235)
    readonly property string boxValue: root.hasGoal ? ScreenTime.formatTime(root.goalSeconds) : ScreenTime.formatTime(root.averageSeconds)

    function openWellbeing() {
        if (root.previewMode) return;
        ShellRouter.toggle("settings", "wellbeing");
    }

    Rectangle {
        id: cardBg
        anchors.fill: parent
        color: (ThemeBackend.liquidGlass && widgetBgBlur.active) ? "transparent" : Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)
        radius: ThemeBackend.borderRadius

        WallpaperBlur {
            id: widgetBgBlur
            z: -1
            opacity: root.surfaceOpacity
            anchors.fill: parent
            radius: parent.radius
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: root.u(16)
        anchors.rightMargin: root.u(16)
        anchors.topMargin: root.u(12)
        anchors.bottomMargin: root.u(12)
        spacing: root.u(14)

        Item {
            id: burstIcon
            Layout.preferredWidth: root.u(62)
            Layout.preferredHeight: root.u(62)
            Layout.alignment: Qt.AlignVCenter

            ShaderEffect {
                anchors.centerIn: parent
                width: burstIcon.width / 0.72
                height: width
                property vector2d itemSize: Qt.vector2d(width, height)
                property color accentColor: root.tone
                property vector4d cfg1: Qt.vector4d(12, 0.055, 1, 1)
                property vector4d cfg2: Qt.vector4d(12, 0.055, 1, 1)
                property vector4d params: Qt.vector4d(0, 0, 0, 0)
                fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/loader_blob.frag.qsb"
            }

            Text {
                anchors.centerIn: parent
                text: String.fromCodePoint(0xF0379)
                font.family: ThemeBackend.iconFont
                font.pixelSize: Math.max(12, root.u(24))
                color: ThemeBackend.base
            }

            Loader {
                active: Festive.decorations
                anchors.fill: parent
                sourceComponent: Item {
                    enabled: false
                    SantaHat {
                        u: Math.max(0.36, burstIcon.width / 62)
                        swaying: root.christmasRunning
                        baseRotation: I18n.rtl ? 16 : -16
                        felt: Festive.red
                        x: I18n.rtl ? burstIcon.width - width * 0.82 - burstIcon.width * 0.04 : -width * 0.18 + burstIcon.width * 0.04
                        y: -height * 0.38
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: !root.previewMode
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openWellbeing()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: root.u(9)

            RowLayout {
                id: compactPair
                readonly property real outerR: root.boxRadius
                readonly property real innerR: root.u(4)
                Layout.fillWidth: true
                spacing: root.u(3)

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1.15
                    Layout.preferredHeight: root.u(48)
                    topLeftRadius: I18n.rtl ? (root.showBox ? compactPair.innerR : compactPair.outerR) : compactPair.outerR
                    bottomLeftRadius: topLeftRadius
                    topRightRadius: I18n.rtl ? compactPair.outerR : (root.showBox ? compactPair.innerR : compactPair.outerR)
                    bottomRightRadius: topRightRadius
                    color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)

                    ColumnLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: root.u(10)
                        anchors.rightMargin: root.u(10)
                        spacing: root.u(1)

                        Text {
                            Layout.fillWidth: true
                            text: I18n.t("guide.wellbeing.today")
                            elide: Text.ElideRight
                            color: ThemeBackend.overlay1
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(7, root.u(9.5))
                            font.weight: Font.Bold
                        }

                        Text {
                            Layout.fillWidth: true
                            text: ScreenTime.formatTime(Math.round(root.animTotal))
                            elide: Text.ElideRight
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(11, root.u(16.5))
                            font.weight: Font.Black
                        }
                    }
                }

                Rectangle {
                    visible: root.showBox
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: root.u(48)
                    topLeftRadius: I18n.rtl ? compactPair.outerR : compactPair.innerR
                    bottomLeftRadius: topLeftRadius
                    topRightRadius: I18n.rtl ? compactPair.innerR : compactPair.outerR
                    bottomRightRadius: topRightRadius
                    color: root.overLimit ? root.tone : Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)

                    ColumnLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: root.u(10)
                        anchors.rightMargin: root.u(10)
                        spacing: root.u(1)

                        Text {
                            Layout.fillWidth: true
                            text: root.hasGoal ? I18n.t("guide.wellbeing.day") : I18n.t("widgets.usageGraph.average", "Avg")
                            elide: Text.ElideRight
                            color: root.overLimit ? ThemeBackend.base : ThemeBackend.overlay1
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(7, root.u(9.5))
                            font.weight: Font.Bold
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.boxValue
                            elide: Text.ElideRight
                            color: root.overLimit ? ThemeBackend.base : ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(10, root.u(14.5))
                            font.weight: Font.Black
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.u(8)
                radius: height / 2
                color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: root.shownRatio > 0.005 ? Math.max(height, parent.width * root.shownRatio) : 0
                    radius: parent.radius
                    color: root.tone

                    Loader {
                        active: Festive.decorations && root.shownRatio > 0.005
                        anchors.fill: parent
                        sourceComponent: FestivePillCandy {
                            u: Math.max(0.5, height / 8)
                            radius: height / 2
                            fillRatio: 1
                            colorA: Festive.red
                            colorB: Festive.cream
                            enabled: false
                        }
                    }
                }
            }
        }
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 10
        sourceComponent: WidgetCardDecor {
            running: root.christmasRunning
            cardRadius: cardBg.radius
            seed: 857
        }
    }
}
