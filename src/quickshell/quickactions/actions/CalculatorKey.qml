import QtQuick
import QtQuick.Layouts
import "../../reusables"
import "../../"
import ".."
import "../../widgets/faces/christmas"

ClickButton {
    id: key

    property string kind: "normal"
    property bool active: false
    property bool alt: false
    property int keyMargin: 3
    property int columnSpan: 1
    property real cellWidth: 0
    property real cellHeight: 0
    property bool christmasRunning: false

    Layout.fillWidth: false
    Layout.fillHeight: false
    Layout.preferredWidth: Math.max(0, key.cellWidth * key.columnSpan - key.keyMargin * 2)
    Layout.preferredHeight: Math.max(0, key.cellHeight - key.keyMargin * 2)
    Layout.columnSpan: key.columnSpan
    Layout.margins: key.keyMargin

    horizontalPadding: 4
    bgOpacity: ThemeBackend.elementOpacity
    action_highlight: key.active
    glassFlat: ThemeBackend.liquidGlass

    readonly property bool isGlassAccentKey: key.kind === "primary"
        || (key.kind === "operator" && key.buttonText !== "( )" && key.buttonText !== "()" && key.buttonText !== "%")

    Rectangle {
        z: -1
        anchors.fill: parent
        visible: ThemeBackend.liquidGlass
        radius: Math.min(width, height) / 2
        color: {
            if (Festive.decorations) {
                if (key.kind === "primary") return ThemeBackend.glassAccent(Festive.red, 0.88);
                if (key.isGlassAccentKey) return ThemeBackend.glassAccent(Festive.green, 0.78);
                return Qt.alpha(ThemeBackend.text, ThemeBackend.isLightTheme ? 0.08 : 0.11);
            }
            if (key.isGlassAccentKey) {
                return ThemeBackend.glassAccent(ThemeBackend.blue, key.kind === "primary" ? 0.90 : 0.76);
            }
            if (key.kind === "danger" || key.kind === "operator") return Qt.alpha(ThemeBackend.text, ThemeBackend.isLightTheme ? 0.15 : 0.19);
            if (key.alt) return Qt.alpha(ThemeBackend.blue, 0.24);
            return Qt.alpha(ThemeBackend.text, ThemeBackend.isLightTheme ? 0.08 : 0.11);
        }
        border.width: key.isGlassAccentKey ? 0 : 1
        border.color: ThemeBackend.glassSubtleBorder
    }

    accentColor: {
        if (Festive.decorations) {
            if (key.kind === "primary") return Festive.red;
            if (key.alt) return Qt.tint(ThemeBackend.surface0, Qt.alpha(Festive.gold, 0.28));
            if (key.kind === "operator") return Qt.tint(ThemeBackend.surface1, Qt.alpha(Festive.green, 0.24));
            if (key.kind === "danger") return Qt.tint(ThemeBackend.surface0, Qt.alpha(Festive.red, 0.2));
            return Qt.tint(ThemeBackend.surface0, Qt.alpha(Festive.green, 0.1));
        }
        if (key.kind === "primary") return ThemeBackend.blue;
        if (key.alt) return Qt.tint(ThemeBackend.surface0, Qt.alpha(ThemeBackend.blue, 0.24));
        return key.kind === "operator" ? ThemeBackend.surface1 : ThemeBackend.surface0;
    }
    textColor: {
        if (Festive.decorations) {
            if (key.kind === "primary") return Festive.cream;
            if (key.kind === "operator" || key.active) return Festive.gold;
            if (key.kind === "danger") return Festive.red;
            return ThemeBackend.text;
        }
        if (ThemeBackend.liquidGlass && key.isGlassAccentKey) {
            return ThemeBackend.glassContrastText(ThemeBackend.blue);
        }
        if (ThemeBackend.liquidGlass && key.kind === "operator") {
            return ThemeBackend.text;
        }
        if (key.kind === "primary") return ThemeBackend.mantle;
        if (key.kind === "operator" || key.active) return ThemeBackend.blue;
        if (key.kind === "danger") return ThemeBackend.red;
        return ThemeBackend.text;
    }

    Loader {
        anchors.centerIn: parent
        z: -1
        active: Festive.decorations && key.kind === "primary"
        sourceComponent: Component {
            FloatingControlGlow {
                readonly property real cu: Math.max(0.5, key.height / 32)
                targetWidth: key.width
                targetHeight: key.height
                padX: 22 * cu
                padY: 16 * cu
                tintColor: key.isHoveredOrHighlighted ? Festive.gold : Festive.red
                active: true
                running: key.christmasRunning
                peakAlpha: 0.42
                midAlpha: 0.18
            }
        }
    }

    Loader {
        anchors.fill: parent
        z: 3
        active: Festive.decorations && key.kind === "primary"
        sourceComponent: Component {
            WidgetControlOver {
                detailKind: "star"
                accentColor: Festive.red
                running: key.christmasRunning
                seed: 6181
            }
        }
    }
}
