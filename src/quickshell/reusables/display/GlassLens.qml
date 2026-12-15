import QtQuick
import "../../"
import "../"

Item {
    id: root

    property bool shown: true
    property bool instant: false
    property real targetX: 0
    property real targetY: 0
    property real targetWidth: 0
    property real targetHeight: 0

    property real radius: 8
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius

    property color tintColor: ThemeBackend.base
    property real tintAmount: 0.4
    property real tintStrength: 0.5
    property real shadow: 1
    property real restPress: 0.35
    property real press: 0
    property real pulse: 0
    property bool allowed: true
    property string role: ""
    property Item backdropOverride: null

    property real magnify: 0
    property real maxMagnify: 0.16
    property int fastDuration: 155
    property int slowDuration: 340
    property int liftDuration: 220
    property int fadeDuration: 160

    readonly property bool glassActive: glass.active
    readonly property bool hasTarget: shown && targetWidth > 0 && targetHeight > 0
    readonly property bool moving: hasTarget && (Math.abs(actualLeft - targetX) > 0.5
        || Math.abs(actualRight - (targetX + targetWidth)) > 0.5
        || Math.abs(actualTop - targetY) > 0.5
        || Math.abs(actualBottom - (targetY + targetHeight)) > 0.5)

    property real actualLeft: 0
    property real actualRight: 0
    property real actualTop: 0
    property real actualBottom: 0
    property bool placed: false
    property bool settling: false
    property bool _destroyed: false
    property real lastCenterX: 0
    property real lastCenterY: 0
    property real lastFrameX: 0
    property real lastFrameY: 0
    property real motionX: 0
    property real motionY: 0
    readonly property real motion: Math.min(1, Math.max(motionX, motionY))

    property real lift: (glass.active && (moving || press > 0.05)) ? 1.0 : 0.0
    Behavior on lift { NumberAnimation { duration: root.liftDuration; easing.type: Easing.OutCubic } }
    readonly property real lensReveal: Math.max(lift, motion * 0.85)

    function trackVelocity() {
        const cx = (actualLeft + actualRight) * 0.5;
        const cy = (actualTop + actualBottom) * 0.5;
        const dx = Math.abs(cx - lastFrameX);
        const dy = Math.abs(cy - lastFrameY);
        lastFrameX = cx;
        lastFrameY = cy;
        if (!placed || !glass.active || settling) return;
        if (dx > 0.25) {
            motionX = Math.min(1, motionX + dx / 26);
            if (!motionDecay.running) motionDecay.start();
        }
        if (dy > 0.25) {
            motionY = Math.min(1, motionY + dy / 26);
            if (!motionDecay.running) motionDecay.start();
        }
    }

    onActualLeftChanged: trackVelocity()
    onActualRightChanged: trackVelocity()
    onActualTopChanged: trackVelocity()
    onActualBottomChanged: trackVelocity()

    FrameAnimation {
        id: motionDecay
        onTriggered: {
            const k = Math.pow(0.86, frameTime / 0.016);
            root.motionX *= k;
            root.motionY *= k;
            if (root.motionX < 0.008 && root.motionY < 0.008) {
                root.motionX = 0;
                root.motionY = 0;
                stop();
            }
        }
    }

    function runEdge(anim, value, fast) {
        anim.stop();
        anim.duration = fast ? fastDuration : slowDuration;
        anim.easing.type = fast ? Easing.OutCubic : Easing.OutBack;
        anim.easing.overshoot = fast ? 0 : 0.72;
        anim.to = value;
        anim.start();
    }

    function snap() {
        leftAnim.stop();
        rightAnim.stop();
        topAnim.stop();
        bottomAnim.stop();
        if (targetX > actualLeft) {
            actualRight = targetX + targetWidth;
            actualLeft = targetX;
        } else {
            actualLeft = targetX;
            actualRight = targetX + targetWidth;
        }
        if (targetY > actualTop) {
            actualBottom = targetY + targetHeight;
            actualTop = targetY;
        } else {
            actualTop = targetY;
            actualBottom = targetY + targetHeight;
        }
        lastCenterX = targetX + targetWidth / 2;
        lastCenterY = targetY + targetHeight / 2;
        lastFrameX = lastCenterX;
        lastFrameY = lastCenterY;
        motionX = 0;
        motionY = 0;
    }

    function sync() {
        if (_destroyed || !hasTarget) return;
        if (!placed || !glass.active || settling || instant) {
            snap();
            placed = true;
            return;
        }
        const cx = targetX + targetWidth / 2;
        const cy = targetY + targetHeight / 2;
        const movingRight = cx > lastCenterX + 0.5;
        const movingLeft = cx < lastCenterX - 0.5;
        const movingDown = cy > lastCenterY + 0.5;
        const movingUp = cy < lastCenterY - 0.5;
        lastCenterX = cx;
        lastCenterY = cy;
        runEdge(leftAnim, targetX, movingLeft);
        runEdge(rightAnim, targetX + targetWidth, movingRight);
        runEdge(topAnim, targetY, movingUp);
        runEdge(bottomAnim, targetY + targetHeight, movingDown);
    }

    function scheduleSync() {
        if (!_destroyed) Qt.callLater(root.sync);
    }

    onTargetXChanged: scheduleSync()
    onTargetYChanged: scheduleSync()
    onTargetWidthChanged: scheduleSync()
    onTargetHeightChanged: scheduleSync()
    onHasTargetChanged: scheduleSync()
    onInstantChanged: if (instant) scheduleSync()
    Component.onCompleted: scheduleSync()
    Component.onDestruction: _destroyed = true

    Connections {
        target: glass
        function onActiveChanged() {
            if (!root._destroyed) Qt.callLater(root.handleGlassToggled);
        }
    }

    function handleGlassToggled() {
        if (_destroyed) return;
        settling = glass.active;
        if (glass.active) settleTimer.restart();
        if (!hasTarget) return;
        snap();
        placed = true;
    }

    Timer {
        id: settleTimer
        interval: 300
        onTriggered: root.settling = false
    }

    NumberAnimation { id: leftAnim; target: root; property: "actualLeft"; duration: root.slowDuration; easing.type: Easing.OutExpo }
    NumberAnimation { id: rightAnim; target: root; property: "actualRight"; duration: root.slowDuration; easing.type: Easing.OutExpo }
    NumberAnimation { id: topAnim; target: root; property: "actualTop"; duration: root.slowDuration; easing.type: Easing.OutExpo }
    NumberAnimation { id: bottomAnim; target: root; property: "actualBottom"; duration: root.slowDuration; easing.type: Easing.OutExpo }

    x: actualLeft
    y: actualTop
    width: Math.max(0, actualRight - actualLeft)
    height: Math.max(0, actualBottom - actualTop)
    visible: hasTarget || opacity > 0
    opacity: (hasTarget && placed) ? 1 : 0
    onOpacityChanged: {
        if (opacity === 0 && !hasTarget) placed = false;
    }
    Behavior on opacity { enabled: ThemeBackend.liquidGlass; NumberAnimation { duration: root.fadeDuration; easing.type: Easing.OutCubic } }

    property real externalLensFade: 0
    readonly property real stretchXScale: 1 + Math.min(root.maxMagnify, root.magnify / Math.max(1, root.width)) * root.lift + 0.08 * root.motionX - 0.035 * root.motionY
    readonly property real stretchYScale: 1 + Math.min(root.maxMagnify, root.magnify / Math.max(1, root.height)) * root.lift + 0.08 * root.motionY - 0.035 * root.motionX

    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        xScale: root.stretchXScale
        yScale: root.stretchYScale
    }

    GlassFill {
        id: glass
        anchors.fill: parent
        opacity: Math.max(0.08, 1.0 - root.externalLensFade * root.lensReveal)
        role: root.role !== "" ? root.role : (!ThemeBackend.isNeutralColor(root.tintColor) ? "accent" : "elevated")
        allowed: root.allowed
        lens: true
        lensAmount: root.lensReveal
        lensMotion: root.motion
        backdropOverride: root.backdropOverride
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        tintColor: root.tintColor
        tintAmount: root.tintAmount
        tintStrength: root.tintStrength
        shadow: root.shadow
        press: Math.min(1, Math.max(root.press, root.restPress * 0.35 + 0.45 * root.lift))
        pulse: root.pulse
    }
}
