import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import "../../../reusables"
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent
    LayoutMirroring.enabled: I18n.rtl
    LayoutMirroring.childrenInherit: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 200
    property real minHeight: 200
    property real maxWidth: 560
    property real maxHeight: 520
    property real minAspect: 0.7
    property real maxAspect: 2.0

    readonly property real k: Math.max(0.6, Math.min(1.8, Math.min(root.width / 280, root.height / 280)))
    function u(v) { return v * root.k; }

    SubscriptionGate {
        target: SystemInfo
        acquire: "registerUptime"
        release: "unregisterUptime"
        wanted: root.visible && !root.previewMode
    }

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode

    readonly property int uptimeSec: SystemInfo.uptimeSeconds
    readonly property real nowMs: {
        let m = DateTime.minuteEpochMs > 0 ? DateTime.minuteEpochMs : Date.now();
        return Math.floor(m / 60000) * 60000;
    }
    readonly property var bootDate: new Date(SystemInfo.bootTime)
    readonly property real midnightMs: {
        let d = new Date(root.nowMs);
        return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
    }
    readonly property int todaySec: Math.max(0, Math.min(root.uptimeSec, Math.floor((root.nowMs - root.midnightMs) / 1000)))
    readonly property real startHour: Math.max(0, (SystemInfo.bootTime - root.midnightMs) / 3600000)
    readonly property real nowHour: (root.nowMs - root.midnightMs) / 3600000

    readonly property var parts: {
        let s = root.uptimeSec;
        let d = Math.floor(s / 86400);
        let h = Math.floor((s % 86400) / 3600);
        let m = Math.floor((s % 3600) / 60);
        if (d > 0) return [{ n: d, unit: I18n.t("widgets.uptime.days", "d") }, { n: h, unit: I18n.t("widgets.uptime.hours", "h") }];
        return [{ n: h, unit: I18n.t("widgets.uptime.hours", "h") }, { n: m, unit: I18n.t("widgets.uptime.minutes", "min") }];
    }

    function formatDuration(s) {
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        return h + " " + I18n.t("widgets.uptime.hours", "h") + " " + m + " " + I18n.t("widgets.uptime.minutes", "min");
    }

    function formatClock(d) {
        if (SystemInfo.bootTime <= 0) return "--:--";
        let loc = Qt.locale(I18n.qtLocaleName);
        let time = d.toLocaleTimeString(loc, DateTime.is12Hour ? "h:mm AP" : "HH:mm");
        if (d.getTime() >= root.midnightMs) return time;
        return d.toLocaleDateString(loc, "d MMM") + ", " + time;
    }

    component IconBadge: Rectangle {
        property string glyph: ""
        implicitWidth: root.u(24)
        implicitHeight: root.u(24)
        radius: width / 2
        color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)

        Text {
            anchors.centerIn: parent
            text: parent.glyph
            font.family: ThemeBackend.iconFont
            font.pixelSize: root.u(12)
            color: ThemeBackend.subtext1
        }
    }

    component InfoRow: RowLayout {
        property string glyph: ""
        property string label: ""
        property string value: ""
        Layout.fillWidth: true
        spacing: root.u(10)

        IconBadge { glyph: parent.glyph }

        Text {
            text: parent.label
            color: ThemeBackend.liquidGlass ? ThemeBackend.subtext1 : ThemeBackend.subtext0
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Math.max(8, root.u(12))
        }

        Text {
            Layout.fillWidth: true
            text: parent.value
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideLeft
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Math.max(8, root.u(12))
            font.weight: Font.Bold
        }
    }

    Rectangle {
        id: panel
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

    Item {
        id: hero
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: barArea.top
        anchors.bottomMargin: root.u(12)

        Rectangle {
            id: heroMask
            anchors.fill: parent
            topLeftRadius: panel.radius
            topRightRadius: panel.radius
            visible: false
            layer.enabled: root.visible && width > 0 && height > 0
        }

        Item {
            anchors.fill: parent
            opacity: root.surfaceOpacity
            layer.enabled: root.visible && width > 0 && height > 0
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: heroMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(Festive.decorations ? Festive.red : ThemeBackend.mauve, 0.08)
            }

            Loader {
                anchors.fill: parent
                active: !ThemeBackend.liquidGlass
                opacity: 0.55
                Component.onCompleted: if (active) setSource(Qt.resolvedUrl("../../../notifications/styles/MaterialDecor.qml"), { card: decorCard })
            }

            Loader {
                active: Festive.decorations
                anchors.fill: parent
                sourceComponent: WidgetSnowDrift {
                    u: root.k
                    running: root.christmasRunning
                    seed: 827
                    minFaceSize: 70
                }
            }
        }

        HoverHandler {
            id: heroHover
        }

        QtObject {
            id: decorCard
            property color accentColor: Festive.decorations ? Festive.green : ThemeBackend.mauve
            property real contentTopPad: 0
            property bool showIcon: false
            property bool decorActive: root.visible
            property bool isHovered: heroHover.hovered
            function s(v) { return root.u(v); }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.u(16)
            anchors.bottomMargin: root.u(10)
            spacing: root.u(6)

            RowLayout {
                Layout.fillWidth: true
                spacing: root.u(10)

                IconBadge { glyph: String.fromCodePoint(0xF0150) }

                Text {
                    Layout.fillWidth: true
                    text: I18n.t("widgets.uptime.title", "Uptime")
                    elide: Text.ElideRight
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Math.max(8, root.u(12))
                }
            }

            Item { Layout.fillHeight: true }

            Row {
                spacing: root.u(6)

                Repeater {
                    model: 2

                    Row {
                        required property int index
                        readonly property var part: index < root.parts.length ? root.parts[index] : null
                        spacing: root.u(3)

                        Text {
                            id: num
                            text: part ? part.n : ""
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.u(46)
                            font.weight: Font.Bold
                        }

                        Text {
                            anchors.baseline: num.baseline
                            text: part ? part.unit : ""
                            color: ThemeBackend.subtext1
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.u(18)
                            font.weight: Font.Medium
                        }
                    }
                }
            }
        }
    }

    Item {
        id: barArea
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: rows.top
        anchors.leftMargin: root.u(16)
        anchors.rightMargin: root.u(16)
        anchors.bottomMargin: root.u(14)
        height: root.u(28)

        Rectangle {
            id: track
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: root.u(12)
            radius: height / 2
            color: Qt.alpha(ThemeBackend.text, 0.1)

            Rectangle {
                x: track.width * Math.min(root.startHour, root.nowHour) / 24
                width: Math.max(height, track.width * Math.max(0, root.nowHour - root.startHour) / 24)
                height: parent.height
                radius: parent.radius
                color: Festive.decorations ? Festive.red : ThemeBackend.mauve
                Behavior on width { enabled: root.visible && !root.previewMode; NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

                Loader {
                    active: Festive.decorations
                    anchors.fill: parent
                    sourceComponent: FestivePillCandy {
                        u: Math.max(0.55, height / 9)
                        radius: height / 2
                        fillRatio: 1
                        colorA: Festive.red
                        colorB: Festive.cream
                        enabled: false
                    }
                }
            }
        }

        Repeater {
            model: [0, 6, 12, 18, 24]

            Text {
                required property int modelData
                x: track.width * modelData / 24 - (modelData === 0 ? 0 : modelData === 24 ? width : width / 2)
                anchors.bottom: parent.bottom
                text: modelData
                color: ThemeBackend.liquidGlass ? ThemeBackend.subtext1 : ThemeBackend.overlay1
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.max(8, root.u(9))
            }
        }
    }

    ColumnLayout {
        id: rows
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.u(16)
        anchors.bottomMargin: root.u(14)
        spacing: root.u(6)

        InfoRow {
            glyph: String.fromCodePoint(0xF0342)
            label: I18n.t("widgets.uptime.started", "Started")
            value: root.formatClock(root.bootDate)
        }

        InfoRow {
            glyph: String.fromCodePoint(0xF00F6)
            label: I18n.t("widgets.uptime.today", "On today")
            value: root.formatDuration(root.todaySec)
        }

        InfoRow {
            glyph: String.fromCodePoint(0xF0379)
            label: I18n.t("widgets.uptime.machine", "Machine")
            value: SystemInfo.hostname
        }
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 10
        sourceComponent: WidgetCardDecor {
            running: root.christmasRunning
            cardRadius: panel.radius
            seed: 823
        }
    }
}
