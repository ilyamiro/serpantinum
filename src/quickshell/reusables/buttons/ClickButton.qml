import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import "../"

Item {
    id: root

    property int horizontalPadding: 12
    property int cornerRadius: 10

    property string buttonText: ""
    property string subText: ""
    property string buttonIcon: ""
    property string iconFont: ThemeBackend.iconFont
    property int iconFontSize: 15
    property int textFontSize: 12
    
    property int maxTextWidth: 0
    property int maxWidth: 0
    property int contentAlignment: Qt.AlignHCenter

    readonly property bool hasContent: root.buttonText !== "" || root.subText !== "" || root.buttonIcon !== ""
    property real rawTextWidth: contentLoader.item ? contentLoader.item.rawTextWidth : 0
    property real boundedTextWidth: root.maxTextWidth > 0 ? Math.min(rawTextWidth, root.maxTextWidth) : rawTextWidth

    property real calculatedContentWidth: contentLoader.item ? contentLoader.item.calculatedContentWidth : 0

    property real desiredWidth: calculatedContentWidth + horizontalPadding * 2
    implicitWidth: root.maxWidth > 0 ? Math.min(desiredWidth, root.maxWidth) : desiredWidth
    implicitHeight: 30

    property real availableTextWidth: contentLoader.item ? contentLoader.item.availableTextWidth : Math.max(0, root.width - (root.horizontalPadding * 2))

    property color accentColor: ThemeBackend.surface0
    property color textColor: ThemeBackend.text

    activeFocusOnTab: root.enabled
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            btnMa.clicked({ button: Qt.LeftButton });
            event.accepted = true;
        }
    }

    property bool action_highlight: false
    property string clickSound: "reusables/clickbutton/click.wav"
    property int acceptedButtons: Qt.LeftButton

    signal clicked()
    signal rightClicked()
    signal triggered()
    signal wheel(var wheel)

    property real flashOpacity: 0.0
    property real popScale: 1.0

    property bool isHoveredOrHighlighted: btnMa.containsMouse || root.action_highlight

    property real bgOpacity: 1.0
    property real glassTintScale: 1.0
    property bool glassFlat: false
    property real iconSlotWidth: 0
    property int textFontWeight: -1
    readonly property real effectiveRadius: ThemeBackend.glassControlRadius(root.cornerRadius, height)
    readonly property real effectiveBgOpacity: ThemeBackend.liquidGlass ? (root.bgOpacity > 0.01 ? 1.0 : 0.0) : root.bgOpacity
    readonly property bool isAccentButton: !ThemeBackend.isNeutralColor(accentColor)
    readonly property color displayTextColor: {
        if (!ThemeBackend.liquidGlass) return textColor;
        if (isAccentButton && effectiveBgOpacity > 0.2 && accentColor.a > 0.35) return ThemeBackend.glassContrastText(accentColor);
        const l = 0.2126 * textColor.r + 0.7152 * textColor.g + 0.0722 * textColor.b;
        return (!ThemeBackend.isLightTheme && l < 0.45) || (ThemeBackend.isLightTheme && l > 0.65) ? ThemeBackend.text : textColor;
    }
    function withBgOpacity(c) { return Qt.rgba(c.r, c.g, c.b, c.a * root.bgOpacity); }

    Rectangle {
        id: btnShape
        anchors.fill: parent
        radius: (ThemeBackend.liquidGlass && root.glassFlat) ? root.cornerRadius : root.effectiveRadius
        clip: !ThemeBackend.liquidGlass
        color: ThemeBackend.liquidGlass
            ? (root.glassFlat
                ? (root.isAccentButton && root.effectiveBgOpacity > 0.01
                    ? ThemeBackend.glassAccent(root.accentColor, (btnMa.pressed && root.enabled) ? 0.96 : (root.isHoveredOrHighlighted ? 0.92 : 0.86))
                    : ((btnMa.pressed && root.enabled) ? ThemeBackend.glassPlatterPressed : (root.isHoveredOrHighlighted ? ThemeBackend.glassPlatterHover : "transparent")))
                : "transparent")
            : root.withBgOpacity((btnMa.pressed && root.enabled) ? Qt.darker(root.accentColor, 1.28) : (root.isHoveredOrHighlighted ? Qt.darker(root.accentColor, 1.14) : root.accentColor))
        opacity: root.enabled ? 1.0 : (ThemeBackend.liquidGlass ? 0.4 : 1.0)

        GlassFill {
            id: glass
            anchors.fill: parent
            allowed: root.effectiveBgOpacity > 0.01 && !root.glassFlat
            lens: true
            lensAmount: root.enabled ? Math.min(1, press * 1.4) : 0
            role: root.isAccentButton ? "accent" : "elevated"
            shadow: 0
            press: (btnMa.pressed && root.enabled) ? 1 : (root.isHoveredOrHighlighted ? 0.35 : 0)
            pulse: Math.min(1, root.flashOpacity * 2.5)
            Behavior on press { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            radius: root.effectiveRadius
            tintColor: root.accentColor
            tintAmount: ((btnMa.pressed && root.enabled) ? 0.62 : (root.isHoveredOrHighlighted ? 0.56 : (root.isAccentButton ? 0.52 : 0.44))) * root.effectiveBgOpacity * root.glassTintScale
            Behavior on tintAmount { NumberAnimation { duration: 150 } }
        }

        Behavior on color { enabled: !ThemeBackend.liquidGlass; ColorAnimation { duration: 150 } }
        Behavior on opacity { NumberAnimation { duration: 150 } }

        scale: ThemeBackend.liquidGlass
            ? (root.glassFlat ? 1.0 : ((btnMa.pressed && root.enabled) ? 1.04 : 1.0))
            : (((btnMa.pressed && root.enabled) ? 0.985 : (root.isHoveredOrHighlighted ? 1.015 : 1.0)) * root.popScale)
        Behavior on scale { NumberAnimation { duration: ThemeBackend.liquidGlass ? 260 : 250; easing.type: ThemeBackend.liquidGlass ? Easing.OutBack : Easing.OutQuint; easing.overshoot: 2.2 } }

        SequentialAnimation {
            id: btnPopAnim
            NumberAnimation { target: root; property: "popScale"; to: 1.015; duration: 100; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
        }

        Loader {
            id: contentLoader
            anchors.fill: parent
            active: root.hasContent
            sourceComponent: Component {
                Item {
                    anchors.fill: parent
                    readonly property real rawTextWidth: Math.max(mainLabel.visible ? mainLabel.implicitWidth : 0, subLabel.visible ? subLabel.implicitWidth : 0)
                    readonly property real iconMeasuredWidth: iconLabel.visible ? (root.iconSlotWidth > 0 ? root.iconSlotWidth : iconLabel.implicitWidth) : 0
                    readonly property real calculatedContentWidth: iconMeasuredWidth
                                                                 + (iconLabel.visible && textCol.visible ? mainRow.spacing : 0)
                                                                 + (textCol.visible ? root.boundedTextWidth : 0)
                    readonly property real availableTextWidth: Math.max(0, root.width - (root.horizontalPadding * 2) - (iconLabel.visible ? (iconMeasuredWidth + mainRow.spacing) : 0))

                    RowLayout {
                        id: mainRow
                        layoutDirection: I18n.layoutDirection
                        x: {
                            if (root.contentAlignment === Qt.AlignHCenter) {
                                return Math.round((parent.width - width) / 2);
                            }
                            let alignLeft = (root.contentAlignment === Qt.AlignLeft && !I18n.rtl) || (root.contentAlignment === Qt.AlignRight && I18n.rtl);
                            return alignLeft ? root.horizontalPadding : (parent.width - width - root.horizontalPadding);
                        }
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Text {
                            id: iconLabel
                            visible: root.buttonIcon !== ""
                            text: root.buttonIcon
                            font.family: root.iconFont
                            font.pixelSize: root.iconFontSize
                            color: root.displayTextColor
                            Layout.alignment: Qt.AlignVCenter
                            Layout.preferredWidth: root.iconSlotWidth > 0 ? root.iconSlotWidth : -1
                            horizontalAlignment: root.iconSlotWidth > 0 ? Text.AlignHCenter : Text.AlignLeft
                        }

                        ColumnLayout {
                            id: textCol
                            visible: root.buttonText !== "" || root.subText !== ""
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 0

                            Text {
                                id: mainLabel
                                visible: root.buttonText !== ""
                                text: root.buttonText
                                font.family: ThemeBackend.fontFamily
                                font.weight: root.textFontWeight >= 0 ? root.textFontWeight : ((ThemeBackend.liquidGlass && root.glassFlat) ? Font.Normal : Font.Bold)
                                font.pixelSize: root.textFontSize
                                color: root.displayTextColor
                                horizontalAlignment: root.contentAlignment === Qt.AlignHCenter ? Text.AlignHCenter : I18n.textAlignment
                                elide: Text.ElideRight
                                Layout.maximumWidth: Math.ceil(root.maxTextWidth > 0 ? Math.min(root.maxTextWidth, root.availableTextWidth) : root.availableTextWidth) + 2
                            }

                            Text {
                                id: subLabel
                                visible: root.subText !== ""
                                text: root.subText
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: Math.max(10, root.textFontSize - 6)
                                color: root.displayTextColor
                                horizontalAlignment: root.contentAlignment === Qt.AlignHCenter ? Text.AlignHCenter : I18n.textAlignment
                                opacity: 0.75
                                elide: Text.ElideRight
                                Layout.maximumWidth: Math.ceil(root.maxTextWidth > 0 ? Math.min(root.maxTextWidth, root.availableTextWidth) : root.availableTextWidth) + 2
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: "#ffffff"
            opacity: root.flashOpacity
            visible: !ThemeBackend.liquidGlass && root.flashOpacity > 0.001
        }

        NumberAnimation {
            id: btnFlashAnim
            target: root
            property: "flashOpacity"
            to: 0
            duration: 400
            easing.type: Easing.OutExpo
        }
    }


    MouseArea {
        id: btnMa
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: root.acceptedButtons
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

        onClicked: mouse => {
            if (!root.enabled) return;
            if (mouse.button === Qt.RightButton) {
                root.rightClicked();
                return;
            }
            btnPopAnim.start();
            root.flashOpacity = 0.15;
            btnFlashAnim.start();
            if (typeof Sounds !== "undefined") {
                Sounds.playSfx(root.clickSound);
            }
            root.clicked();
            root.triggered();
        }

        onWheel: wheel => {
            wheel.accepted = false;
            if (!root.enabled) return;
            root.wheel(wheel);
        }
    }
}
