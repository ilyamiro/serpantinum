import QtQuick
import "../../../reusables"
import "../../../"

Item {
    id: face
    property var widget: null

    readonly property bool isVertical: widget ? widget.isVertical : false
    readonly property bool isCompact: widget ? widget.isCompact : false
    readonly property bool isSolid: widget ? widget.isSolid : false
    readonly property bool distinctPills: widget ? widget.distinctPills : false
    readonly property real barOpacity: widget ? widget.barOpacity : ThemeBackend.elementOpacity
    readonly property var barWindow: widget ? widget.barWindow : null
    readonly property string displayText: widget ? widget.displayText : ""
    readonly property real maxLength: widget ? widget.maxLength : 300

    function s(v) {
        return widget ? widget.s(v) : v;
    }

    readonly property real startPadding: (isSolid && !distinctPills) ? 0 : s(6)
    readonly property real endPadding: (isSolid && !distinctPills) ? 0 : s(12)
    readonly property real maxTextLength: Math.max(0, maxLength - (startPadding + (isVertical ? focusIconButton.height : focusIconButton.width) + innerLayout.spacing + endPadding))
    readonly property real contentLength: Math.min(maxLength, startPadding + (isVertical ? focusIconButton.height : focusIconButton.width) + innerLayout.spacing + (isVertical ? titleClipRect.height : titleTextMain.width) + endPadding)

    implicitWidth: isVertical ? focusIconButton.width : contentLength
    implicitHeight: isVertical ? contentLength : focusIconButton.height

    AxisFlow {
        id: innerLayout
        vertical: face.isVertical
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        anchors.left: face.isVertical ? undefined : parent.left
        anchors.leftMargin: face.isVertical ? 0 : face.startPadding
        anchors.verticalCenter: face.isVertical ? undefined : parent.verticalCenter
        anchors.top: face.isVertical ? parent.top : undefined
        anchors.topMargin: face.isVertical ? face.startPadding : 0
        anchors.horizontalCenter: face.isVertical ? parent.horizontalCenter : undefined
        spacing: (face.isVertical && face.isSolid && !face.distinctPills) ? 0 : face.s(face.isCompact ? 5 : 6)

        IconButton {
            id: focusIconButton
            width: face.s(face.isCompact ? 28 : 30)
            height: face.s(face.isCompact ? 28 : 30)
            cornerRadius: face.s(face.isCompact ? 9 : 10)
            buttonIcon: "✦"
            iconFontSize: face.s(face.isCompact ? 14 : 15)
            accentColor: face.isCompact ? Qt.lighter(ThemeBackend.surface0, 1.18) : ((face.isVertical && face.isSolid && !face.distinctPills) ? "transparent" : ThemeBackend.surface0)
            bgOpacity: face.barOpacity
            textColor: isHoveredOrHighlighted ? ThemeBackend.text : (face.isCompact ? ThemeBackend.subtext0 : ThemeBackend.overlay2)
            onClicked: if (face.widget) face.widget.togglePanel("applauncher")
        }

        Item {
            id: titleClipRect
            width: face.isVertical ? focusIconButton.width : Math.min(face.maxTextLength, titleTextMain.width)
            height: face.isVertical ? Math.min(titleTextMain.implicitWidth, face.maxTextLength) : titleTextMain.height
            clip: true

            Behavior on width {
                enabled: !face.isVertical && (face.barWindow ? (face.barWindow.startupCascadeFinished && !face.barWindow.positionChanging) : true)
                NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
            }

            Item {
                id: rotator
                anchors.centerIn: parent
                width: face.isVertical ? titleClipRect.height : titleClipRect.width
                height: face.isVertical ? titleClipRect.width : titleClipRect.height
                rotation: face.isVertical ? 90 : 0

                Text {
                    id: titleTextMain
                    text: face.displayText
                    font.family: face.isVertical ? Qt.application.font.family : ThemeBackend.fontFamily
                    font.pixelSize: face.s(face.isCompact ? 11 : 12)
                    font.weight: face.isVertical ? Font.Normal : Font.DemiBold
                    color: (face.isVertical || face.isCompact) ? ThemeBackend.text : ThemeBackend.subtext1
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    width: face.isVertical ? rotator.width : Math.min(implicitWidth, face.maxTextLength)

                    property string targetText: face.displayText
                    property real lastChange: 0
                    onTargetTextChanged: {
                        let now = Date.now();
                        let rapid = now - lastChange < 1500;
                        lastChange = now;
                        if (face.isVertical || !face.visible || rapid || titleTextMain.text === "" || targetText === "") {
                            if (titleFadeAnim.running) titleFadeAnim.stop();
                            titleTextMain.opacity = 1.0;
                            titleTextMain.text = targetText;
                            return;
                        }
                        if (titleFadeAnim.running) titleFadeAnim.stop();
                        titleFadeAnim.start();
                    }

                    SequentialAnimation {
                        id: titleFadeAnim
                        NumberAnimation { target: titleTextMain; property: "opacity"; to: 0.0; duration: 80; easing.type: Easing.OutQuad }
                        ScriptAction { script: titleTextMain.text = titleTextMain.targetText; }
                        NumberAnimation { target: titleTextMain; property: "opacity"; to: 1.0; duration: 120; easing.type: Easing.InQuad }
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: face.isVertical
        cursorShape: Qt.PointingHandCursor
        z: -1
        onClicked: if (face.widget) face.widget.togglePanel("applauncher")
    }
}
