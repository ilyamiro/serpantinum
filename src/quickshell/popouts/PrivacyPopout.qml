import QtQuick
import Quickshell
import Quickshell.Wayland
import "../reusables"
import "../"

PanelWindow {
    id: privacyPopout

    screen: PrivacyMenuController.screen

    WlrLayershell.namespace: "privacymenu"
    WlrLayershell.layer: WlrLayer.Overlay
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    mask: Region {
        item: (privacyPopout.isVisible || menuContainer.animProgress > 0.001) ? menuContainer : null
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function s(val) { return Scaler.s(val); }

    property bool isVisible: PrivacyMenuController.isVisible
    property real targetX: PrivacyMenuController.targetX
    property real targetY: PrivacyMenuController.targetY
    property bool alignRight: PrivacyMenuController.alignRight
    property bool alignBottom: PrivacyMenuController.alignBottom
    property bool isSideBar: PrivacyMenuController.isSideBar

    property bool snapPlacement: false
    readonly property string placementKey: (PrivacyMenuController.screen ? PrivacyMenuController.screen.name : "") + "|" + alignRight + "|" + alignBottom + "|" + isSideBar
    function releaseSnap() { snapPlacement = false; }
    onPlacementKeyChanged: {
        snapPlacement = true;
        Qt.callLater(releaseSnap);
    }

    readonly property bool glidePlacement: isVisible && menuContainer.animProgress > 0.5 && !snapPlacement

    Behavior on targetX {
        enabled: privacyPopout.glidePlacement
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    Behavior on targetY {
        enabled: privacyPopout.glidePlacement
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    Connections {
        target: Config
        function onSettingsLoaded() { PrivacyMenuController.hide(); }
    }

    readonly property string barStyle: SurfaceRegistry.barStyle

    onBarStyleChanged: {
        if (mountedReady) PrivacyMenuController.hide();
    }

    readonly property bool isFill: SurfaceRegistry.isFillBar
    readonly property bool isSolid: SurfaceRegistry.isSolidBar || SurfaceRegistry.isFillBar
    readonly property real barHeight: s(SurfaceRegistry.barRawHeight)

    property real cornerRadius: {
        let raw = ThemeBackend.borderRadius;
        let threshold = s(32);
        let maxLimit = s(44);
        if (raw <= threshold) {
            return Math.max(0, raw);
        }
        let excess = raw - threshold;
        let range = maxLimit - threshold;
        return threshold + range * (1.0 - Math.exp(-excess / range));
    }

    property real menuMargin: isSolid ? 0 : s(20)

    readonly property bool hasBarSpan: PrivacyMenuController.barSpanEnd > PrivacyMenuController.barSpanStart
    readonly property real spanStart: hasBarSpan ? PrivacyMenuController.barSpanStart : 0
    readonly property real spanEnd: hasBarSpan ? PrivacyMenuController.barSpanEnd : (isSideBar ? height : width)

    function fitToBar(pos, len, lo, hi) {
        let extent = hi + len + lo;
        return SurfaceRegistry.fitToBar(pos, len, hasBarSpan ? spanStart : 0, hasBarSpan ? spanEnd : 0, extent, lo, barEndRadius, cornerRadius, isSolid);
    }

    property bool mountedReady: false
    Component.onCompleted: Qt.callLater(function() { privacyPopout.mountedReady = true; })

    SpringProgress {
        id: reveal
        open: privacyPopout.mountedReady && privacyPopout.isVisible
        openDuration: 520
        closeDuration: 150
    }

    visible: reveal.active

    readonly property var apps: PrivacyMenuController.activeItemId === "camera" ? Privacy.cameraApps : Privacy.microphoneApps
    property var shownApps: []

    onAppsChanged: {
        if (apps.length > 0) shownApps = apps;
        else PrivacyMenuController.hide();
    }

    property real itemHeight: s(32)
    property real menuWidth: appList.implicitWidth + s(16)
    property real menuHeight: appList.implicitHeight + s(16)

    Behavior on menuWidth {
        enabled: privacyPopout.glidePlacement
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    Behavior on menuHeight {
        enabled: privacyPopout.glidePlacement
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    property real clampedX: {
        let w = menuWidth;
        let x = 0;
        if (isSideBar) {
            if (alignRight) {
                let barEdge = (targetX > privacyPopout.width / 2) ? targetX : (privacyPopout.width - barHeight);
                x = isSolid ? (privacyPopout.width - barHeight - w) : (barEdge - w - menuMargin);
            } else {
                let barEdge = (targetX > 0 && targetX < privacyPopout.width / 2) ? targetX : barHeight;
                x = isSolid ? barHeight : (barEdge + menuMargin);
            }
        } else {
            x = targetX - (w / 2);
        }
        let edgeBound = (isSolid && !isSideBar) ? (cornerRadius + s(4)) : s(8);
        x = Math.max(edgeBound, Math.min(privacyPopout.width - w - edgeBound, x));
        if (!isSideBar) x = fitToBar(x, w, edgeBound, privacyPopout.width - w - edgeBound);
        return Math.round(x);
    }

    property real clampedY: {
        let h = menuHeight;
        let y = 0;
        if (isSideBar) {
            y = targetY - (h / 2);
        } else {
            if (alignBottom) {
                let barEdge = (targetY > privacyPopout.height / 2) ? targetY : (privacyPopout.height - barHeight);
                y = isSolid ? (privacyPopout.height - barHeight - h) : (barEdge - h - menuMargin);
            } else {
                let barEdge = (targetY > 0 && targetY < privacyPopout.height / 2) ? targetY : barHeight;
                y = isSolid ? barHeight : (barEdge + menuMargin);
            }
        }
        let edgeBound = (isSolid && isSideBar) ? (cornerRadius + s(4)) : s(8);
        y = Math.max(edgeBound, Math.min(privacyPopout.height - h - edgeBound, y));
        if (isSideBar) y = fitToBar(y, h, edgeBound, privacyPopout.height - h - edgeBound);
        return Math.round(y);
    }

    readonly property real barEndRadius: Math.min(isFill ? s(12) : ThemeBackend.borderRadius, barHeight / 2)

    readonly property bool startOnBar: (isSideBar ? clampedY : clampedX) >= spanStart + barEndRadius - 1
    readonly property bool endOnBar: (isSideBar ? clampedY + menuHeight : clampedX + menuWidth) <= spanEnd - barEndRadius + 1

    AttachedSurface {
        rects: menuContainer.animProgress > 0.001 ? [SurfaceRegistry.itemSurfaceRect(menuContainer, menuBox)] : []
        visible: rects.length > 0
        opacity: menuContainer.opacity
        kind: "privacymenu"
        attachTo: privacyPopout.isSolid ? ["bar"] : []
        publishShape: privacyPopout.isSolid
        filletRadius: privacyPopout.cornerRadius
    }

    Item {
        id: menuContainer

        readonly property real animProgress: reveal.value

        x: {
            if (privacyPopout.isSolid) {
                if (privacyPopout.isSideBar) {
                    if (privacyPopout.alignRight) {
                        return privacyPopout.clampedX + (privacyPopout.menuWidth - width);
                    }
                    return privacyPopout.clampedX;
                }
                return privacyPopout.clampedX;
            }
            let slideOffset = privacyPopout.s(16) * (1.0 - animProgress);
            if (privacyPopout.isSideBar) {
                return privacyPopout.alignRight ? (privacyPopout.clampedX + slideOffset) : (privacyPopout.clampedX - slideOffset);
            }
            return privacyPopout.clampedX;
        }

        y: {
            if (privacyPopout.isSolid) {
                if (!privacyPopout.isSideBar) {
                    if (privacyPopout.alignBottom) {
                        return privacyPopout.clampedY + (privacyPopout.menuHeight - height);
                    }
                    return privacyPopout.clampedY;
                }
                return privacyPopout.clampedY;
            }
            let slideOffset = privacyPopout.s(16) * (1.0 - animProgress);
            if (!privacyPopout.isSideBar) {
                return privacyPopout.alignBottom ? (privacyPopout.clampedY + slideOffset) : (privacyPopout.clampedY - slideOffset);
            }
            return privacyPopout.clampedY;
        }

        width: {
            if (privacyPopout.isSolid && privacyPopout.isSideBar) {
                return privacyPopout.menuWidth * animProgress;
            }
            return privacyPopout.menuWidth;
        }

        height: {
            if (privacyPopout.isSolid && !privacyPopout.isSideBar) {
                return privacyPopout.menuHeight * animProgress;
            }
            return privacyPopout.menuHeight;
        }

        opacity: privacyPopout.isSolid ? ((privacyPopout.isVisible || animProgress > 0.001) ? 1.0 : 0.0) : Math.max(0.0, Math.min(1.0, animProgress * 1.5))
        scale: !privacyPopout.isSolid ? (0.92 + (0.08 * animProgress)) : 1.0

        transformOrigin: {
            if (privacyPopout.isSideBar) {
                return privacyPopout.alignRight ? Item.Right : Item.Left;
            }
            return privacyPopout.alignBottom ? Item.Bottom : Item.Top;
        }

        Rectangle {
            id: menuBox
            anchors.fill: parent
            color: "transparent"
            radius: privacyPopout.cornerRadius
            readonly property bool flatCorners: privacyPopout.isSolid
            topLeftRadius: (flatCorners && privacyPopout.startOnBar && (privacyPopout.isSideBar ? !privacyPopout.alignRight : !privacyPopout.alignBottom)) ? 0 : privacyPopout.cornerRadius
            topRightRadius: (flatCorners && (privacyPopout.isSideBar ? privacyPopout.startOnBar && privacyPopout.alignRight : privacyPopout.endOnBar && !privacyPopout.alignBottom)) ? 0 : privacyPopout.cornerRadius
            bottomLeftRadius: (flatCorners && (privacyPopout.isSideBar ? privacyPopout.endOnBar && !privacyPopout.alignRight : privacyPopout.startOnBar && privacyPopout.alignBottom)) ? 0 : privacyPopout.cornerRadius
            bottomRightRadius: (flatCorners && privacyPopout.endOnBar && (privacyPopout.isSideBar ? privacyPopout.alignRight : privacyPopout.alignBottom)) ? 0 : privacyPopout.cornerRadius
            clip: true

            HoverHandler {
                id: menuHoverHandler
                onHoveredChanged: {
                    PrivacyMenuController.menuHovered = hovered;
                    if (hovered) {
                        PrivacyMenuController.cancelHide();
                    } else {
                        PrivacyMenuController.requestHide();
                    }
                }
            }

            Column {
                id: appList
                x: privacyPopout.s(8)
                y: privacyPopout.s(8)

                Repeater {
                    model: privacyPopout.shownApps

                    delegate: Row {
                        required property var modelData
                        height: privacyPopout.itemHeight
                        leftPadding: privacyPopout.s(8)
                        rightPadding: privacyPopout.s(8)
                        spacing: privacyPopout.s(8)

                        Image {
                            id: appIcon
                            anchors.verticalCenter: parent.verticalCenter
                            width: privacyPopout.s(16)
                            height: privacyPopout.s(16)
                            source: modelData.icon
                            sourceSize: Qt.size(width, height)
                            fillMode: Image.PreserveAspectFit
                            visible: modelData.icon !== "" && !AppMatcher.iconMissing(appIcon)
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, privacyPopout.s(200))
                            text: modelData.name
                            textFormat: Text.PlainText
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: privacyPopout.s(13)
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
