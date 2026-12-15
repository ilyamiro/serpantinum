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

    readonly property bool active: ThemeBackend.liquidGlass && allowed && tintColor.a > 0.02 && visible && width > 0 && height > 0
    readonly property bool isAccent: role === "accent" || (role === "auto" && !ThemeBackend.isNeutralColor(tintColor))
    readonly property color resolvedAccent: isAccent ? ThemeBackend.glassAccentColor(tintColor) : tintColor
    readonly property real interaction: Math.max(0, Math.min(1, press + pulse * 0.45))

    readonly property color computedFill: {
        if (!active) return "transparent";
        if (role === "well") {
            const w = ThemeBackend.glassWell;
            const boost = interaction * (ThemeBackend.isLightTheme ? 0.035 : 0.07);
            return Qt.rgba(w.r, w.g, w.b, Math.min(0.40, w.a + boost));
        }
        if (role === "hover") {
            const base = ThemeBackend.glassPlatterHover;
            return Qt.rgba(base.r, base.g, base.b, Math.min(0.92, base.a + interaction * 0.08));
        }
        if (isAccent) {
            const a = Math.min(0.94, Math.max(0.24, tintAmount * 1.48 + interaction * 0.14)) * Math.min(1, tintColor.a);
            return Qt.rgba(resolvedAccent.r, resolvedAccent.g, resolvedAccent.b, a);
        }
        const elevated = role === "elevated" || shadow > 0;
        const base = elevated ? ThemeBackend.glassPlatterElevated : ThemeBackend.glassPlatter;
        const boost = interaction * (ThemeBackend.isLightTheme ? 0.14 : 0.09);
        return Qt.rgba(base.r, base.g, base.b, Math.min(0.95, base.a + boost));
    }

    readonly property color computedBorder: {
        if (!active) return "transparent";
        if (role === "well") {
            const b = ThemeBackend.glassSubtleBorder;
            return Qt.rgba(b.r, b.g, b.b, Math.min(0.22, b.a + interaction * 0.08));
        }
        if (isAccent) return Qt.rgba(1, 1, 1, (ThemeBackend.isLightTheme ? 0.28 : 0.22) * Math.min(1, tintColor.a));
        const elevated = role === "elevated" || shadow > 0;
        const h = elevated ? ThemeBackend.glassHairline : ThemeBackend.glassSubtleBorder;
        return Qt.rgba(h.r, h.g, h.b, Math.min(0.28, h.a + interaction * 0.07));
    }

    readonly property color computedTopFill: {
        if (!active) return "transparent";
        const f = computedFill;
        if (role === "well") {
            return Qt.rgba(f.r, f.g, f.b, Math.min(0.46, f.a + (ThemeBackend.isLightTheme ? 0.025 : 0.05)));
        }
        if (isAccent) {
            return Qt.rgba(Math.min(1, f.r + 0.07), Math.min(1, f.g + 0.07), Math.min(1, f.b + 0.07), Math.min(0.96, f.a + 0.04));
        }
        return Qt.rgba(f.r, f.g, f.b, Math.min(0.94, f.a + (ThemeBackend.isLightTheme ? 0.09 : 0.05)));
    }

    readonly property color computedBottomFill: {
        if (!active) return "transparent";
        const f = computedFill;
        if (role === "well") {
            return Qt.rgba(f.r, f.g, f.b, Math.max(0.03, f.a - (ThemeBackend.isLightTheme ? 0.015 : 0.04)));
        }
        if (isAccent) {
            return Qt.rgba(Math.max(0, f.r * 0.94), Math.max(0, f.g * 0.94), Math.max(0, f.b * 0.94), f.a);
        }
        return Qt.rgba(f.r, f.g, f.b, Math.max(0.03, f.a - (ThemeBackend.isLightTheme ? 0.05 : 0.02)));
    }

    Rectangle {
        id: platter
        anchors.fill: parent
        visible: root.active
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        border.width: root.rim > 0.05 ? 1 : 0
        border.color: root.computedBorder
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.computedTopFill }
            GradientStop { position: 1.0; color: root.computedBottomFill }
        }

        Rectangle {
            id: topHighlight
            readonly property real rLeft: Math.min(parent.topLeftRadius, parent.width * 0.5, parent.height * 0.5)
            readonly property real rRight: Math.min(parent.topRightRadius, parent.width * 0.5, parent.height * 0.5)
            readonly property real insetLeft: Math.max(2, rLeft > 1 ? Math.ceil(rLeft - Math.sqrt(Math.max(0, 2 * rLeft - 1))) + 1 : 2)
            readonly property real insetRight: Math.max(2, rRight > 1 ? Math.ceil(rRight - Math.sqrt(Math.max(0, 2 * rRight - 1))) + 1 : 2)
            readonly property color hiColor: ThemeBackend.glassTopHighlight
            visible: (root.shadow > 0 || root.role === "elevated" || root.isAccent) && root.height >= 14 && (parent.width - insetLeft - insetRight) > 2
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: insetLeft
            anchors.rightMargin: insetRight
            anchors.topMargin: 1
            height: 1
            opacity: root.isAccent ? 0.40 : (ThemeBackend.isLightTheme ? 0.60 : 0.46)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.16; color: topHighlight.hiColor }
                GradientStop { position: 0.84; color: topHighlight.hiColor }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }
}
