import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import "../"

Item {
    id: root
    property bool vertical: false
    implicitWidth: vertical ? 24 : 200
    implicitHeight: vertical ? 200 : 24

    property real from: 0.0
    property real to: 100.0
    property real value: 0.0
    property real dragPreview: value
    readonly property real effectiveValue: root.isDragging ? root.dragPreview : root.value
    property real stepSize: 0.0
    property real defaultValue: from

    property color accentColor: "#89b4fa"
    property color gradColor1: root.accentColor
    property color gradColor2: Qt.lighter(root.accentColor, 1.05)
    property color gradColor3: Qt.lighter(root.accentColor, 1.10)
    property color backgroundColor: "#1e1e2e"
    readonly property bool lightHandle: ThemeBackend.liquidGlass || (0.2126 * root.handleColor.r + 0.7152 * root.handleColor.g + 0.0722 * root.handleColor.b) > 0.5

    property color handleColor: root.accentColor
    property color handleHoverColor: Qt.lighter(root.handleColor, 1.15)
    property color handleDragColor: Qt.lighter(root.handleColor, 1.30)
    property color handleBorderColor: Qt.rgba(0, 0, 0, root.isDragging ? 0.20 : 0.10)

    property real cornerRadius: (root.vertical ? width : height) / 2
    property real handleSize: root.vertical ? root.width : root.height
    property real handleRadius: handleSize / 2

    property bool enabled: true
    property bool isDragging: false
    property bool action_highlight: false
    property bool alwaysShowHandle: false
    property real keyStep: root.stepSize > 0 ? root.stepSize : (root.to - root.from) / 20

    activeFocusOnTab: root.enabled
    Keys.onPressed: (event) => {
        if (!root.enabled) return;
        let dir = 0;
        if (event.key === Qt.Key_Right) dir = I18n.rtl ? -1 : 1;
        else if (event.key === Qt.Key_Left) dir = I18n.rtl ? 1 : -1;
        else if (root.vertical && event.key === Qt.Key_Up) dir = 1;
        else if (root.vertical && event.key === Qt.Key_Down) dir = -1;
        else if (event.key === Qt.Key_Home) {
            root.setValue(root.from, true);
            root.dragFinished();
            event.accepted = true;
            return;
        } else if (event.key === Qt.Key_End) {
            root.setValue(root.to, true);
            root.dragFinished();
            event.accepted = true;
            return;
        }
        if (dir === 0) return;
        root.setValue(root.effectiveValue + dir * root.keyStep, true);
        root.dragFinished();
        event.accepted = true;
    }

    property bool showValueBubble: true
    property bool showTooltip: false
    property var valueFormatter: function(v) { return Math.round(v).toString() }

    property string dragTickSound: "reusables/draggable/tick.wav"

    signal moved(real val)
    signal dragStarted()
    signal dragFinished()
    signal triggered()

    property real visualPosition: Math.max(0.0, Math.min(1.0, (root.effectiveValue - from) / Math.max(0.0001, to - from)))
    property real animPosition: visualPosition
    readonly property real percentage: root.visualPosition * 100

    property real flow: 0
    property real lastPosition: 0
    property real glassReveal: (ThemeBackend.liquidGlass && (root.isDragging || root.flow > 0.03)) ? 1.0 : 0.0
    Behavior on glassReveal { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

    Component.onCompleted: lastPosition = animPosition

    onAnimPositionChanged: {
        const span = root.vertical ? root.height : root.width;
        const d = Math.abs(animPosition - lastPosition) * span;
        lastPosition = animPosition;
        if (!root.visible || !ThemeBackend.liquidGlass || d < 0.05) return;
        flow = Math.min(1, flow + d / 28);
        if (!flowDecay.running) flowDecay.start();
    }

    FrameAnimation {
        id: flowDecay
        onTriggered: {
            if (!root.visible) {
                root.flow = 0;
                stop();
                return;
            }
            root.flow *= Math.pow(0.88, frameTime / 0.016);
            if (root.flow < 0.01) {
                root.flow = 0;
                stop();
            }
        }
    }

    Behavior on animPosition {
        enabled: root.visible && !root.isDragging
        NumberAnimation {
            duration: 250
            easing.type: Easing.OutCubic
        }
    }

    property bool isHoveredOrHighlighted: (sliderMa.containsMouse || root.action_highlight) && root.enabled
    property bool valueBubbleVisible: false
    property bool handleShouldShow: root.enabled && (root.alwaysShowHandle || root.isDragging)

    property real targetScale: {
        if (!root.handleShouldShow) return 0.0;
        if (ThemeBackend.liquidGlass) {
            if (root.isDragging) return 1.08;
            if (root.alwaysShowHandle || root.isHoveredOrHighlighted) return 1.02;
            return 1.0;
        }
        if (root.isDragging) return 1.40;
        if (root.alwaysShowHandle || root.isHoveredOrHighlighted) return 1.23;
        return 1.0;
    }

    Behavior on targetScale {
        NumberAnimation {
            duration: 150
            easing.type: Easing.OutBack
        }
    }

    property real _lastStepValue: effectiveValue
    property double _lastTickTime: 0

    function clampVal(v) {
        return Math.max(root.from, Math.min(root.to, v));
    }

    function snapVal(v) {
        if (root.stepSize > 0) return Math.round(v / root.stepSize) * root.stepSize;
        return v;
    }

    function valueAtPos(mx, my) {
        let pct = root.vertical
            ? Math.max(0.0, Math.min(1.0, (root.height - my) / Math.max(1, root.height)))
            : Math.max(0.0, Math.min(1.0, mx / Math.max(1, root.width)));
        return clampVal(snapVal(root.from + pct * (root.to - root.from)));
    }

    function valueAtX(mx) {
        return valueAtPos(mx, 0);
    }

    function playTickThrottled(vol) {
        if (typeof Sounds === "undefined") return;
        let now = Date.now();
        if (now - root._lastTickTime >= 50) {
            root._lastTickTime = now;
            Sounds.playSfx(root.dragTickSound, vol);
        }
    }

    function setValue(v, playTick) {
        if (!root.enabled) return;
        let snapped = clampVal(snapVal(v));
        if (snapped === root.effectiveValue) return;
        root.dragPreview = snapped;
        root.moved(snapped);
        pulseHandle();
        if (playTick) {
            playTickThrottled(0.6);
        }
    }

    function nudge(dir) {
        if (!root.enabled) return;
        let step = root.stepSize > 0 ? root.stepSize : (root.to - root.from) / 100;
        setValue(root.effectiveValue + dir * step, true);
    }

    function pulseHandle() {
        handle.popScale = 1.0;
        handlePopAnim.restart();
    }

    Rectangle {
        id: bgTrack
        anchors.fill: parent
        radius: root.cornerRadius
        color: ThemeBackend.liquidGlass ? "transparent" : root.backgroundColor
        opacity: root.enabled ? 1.0 : (ThemeBackend.liquidGlass ? 0.4 : 0.5)
        clip: true

        GlassFill {
            id: trackGlass
            anchors.fill: parent
            radius: parent.radius
            role: "well"
            tintColor: root.backgroundColor
            tintAmount: 0.24
        }

        Behavior on color { enabled: !ThemeBackend.liquidGlass; ColorAnimation { duration: 150 } }
        Behavior on opacity {
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutCubic
            }
        }

        Item {
            id: fillTrack
            x: 0
            y: root.vertical ? Math.max(0, Math.min(bgTrack.height, handle.y)) : 0
            width: root.vertical ? bgTrack.width : Math.max(0, Math.min(bgTrack.width, handle.x + handle.width))
            height: root.vertical ? Math.max(0, Math.min(bgTrack.height, bgTrack.height - handle.y)) : bgTrack.height
            opacity: root.animPosition > 0.001 ? 1.0 : 0.0
            visible: opacity > 0.001

            Rectangle {
                id: fillRect
                anchors.fill: parent
                radius: root.cornerRadius
                readonly property color resolvedAccent: ThemeBackend.liquidGlass ? ThemeBackend.glassAccentColor(root.accentColor) : root.accentColor

                gradient: Gradient {
                    orientation: root.vertical ? Gradient.Vertical : Gradient.Horizontal
                    GradientStop { position: 0.0; color: ThemeBackend.liquidGlass ? fillRect.resolvedAccent : (root.vertical ? root.gradColor3 : root.gradColor1); Behavior on color { ColorAnimation { duration: 150 } } }
                    GradientStop { position: 0.5; color: ThemeBackend.liquidGlass ? Qt.lighter(fillRect.resolvedAccent, 1.04) : root.gradColor2; Behavior on color { ColorAnimation { duration: 150 } } }
                    GradientStop { position: 1.0; color: ThemeBackend.liquidGlass ? Qt.lighter(fillRect.resolvedAccent, 1.08) : (root.vertical ? root.gradColor1 : root.gradColor3); Behavior on color { ColorAnimation { duration: 150 } } }
                }
            }

            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        }
    }

    Rectangle {
        id: handle
        visible: root.targetScale > 0.001
        readonly property int textLength: handleText.text ? handleText.text.length : 0
        readonly property real fontScale: textLength <= 2 ? 1.0 : Math.max(0.65, 1.0 - (textLength - 2) * 0.09)
        readonly property real textPadding: Math.min(10, Math.max(4, Math.round(root.handleSize * 0.25)))

        readonly property real baseWidth: root.showValueBubble ? Math.max(root.handleSize, Math.round(handleText.contentWidth + textPadding)) : root.handleSize
        readonly property real dragStretch: ThemeBackend.liquidGlass ? (0.15 * Math.min(1.0, Math.max(root.flow, root.isDragging ? 0.45 : 0.0))) : 0.0

        width: root.vertical ? baseWidth : Math.round(baseWidth * (1.0 + dragStretch))
        height: root.vertical ? Math.round(root.handleSize * (1.0 + dragStretch)) : root.handleSize
        radius: Math.min(width, height) / 2
        x: root.vertical ? (root.width - width) / 2 : root.animPosition * (root.width - width)
        y: root.vertical ? (1.0 - root.animPosition) * (root.height - height) : (root.height - height) / 2
        color: ThemeBackend.liquidGlass ? "transparent" : (root.isDragging ? root.handleDragColor : (root.isHoveredOrHighlighted ? root.handleHoverColor : root.handleColor))

        LiquidLensOverlay {
            z: 0
            anchors.fill: parent
            sourceItem: bgTrack
            sampleX: handle.x
            sampleY: handle.y
            sampleWidth: handle.width
            sampleHeight: handle.height
            radius: handle.radius
            activeAmount: root.glassReveal
            motion: root.flow
            energy: root.glassReveal * 0.75
            tintColor: "#ffffff"
            tintAmount: 0.65
            frost: 0.30
            ior: 1.30
            dispersion: 0.025
            rim: 0.84
            shadowAmt: 0.0
            glassPad: 2
        }

        GlassFill {
            id: handleGlass
            z: 1
            anchors.fill: parent
            radius: handle.radius
            role: "thumb"
            tintColor: "#ffffff"
            shadow: 0.90
            rim: 0.80
            press: root.isDragging ? 0.80 : (root.isHoveredOrHighlighted ? 0.25 : 0)
            opacity: Math.max(0.84, 1.0 - 0.14 * root.glassReveal)
            Behavior on press { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }

        property real popScale: 1.0
        property real flashOpacity: 0.0

        opacity: root.enabled ? 1.0 : (ThemeBackend.liquidGlass ? 0.4 : 0.5)
        scale: root.targetScale * (ThemeBackend.liquidGlass ? 1.0 : popScale)
        transform: Scale {
            origin.x: handle.width / 2
            origin.y: handle.height / 2
            xScale: ThemeBackend.liquidGlass ? 1.0 : (root.vertical ? 1 - 0.12 * root.flow : 1 + 0.45 * root.flow)
            yScale: ThemeBackend.liquidGlass ? 1.0 : (root.vertical ? 1 + 0.45 * root.flow : 1 - 0.12 * root.flow)
        }

        Behavior on color { enabled: !ThemeBackend.liquidGlass; ColorAnimation { duration: 150 } }
        Behavior on width {
            enabled: !root.isDragging
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutCubic
            }
        }
        Behavior on height {
            enabled: !root.isDragging
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutCubic
            }
        }

        SequentialAnimation {
            id: handlePopAnim
            NumberAnimation {
                target: handle
                property: "popScale"
                to: 1.12
                duration: 100
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: handle
                property: "popScale"
                to: 1.0
                duration: 250
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "#ffffff"
            opacity: handle.flashOpacity
            visible: handle.flashOpacity > 0.001
        }

        NumberAnimation {
            id: handleFlashAnim
            target: handle
            property: "flashOpacity"
            to: 0
            duration: 250
            easing.type: Easing.OutCubic
        }

        Text {
            id: handleText
            z: 3
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.valueFormatter(root.effectiveValue)
            color: ThemeBackend.liquidGlass ? "#141418" : (root.lightHandle ? Qt.hsla(root.accentColor.hslHue, root.accentColor.hslSaturation, 0.12, 1.0) : "#ffffff")
            font.family: ThemeBackend.fontFamily
            font.weight: Font.Bold
            font.pixelSize: Math.max(8, Math.round(root.handleSize * 0.42 * handle.fontScale))
            visible: root.showValueBubble
        }
    }

    Loader {
        id: valueBubbleLoader
        active: root.showTooltip && (root.isHoveredOrHighlighted || root.valueBubbleVisible)
        sourceComponent: Rectangle {
            id: valueBubble
            property real previewVal: root.valueAtPos(sliderMa.mouseX, sliderMa.mouseY)
            property bool shouldShow: root.showTooltip && !root.isDragging && root.isHoveredOrHighlighted && (root.valueFormatter(previewVal) !== root.valueFormatter(root.effectiveValue))

            visible: opacity > 0.001
            opacity: shouldShow ? 1.0 : 0.0
            scale: shouldShow ? 1.0 : 0.85
            onVisibleChanged: root.valueBubbleVisible = visible
            Component.onCompleted: root.valueBubbleVisible = visible

            Behavior on opacity {
                NumberAnimation {
                    duration: 250
                    easing.type: Easing.OutQuint
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: 250
                    easing.type: Easing.OutBack
                }
            }

            width: bubbleText.contentWidth + 16
            height: 22
            radius: 8
            color: root.accentColor

            property real targetCenter: root.vertical
                ? Math.max(0, Math.min(root.height, sliderMa.mouseY))
                : Math.max(0, Math.min(root.width, sliderMa.mouseX))

            x: root.vertical
                ? handle.x - width - 8
                : Math.max(0, Math.min(root.width - width, targetCenter - width / 2))
            y: root.vertical
                ? Math.max(0, Math.min(root.height - height, targetCenter - height / 2))
                : handle.y - height - 8

            Behavior on x {
                enabled: !root.isDragging && !root.vertical
                NumberAnimation {
                    duration: 90
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on y {
                enabled: !root.isDragging && root.vertical
                NumberAnimation {
                    duration: 90
                    easing.type: Easing.OutCubic
                }
            }

            Rectangle {
                width: 8
                height: 8
                color: parent.color
                rotation: 45
                x: root.vertical ? parent.width - 4 : (parent.width - width) / 2
                y: root.vertical ? (parent.height - height) / 2 : parent.height - 4
            }

            Text {
                id: bubbleText
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: root.valueFormatter(valueBubble.previewVal)
                color: Qt.hsla(root.accentColor.hslHue, root.accentColor.hslSaturation, 0.12, 1.0)
                font.family: ThemeBackend.fontFamily
                font.weight: Font.Bold
                font.pixelSize: 11
            }
        }
    }

    MouseArea {
        id: sliderMa
        anchors.fill: parent
        hoverEnabled: root.enabled
        enabled: root.enabled
        preventStealing: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

        property real wheelAccumulator: 0

        onPressed: mouse => {
            if (!root.enabled) return;
            root.isDragging = true;
            root.dragPreview = root.value;
            root._lastStepValue = root.value;
            root.dragStarted();
            updateVal(mouse.x, mouse.y);
        }

        onPositionChanged: mouse => {
            if (pressed && root.enabled) {
                updateVal(mouse.x, mouse.y);
            }
        }

        onReleased: {
            if (!root.enabled) return;
            root.isDragging = false;
            root.dragFinished();
            root.triggered();
            handle.flashOpacity = 0.35;
            handleFlashAnim.start();
        }

        onDoubleClicked: {
            if (!root.enabled) return;
            root.setValue(root.defaultValue, false);
            root.dragFinished();
        }

        onWheel: wheel => {
            if (!root.enabled) return;
            wheelAccumulator += wheel.angleDelta.y;
            const threshold = 120;
            while (wheelAccumulator >= threshold) {
                root.nudge(1);
                wheelAccumulator -= threshold;
            }
            while (wheelAccumulator <= -threshold) {
                root.nudge(-1);
                wheelAccumulator += threshold;
            }
        }

        function updateVal(mx, my) {
            let pct = root.vertical
                ? Math.max(0.0, Math.min(1.0, (height - my) / height))
                : Math.max(0.0, Math.min(1.0, mx / width));
            let raw = root.from + pct * (root.to - root.from);
            let newVal = root.clampVal(root.snapVal(raw));

            let changed = (root.stepSize > 0 && newVal !== root._lastStepValue);
            if (changed) {
                root._lastStepValue = newVal;
            }

            root.dragPreview = newVal;
            root.moved(newVal);

            if (changed) {
                root.playTickThrottled(0.5);
            }
        }
    }
}
