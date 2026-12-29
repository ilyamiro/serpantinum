import QtQuick
import QtQuick.Layouts
import "../"
import "../reusables"

Rectangle {
    id: qaBtn
    required property var panel
    Layout.fillWidth: true
    Layout.fillHeight: true
    radius: qaBtn.panel.cardRadius

    property bool isActive: false
    property string iconText: ""
    property string label: ""
    property color activeColor: ThemeBackend.blue
    readonly property bool isHovered: qaMa.containsMouse
    property color contentColor: (isActive && !qaGlass.active) ? ThemeBackend.crust : ((isActive || isHovered) ? ThemeBackend.text : ThemeBackend.subtext0)
    property real customFontSize: 0
    property string customFontFamily: ""
    property string actionId: ""
    property color festiveBulbColor: Festive.gold
    property int festiveSeed: 1
    property bool festiveShowHat: false
    property bool festiveShowHolly: false

    property real togglePulse: 0.0

    onIsActiveChanged: {
        if (qaGlass.active) togglePulseAnim.restart();
    }

    SequentialAnimation {
        id: togglePulseAnim
        NumberAnimation { target: qaBtn; property: "togglePulse"; to: 1.0; duration: 90; easing.type: Easing.OutQuad }
        NumberAnimation { target: qaBtn; property: "togglePulse"; to: 0.0; duration: 560; easing.type: Easing.OutCubic }
    }

    signal leftClicked()
    signal rightClicked()

    color: qaGlass.active ? "transparent" : (isActive ? activeColor : ThemeBackend.faded(qaMa.containsMouse ? ThemeBackend.surface1 : Qt.darker(ThemeBackend.surface0, 1.04)))

    GlassFill {
        id: qaGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: qaBtn.isActive ? qaBtn.activeColor : (qaMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0)
        tintAmount: qaBtn.isActive ? 0.6 : 0.3
        shadow: 1
        press: qaMa.pressed ? 1 : (qaMa.containsMouse ? 0.25 : 0)
        pulse: qaBtn.togglePulse
        Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        Behavior on tintAmount { NumberAnimation { duration: 150 } }
    }
    Behavior on color {
        enabled: qaBtn.panel.visible
        ColorAnimation { duration: 150 }
    }

    Behavior on contentColor {
        enabled: qaBtn.panel.visible
        ColorAnimation { duration: 150 }
    }

    scale: qaMa.pressed ? 0.95 : (qaMa.containsMouse ? 1.01 : 1.0)
    Behavior on scale {
        enabled: qaBtn.panel.visible
        NumberAnimation { duration: 250; easing.type: Easing.OutQuart }
    }

    Loader {
        anchors.fill: parent
        active: Festive.decorations && qaBtn.panel.visible
        sourceComponent: Component {
            Item {
                id: qaUnder
                anchors.fill: parent
                enabled: false
                readonly property bool running: qaBtn.panel.visible && visible
                readonly property bool glowing: qaBtn.actionId === "nightlight" && qaBtn.isActive
                readonly property bool brewing: qaBtn.actionId === "caffeine" && qaBtn.isActive

                Rectangle {
                    anchors.fill: parent
                    radius: qaBtn.radius
                    visible: !qaBtn.isActive
                    color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, qaGlass.active ? 0.08 : 0.1)
                }

                Rectangle {
                    id: nightHalo
                    anchors.centerIn: parent
                    property real pulse: 0
                    width: Math.min(parent.width, parent.height) * (0.62 + 0.16 * pulse)
                    height: width
                    radius: width / 2
                    visible: qaUnder.glowing
                    color: Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 1)
                    opacity: 0.18 + 0.14 * pulse

                    SequentialAnimation on pulse {
                        running: nightHalo.visible && qaUnder.running
                        loops: Animation.Infinite
                        NumberAnimation { to: 1; duration: 1100; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0; duration: 1100; easing.type: Easing.InOutSine }
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(parent.width, parent.height) * 0.64
                    height: width
                    radius: width / 2
                    visible: qaUnder.brewing
                    color: Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.18)
                }
            }
        }
    }

    Row {
        anchors.centerIn: parent
        layoutDirection: I18n.layoutDirection
        spacing: qaBtn.panel.s(8)

        Text {
            id: qaIcon
            anchors.verticalCenter: parent.verticalCenter
            font.family: qaBtn.customFontFamily !== "" ? qaBtn.customFontFamily : ThemeBackend.iconFont
            font.pixelSize: qaBtn.customFontSize > 0 ? qaBtn.customFontSize : qaBtn.panel.s(18)
            font.weight: qaBtn.customFontSize > 0 ? Font.Bold : Font.Normal
            color: qaBtn.contentColor
            text: qaBtn.iconText
            textFormat: Text.PlainText
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, qaBtn.width - qaIcon.width - qaBtn.panel.s(32))
            visible: qaBtn.label !== ""
            font.family: ThemeBackend.fontFamily
            font.pixelSize: qaBtn.panel.s(12)
            font.weight: Font.Bold
            color: qaBtn.contentColor
            text: qaBtn.label
            textFormat: Text.PlainText
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: qaMa
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) qaBtn.rightClicked();
            else qaBtn.leftClicked();
        }
    }

    Loader {
        z: 3
        anchors.fill: parent
        active: Festive.decorations && qaBtn.panel.visible
        sourceComponent: Component {
            SystemPanelQuickActionChristmasDecor {
                panel: qaBtn.panel
                actionId: qaBtn.actionId
                isActive: qaBtn.isActive
                isHovered: qaBtn.isHovered
                cornerRadius: qaBtn.radius
                bulbColor: qaBtn.festiveBulbColor
                seed: qaBtn.festiveSeed
                showHat: qaBtn.festiveShowHat
                showHolly: qaBtn.festiveShowHolly
            }
        }
    }
}
