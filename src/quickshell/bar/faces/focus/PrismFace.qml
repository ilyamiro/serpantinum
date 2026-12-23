import QtQuick
import "../../../"

Item {
    id: face
    property var widget: null

    readonly property bool isVertical: widget ? widget.isVertical : false
    readonly property bool isCompact: widget ? widget.isCompact : false
    readonly property bool isPreview: widget ? widget.isPreview : false
    readonly property bool isSolid: widget ? widget.isSolid : false
    readonly property bool distinctPills: widget ? widget.distinctPills : false
    readonly property real barOpacity: widget ? widget.barOpacity : ThemeBackend.elementOpacity
    readonly property var barWindow: widget ? widget.barWindow : null
    readonly property string displayText: widget ? widget.displayText : ""
    readonly property real maxLength: widget ? widget.maxLength : 300
    readonly property color accent: widget ? widget.moduleAccent : ThemeBackend.teal
    readonly property color secondaryTone: Qt.colorEqual(accent, ThemeBackend.mauve) ? ThemeBackend.sapphire : ThemeBackend.mauve
    readonly property color tertiaryTone: Qt.colorEqual(accent, ThemeBackend.pink) ? ThemeBackend.teal : ThemeBackend.pink
    readonly property bool shouldAnimate: visible && (!widget || (widget.moduleActive && widget.isFocused && (!barWindow || barWindow.visible !== false)))

    function s(v) {
        return widget ? widget.s(v) : v;
    }

    readonly property real outerPad: (isSolid && !distinctPills) ? s(2) : s(isCompact ? 4 : 5)
    readonly property real capsuleThick: s(isCompact ? 28 : 30)
    readonly property real leadPad: s(isCompact ? 8 : 10)
    readonly property real tailPad: s(isCompact ? 11 : 13)
    readonly property real gemSize: s(isCompact ? 14 : 16)
    readonly property real itemGap: s(isCompact ? 6 : 7)
    readonly property real maxCapsuleLength: Math.max(capsuleThick, maxLength - outerPad * 2)
    readonly property real maxTextLength: Math.max(0, maxCapsuleLength - leadPad - gemSize - itemGap - tailPad)
    readonly property real textLen: Math.min(maxTextLength, Math.ceil(Math.max(titleMetrics.advanceWidth, titleMetrics.width)) + face.s(2))
    readonly property real capsuleLength: Math.min(maxCapsuleLength, leadPad + gemSize + itemGap + textLen + tailPad)
    readonly property real totalLength: Math.min(maxLength, capsuleLength + outerPad * 2)

    implicitWidth: isVertical ? (capsuleThick + s(4)) : totalLength
    implicitHeight: isVertical ? totalLength : (capsuleThick + s(4))

    readonly property int shaderStepMs: 33
    property real shaderTime: 0.0
    property real switchSweep: 0.0
    property real gemSpin: 0.0
    property real hoverAmt: hoverMouse.containsMouse ? 1.0 : 0.0
    property string shownText: displayText

    Behavior on hoverAmt {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    Behavior on gemSpin {
        SpringAnimation { spring: 4.5; damping: 0.55; mass: 1.0; epsilon: 0.05 }
    }

    SequentialAnimation {
        loops: Animation.Infinite
        running: face.shouldAnimate
        PauseAnimation { duration: face.shaderStepMs }
        ScriptAction { script: face.shaderTime = (face.shaderTime + face.shaderStepMs / 1000.0) % 3600.0 }
    }

    SequentialAnimation {
        id: sweepAnim
        NumberAnimation { target: face; property: "switchSweep"; from: 0.0; to: 1.0; duration: 700; easing.type: Easing.OutCubic }
        PropertyAction { target: face; property: "switchSweep"; value: 0.0 }
    }

    SequentialAnimation {
        id: textSwapAnim
        NumberAnimation { target: titleLabel; property: "opacity"; to: 0.15; duration: 95; easing.type: Easing.OutQuad }
        ScriptAction { script: face.shownText = face.displayText }
        NumberAnimation { target: titleLabel; property: "opacity"; to: 1.0; duration: 190; easing.type: Easing.OutCubic }
    }

    onDisplayTextChanged: {
        if (shownText === "" || displayText === "") {
            shownText = displayText;
            return;
        }
        gemSpin += 90.0;
        sweepAnim.restart();
        if (!isVertical) {
            textSwapAnim.restart();
        } else {
            shownText = displayText;
        }
    }

    Timer {
        interval: 4200
        repeat: true
        running: face.isPreview && face.shouldAnimate
        onTriggered: {
            face.gemSpin += 90.0;
            sweepAnim.restart();
        }
    }

    TextMetrics {
        id: titleMetrics
        font.family: face.isVertical ? Qt.application.font.family : ThemeBackend.fontFamily
        font.pixelSize: face.s(face.isCompact ? 11 : 12)
        font.weight: face.isVertical ? Font.Normal : Font.DemiBold
        text: face.displayText
    }

    Item {
        id: capsule
        anchors.centerIn: parent
        width: face.isVertical ? face.capsuleThick : face.capsuleLength
        height: face.isVertical ? face.capsuleLength : face.capsuleThick
        scale: hoverMouse.pressed ? 0.97 : 1.0
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }

        Behavior on width {
            enabled: !face.isVertical && (face.barWindow ? (face.barWindow.startupCascadeFinished && !face.barWindow.positionChanging) : true)
            NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
        }

        Behavior on height {
            enabled: face.isVertical && (face.barWindow ? (face.barWindow.startupCascadeFinished && !face.barWindow.positionChanging) : true)
            NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
        }

        ShaderEffect {
            id: prismShader
            anchors.centerIn: parent
            width: parent.width + face.s(4)
            height: parent.height + face.s(4)

            property vector2d itemSize: Qt.vector2d(width, height)
            property real time: face.shaderTime
            property real switchSweep: face.switchSweep
            property real hoverAmt: face.hoverAmt
            property real cornerRadius: Math.min(Math.min(parent.width, parent.height) * 0.5, Math.max(face.s(8), ThemeBackend.borderRadius))
            property real isVertical: face.isVertical ? 1.0 : 0.0
            property real glassMode: ThemeBackend.liquidGlass ? 1.0 : 0.0
            property real barOpacity: face.barOpacity
            property color accentColor: face.accent
            property color secondaryColor: face.secondaryTone
            property color tertiaryColor: face.tertiaryTone
            property color baseColor: face.isCompact ? Qt.lighter(ThemeBackend.surface0, 1.12) : ThemeBackend.surface0

            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/widgets/focus_prism.frag.qsb"
        }

        Item {
            id: gemBadge
            x: face.isVertical ? (parent.width - width) / 2 : face.leadPad
            y: face.isVertical ? face.leadPad : (parent.height - height) / 2
            width: face.gemSize
            height: face.gemSize

            Text {
                anchors.centerIn: parent
                text: "❖"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: face.s(face.isCompact ? 13 : 14)
                color: hoverMouse.containsMouse ? ThemeBackend.text : face.accent
                rotation: face.gemSpin
                Behavior on color { ColorAnimation { duration: 180 } }
            }
        }

        Item {
            id: textClip
            x: face.isVertical ? 0 : (face.leadPad + face.gemSize + face.itemGap)
            y: face.isVertical ? (face.leadPad + face.gemSize + face.itemGap) : 0
            width: face.isVertical ? parent.width : Math.max(0, parent.width - x - face.tailPad)
            height: face.isVertical ? Math.max(0, parent.height - y - face.tailPad) : parent.height
            clip: true

            Item {
                id: rotator
                anchors.centerIn: parent
                width: face.isVertical ? textClip.height : textClip.width
                height: face.isVertical ? textClip.width : textClip.height
                rotation: face.isVertical ? 90 : 0

                Text {
                    id: titleLabel
                    text: face.shownText
                    font.family: face.isVertical ? Qt.application.font.family : ThemeBackend.fontFamily
                    font.pixelSize: face.s(face.isCompact ? 11 : 12)
                    font.weight: face.isVertical ? Font.Normal : Font.DemiBold
                    color: ThemeBackend.text
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: rotator.width
                    elide: Text.ElideRight
                }
            }
        }

        MouseArea {
            id: hoverMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (face.widget) face.widget.togglePanel("applauncher")
        }
    }
}
