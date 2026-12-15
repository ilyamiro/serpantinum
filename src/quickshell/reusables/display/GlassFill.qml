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
    property real rim: 0.55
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
    readonly property real roleCode: {
        if (role === "well") return 3.0;
        if (isAccent) return 2.0;
        if (role === "elevated" || role === "thumb" || shadow > 0) return 1.0;
        return 0.0;
    }
    readonly property real effectiveShadow: role === "well" ? 0.0 : (shadow > 0 ? Math.min(1.0, shadow) : (role === "thumb" ? 0.90 : (role === "elevated" ? 0.45 : 0.0)))
    readonly property real pad: effectiveShadow > 0.01 ? 10 : 0

    readonly property color computedFill: {
        if (!active) return "transparent";
        if (role === "well") {
            const w = ThemeBackend.glassWell;
            const boost = interaction * (ThemeBackend.isLightTheme ? 0.035 : 0.07);
            return Qt.rgba(w.r, w.g, w.b, Math.min(0.42, w.a + boost));
        }
        if (role === "thumb") {
            const a = ThemeBackend.isLightTheme ? 0.90 : (ThemeBackend.glassTinted ? 0.82 : 0.72);
            return Qt.rgba(1, 1, 1, Math.min(0.95, a + interaction * 0.05));
        }
        if (role === "hover") {
            const base = ThemeBackend.glassPlatterHover;
            return Qt.rgba(base.r, base.g, base.b, Math.min(0.90, base.a + interaction * 0.08));
        }
        if (isAccent) {
            const cap = ThemeBackend.glassTinted ? 0.84 : 0.68;
            const a = Math.min(cap, Math.max(0.28, tintAmount * 1.24 + interaction * 0.14)) * Math.min(1, tintColor.a);
            return Qt.rgba(resolvedAccent.r, resolvedAccent.g, resolvedAccent.b, a);
        }
        const elevated = role === "elevated" || shadow > 0;
        const base = elevated ? ThemeBackend.glassPlatterElevated : ThemeBackend.glassPlatter;
        const boost = interaction * (ThemeBackend.isLightTheme ? 0.14 : 0.10);
        return Qt.rgba(base.r, base.g, base.b, Math.min(0.92, base.a + boost));
    }

    Loader {
        anchors.centerIn: parent
        width: root.width + root.pad * 2
        height: root.height + root.pad * 2
        active: root.active
        visible: active
        sourceComponent: pillShaderComp
    }

    Component {
        id: pillShaderComp

        ShaderEffect {
            anchors.fill: parent
            property vector2d itemSize: Qt.vector2d(width, height)
            property vector4d radii: Qt.vector4d(root.topLeftRadius, root.topRightRadius, root.bottomRightRadius, root.bottomLeftRadius)
            property color fillColor: root.computedFill
            property vector4d params: Qt.vector4d(root.roleCode, ThemeBackend.isLightTheme ? 1.0 : 0.0, root.interaction, root.rim)
            property vector4d opt: Qt.vector4d(root.effectiveShadow, root.pad, Math.max(4, Math.min(14, Math.min(root.width, root.height) * 0.34)), ThemeBackend.glassTinted ? 1.0 : 0.0)
            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/glass_pill.frag.qsb"
        }
    }
}
