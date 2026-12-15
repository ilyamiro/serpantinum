import QtQuick
import "../../"

Item {
    id: root

    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property string role: "auto"
    property color tintColor: ThemeBackend.base
    property real tintAmount: 0.35
    property real frost: 0
    property real rim: 0.45
    property real saturation: 1.0
    property real thickness: -1
    property real tintStrength: 0.5
    property real shadow: 0
    property real press: 0
    property real pulse: 0

    property bool allowed: true
    property bool forceClear: false
    property bool forceOpaque: false
    property bool followBackdropHover: true
    property Item backdropOverride: null

    readonly property bool active: ThemeBackend.liquidGlass && allowed && tintColor.a > 0.02 && visible && width > 0 && height > 0
    readonly property bool isAccent: role === "accent" || (role === "auto" && !ThemeBackend.isNeutralColor(tintColor))
    readonly property real interaction: Math.max(0, Math.min(1, press + pulse * 0.45))

    readonly property color computedFill: {
        if (!active) return "transparent";
        if (role === "well") return ThemeBackend.glassWell;
        if (role === "hover") {
            const base = ThemeBackend.glassPlatterHover;
            return Qt.rgba(base.r, base.g, base.b, Math.min(0.92, base.a + interaction * 0.08));
        }
        if (isAccent) {
            const a = Math.min(0.94, Math.max(0.58, tintAmount * 1.45 + interaction * 0.14));
            return Qt.rgba(tintColor.r, tintColor.g, tintColor.b, a);
        }
        const elevated = role === "elevated" || shadow > 0;
        const base = elevated ? ThemeBackend.glassPlatterElevated : ThemeBackend.glassPlatter;
        const boost = interaction * (ThemeBackend.isLightTheme ? 0.24 : 0.11);
        return Qt.rgba(base.r, base.g, base.b, Math.min(0.90, base.a + boost));
    }

    readonly property color computedBorder: {
        if (!active) return "transparent";
        if (role === "well") return ThemeBackend.glassHairline;
        if (isAccent) return Qt.rgba(1, 1, 1, ThemeBackend.isLightTheme ? 0.30 : 0.22);
        const h = ThemeBackend.glassHairline;
        return Qt.rgba(h.r, h.g, h.b, Math.min(0.36, h.a + interaction * 0.08));
    }

    Rectangle {
        id: platter
        anchors.fill: parent
        visible: root.active
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        color: root.computedFill
        border.width: root.rim > 0.05 ? 1 : 0
        border.color: root.computedBorder
        clip: true

        Rectangle {
            visible: (root.shadow > 0 || root.role === "elevated" || root.isAccent) && root.height >= 14
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Math.max(2, Math.min(parent.topLeftRadius * 0.5, parent.width * 0.15))
            anchors.rightMargin: Math.max(2, Math.min(parent.topRightRadius * 0.5, parent.width * 0.15))
            anchors.topMargin: 1
            height: 1
            color: ThemeBackend.glassTopHighlight
            opacity: root.isAccent ? 0.35 : (ThemeBackend.isLightTheme ? 0.55 : 0.42)
        }
    }
}
