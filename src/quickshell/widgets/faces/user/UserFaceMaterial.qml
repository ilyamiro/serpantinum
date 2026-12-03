import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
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

    property real minWidth: 190
    property real minHeight: 100
    property real maxWidth: 500
    property real maxHeight: 360
    property real minAspect: 0.8
    property real maxAspect: 3.2
    property bool isRound: false
    readonly property bool christmasRunning: Festive.decorations && root.visible

    readonly property real k: Math.max(0.6, Math.min(1.6, Math.min(root.width / Scaler.s(250), root.height / Scaler.s(124))))
    function u(v) { return Scaler.s(v) * root.k; }

    readonly property real avatarSize: u(44)
    readonly property real pad: u(12)
    readonly property real buttonSize: u(32)
    readonly property real buttonRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, u(10)) : u(10)

    readonly property string identity: SystemInfo.username + (SystemInfo.hostname !== "" ? "@" + SystemInfo.hostname : "")
    property string uptime: SystemInfo.uptime
    readonly property string weatherDesc: {
        let d = Weather.data;
        if (!d) return "";
        if (d.forecast && d.forecast[0] && d.forecast[0].desc) return d.forecast[0].desc;
        return d.desc ? d.desc : "";
    }

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        onLoaded: {
            let txt = text();
            if (!txt) return;
            let sec = Math.floor(parseFloat(txt.trim().split(/\s+/)[0]));
            if (isNaN(sec)) return;
            let d = Math.floor(sec / 86400);
            let h = Math.floor((sec % 86400) / 3600);
            let m = Math.floor((sec % 3600) / 60);
            let res = "";
            if (d > 0) res += d + "d ";
            if (h > 0 || d > 0) res += h + "h ";
            res += m + "m";
            root.uptime = res;
        }
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.visible
        triggeredOnStart: true
        onTriggered: uptimeFile.reload()
    }


    Rectangle {
        id: panel
        anchors.fill: parent
        radius: ThemeBackend.clampedBorderRadius
        color: Qt.alpha(ThemeBackend.base, root.surfaceOpacity)

        Item {
            id: hero
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: actions.top
            anchors.bottomMargin: root.pad

            Rectangle {
                id: heroMask
                anchors.fill: parent
                topLeftRadius: panel.radius
                topRightRadius: panel.radius
                visible: false
                layer.enabled: true
            }

            Item {
                anchors.fill: parent
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: heroMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }

                Rectangle {
                    anchors.fill: parent
                    color: Qt.alpha(ThemeBackend.mauve, 0.16)
                    visible: !Festive.decorations
                }

                Loader {
                    active: Festive.decorations
                    anchors.fill: parent
                    sourceComponent: Rectangle {
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.16) }
                            GradientStop { position: 1.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.14) }
                        }
                    }
                }

                Loader {
                    anchors.fill: parent
                    Component.onCompleted: setSource(Qt.resolvedUrl("../../../notifications/styles/MaterialDecor.qml"), { card: decorCard })
                }

                Loader {
                    active: Festive.decorations
                    anchors.fill: parent
                    sourceComponent: WidgetSnowDrift {
                        u: root.k
                        running: root.christmasRunning
                        seed: 839
                        minFaceSize: 60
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

            Item {
                id: avatar
                anchors.left: parent.left
                anchors.leftMargin: root.pad
                anchors.verticalCenter: parent.verticalCenter
                width: root.avatarSize
                height: root.avatarSize

                ImageBox {
                    anchors.fill: parent
                    size: width
                    cornerRadius: width / 2
                    imageRadius: width / 2
                    source: SystemInfo.avatarPath !== "" ? "file://" + SystemInfo.avatarPath : ""
                    backgroundColor: SystemInfo.avatarPath === "" ? ThemeBackend.surface1 : "transparent"
                    borderColor: Festive.decorations ? Qt.alpha(Festive.gold, 0.8) : Qt.alpha(ThemeBackend.text, 0.18)
                    borderWidth: Festive.decorations ? Math.max(1.5, root.u(2)) : 1

                    Text {
                        anchors.centerIn: parent
                        text: ""
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.u(24)
                        color: ThemeBackend.text
                        visible: SystemInfo.avatarPath === ""
                    }
                }
            }

            ColumnLayout {
                anchors.left: avatar.right
                anchors.leftMargin: root.u(12)
                anchors.right: parent.right
                anchors.rightMargin: root.u(44)
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.u(1)

                Text {
                    Layout.fillWidth: true
                    text: root.identity
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignLeft
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.u(13)
                    font.weight: Font.Medium
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.uptime !== ""
                    text: I18n.t("widgets.user.uptime", { time: root.uptime })
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignLeft
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.u(10)
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: root.u(2)
                    visible: Weather.isReady && root.weatherDesc !== ""
                    spacing: root.u(6)

                    Text {
                        text: Weather.currentIcon
                        color: ThemeBackend.subtext1
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.u(13)
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "• " + root.weatherDesc + (Weather.currentTemp !== "" ? ", " + Weather.currentTempFormatted : "")
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignLeft
                        color: ThemeBackend.subtext1
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.u(12)
                    }
                }
            }
        }

        RowLayout {
            id: actions
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: root.pad
            height: root.buttonSize
            spacing: root.u(8)

            ClickButton {
                Layout.fillWidth: true
                Layout.fillHeight: true
                cornerRadius: root.buttonRadius
                horizontalPadding: root.u(14)
                buttonIcon: ""
                iconFontSize: root.u(13)
                buttonText: I18n.t("widgets.user.lock", "Lock")
                textFontSize: root.u(13)
                accentColor: Qt.tint(ThemeBackend.text, Qt.alpha(Festive.decorations ? Festive.red : ThemeBackend.mauve, Festive.decorations ? 0.2 : 0.12))
                textColor: ThemeBackend.crust
                onClicked: Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/lock.sh"])
            }

            IconButton {
                Layout.preferredWidth: root.buttonSize
                Layout.preferredHeight: root.buttonSize
                size: root.buttonSize
                cornerRadius: root.buttonRadius
                buttonIcon: ""
                iconFontSize: root.u(14)
                accentColor: ThemeBackend.surface1
                bgOpacity: ThemeBackend.elementOpacity
                textColor: ThemeBackend.text
                onClicked: ShellRouter.toggle("settings")
            }

            FillButton {
                Layout.preferredWidth: root.buttonSize
                Layout.preferredHeight: root.buttonSize
                vertical: true
                horizontalPadding: 0
                cornerRadius: root.buttonRadius
                buttonIcon: "󰑓"
                buttonText: ""
                iconFontSize: root.u(14)
                accentColor: Festive.decorations ? Festive.gold : ThemeBackend.blue
                baseColor: ThemeBackend.surface1
                hoverColor: powerButton.hoverColor
                bgOpacity: ThemeBackend.elementOpacity
                textColor: ThemeBackend.text
                restTextColor: ThemeBackend.subtext0
                filledTextColor: ThemeBackend.crust
                fillDuration: 1375
                autoResetTimeout: 450

                onTriggered: rebootTimer.restart()

                Timer {
                    id: rebootTimer
                    interval: 450
                    repeat: false
                    onTriggered: Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/system/reboot.sh"])
                }
            }

            FillButton {
                id: powerButton
                Layout.preferredWidth: root.buttonSize
                Layout.preferredHeight: root.buttonSize
                vertical: true
                horizontalPadding: 0
                cornerRadius: root.buttonRadius
                buttonIcon: "\uf011"
                buttonText: ""
                iconFontSize: root.u(14)
                accentColor: Festive.decorations ? Festive.red : ThemeBackend.red
                baseColor: ThemeBackend.surface1
                hoverColor: ThemeBackend.surface2 !== undefined ? ThemeBackend.surface2 : Qt.lighter(ThemeBackend.surface1, 1.12)
                bgOpacity: ThemeBackend.elementOpacity
                textColor: ThemeBackend.text
                restTextColor: ThemeBackend.subtext0
                filledTextColor: ThemeBackend.crust
                fillDuration: 2000
                autoResetTimeout: 450

                onTriggered: poweroffTimer.restart()

                Timer {
                    id: poweroffTimer
                    interval: 450
                    repeat: false
                    onTriggered: Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/system/poweroff.sh"])
                }
            }
        }
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 20
        sourceComponent: UserChristmasDecor {
            running: root.christmasRunning
            cardRadius: panel.radius
        }
    }

    Loader {
        active: Festive.decorations
        x: avatar.x
        y: avatar.y
        width: avatar.width
        height: avatar.height
        z: 30
        sourceComponent: Item {
            enabled: false
            SantaHat {
                u: Math.max(0.6, Math.min(parent.width, parent.height) / 50)
                swaying: root.christmasRunning
                baseRotation: I18n.rtl ? 16 : -16
                felt: Festive.red
                x: I18n.rtl ? parent.width - width * 0.82 - parent.width * 0.12 : -width * 0.18 + parent.width * 0.12
                y: -height * 0.5
            }
        }
    }
}
