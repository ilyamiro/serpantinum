import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../reusables"
import "../../../"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent
    clip: true
    LayoutMirroring.enabled: I18n.rtl
    LayoutMirroring.childrenInherit: true

    property bool previewMode: false

    property real minWidth: 190
    property real minHeight: 140
    property real maxWidth: 500
    property real maxHeight: 440
    property real minAspect: 0.8
    property real maxAspect: 2.2
    property bool isRound: false
    readonly property bool christmasRunning: Festive.decorations && root.visible

    readonly property real k: Math.max(0.6, Math.min(1.6, Math.min(root.width / Scaler.s(250), root.height / Scaler.s(210))))
    function u(v) { return Scaler.s(v) * root.k; }

    readonly property real avatarSize: u(62)
    readonly property real avatarRise: avatarSize * 0.32
    readonly property real panelHeight: (avatarSize - avatarRise) + u(10) + u(18) + u(14) + buttonSize + pad
    readonly property real frameTop: Math.max(avatarRise + u(38), root.height - frameBottom - panelHeight)
    readonly property real frameSide: u(18)
    readonly property real frameBottom: u(16)
    readonly property real pad: u(14)
    readonly property real buttonSize: u(34)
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
        id: glassFrame
        anchors.fill: parent
        radius: ThemeBackend.clampedBorderRadius
        color: Qt.alpha(ThemeBackend.text, 0.1)
        border.width: 1
        border.color: Qt.alpha(ThemeBackend.text, 0.14)

        WallpaperBlur {
            z: -1
            anchors.fill: parent
            radius: parent.radius
            alwaysOn: true
            blurStrength: 3.0
            tint: 0.25
        }
    }

    Rectangle {
        id: panel
        anchors.fill: parent
        anchors.topMargin: root.frameTop
        anchors.leftMargin: root.frameSide
        anchors.rightMargin: root.frameSide
        anchors.bottomMargin: root.frameBottom
        radius: Math.max(glassFrame.radius - root.frameBottom, root.u(12))
        color: Qt.alpha(ThemeBackend.base, Math.max(0.72, ThemeBackend.elementOpacity * 0.9))

        Item {
            id: header
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: root.pad + root.avatarSize + root.u(12)
            anchors.rightMargin: root.pad
            height: root.avatarSize - root.avatarRise

            ColumnLayout {
                anchors.left: parent.left
                anchors.right: parent.right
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
            }
        }

        RowLayout {
            anchors.top: header.bottom
            anchors.topMargin: root.u(10)
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: root.pad + root.u(2)
            anchors.rightMargin: root.pad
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
                accentColor: Qt.tint(ThemeBackend.text, Qt.alpha(ThemeBackend.mauve, 0.12))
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

    Item {
        anchors.top: panel.top
        anchors.left: panel.left
        anchors.topMargin: -root.avatarRise
        anchors.leftMargin: root.pad
        width: root.avatarSize
        height: root.avatarSize

        ImageBox {
            anchors.fill: parent
            size: width
            cornerRadius: width / 2
            imageRadius: width / 2
            source: SystemInfo.avatarPath !== "" ? "file://" + SystemInfo.avatarPath : ""
            backgroundColor: SystemInfo.avatarPath === "" ? ThemeBackend.surface1 : "transparent"
            borderColor: Qt.alpha(ThemeBackend.text, 0.18)
            borderWidth: 1

            Text {
                anchors.centerIn: parent
                text: ""
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.u(24)
                color: ThemeBackend.text
                visible: SystemInfo.avatarPath === ""
            }
        }

        Loader {
            active: Festive.decorations
            anchors.fill: parent
            z: 10
            sourceComponent: Item {
                enabled: false
                SantaHat {
                    u: Math.max(0.6, Math.min(parent.width, parent.height) / 70)
                    swaying: root.christmasRunning
                    baseRotation: I18n.rtl ? 16 : -16
                    felt: Festive.red
                    x: I18n.rtl ? parent.width - width * 0.82 - parent.width * 0.2 : -width * 0.18 + parent.width * 0.2
                    y: -height * 0.32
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
            cardRadius: glassFrame.radius
        }
    }
}
