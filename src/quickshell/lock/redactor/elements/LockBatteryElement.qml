import QtQuick
import "../../../"
import "../../../widgets/faces/christmas"

Item {
    id: el

    property string variant: "button"
    property var ctx: null

    readonly property bool isText: el.variant === "text"
    readonly property bool isChristmasVariant: el.variant === "christmas"
    readonly property bool showFestiveDecor: Festive.decorations && !el.isChristmasVariant
    readonly property bool christmasRunning: el.showFestiveDecor && el.visible
    readonly property Item targetPill: (!el.isText && faceLoader.item)
        ? (faceLoader.item.batPill ? faceLoader.item.batPill : (faceLoader.item.pillLoader ? faceLoader.item.pillLoader.item : null))
        : null
    readonly property real capOffset: (el.variant === "minimal" && faceLoader.item && !faceLoader.item.isDesktop) ? -Scaler.s(2.5) : 0
    readonly property real decorW: el.isText ? el.width : (el.targetPill ? Math.max(el.targetPill.width, el.targetPill.implicitWidth) : el.width)
    readonly property real decorH: el.isText ? el.height : (el.targetPill ? Math.max(el.targetPill.height, el.targetPill.implicitHeight) : el.height)
    readonly property real decorRadius: el.variant === "button" ? ThemeBackend.borderRadius : Math.max(0, ThemeBackend.borderRadius - Scaler.s(2))

    visible: !el.ctx || !el.ctx.root.isDesktop
    implicitWidth: faceLoader.item ? faceLoader.item.implicitWidth : 0
    implicitHeight: faceLoader.item ? faceLoader.item.implicitHeight : 0

    QtObject {
        id: host

        property string batStyle: el.variant
        property bool batShowPercent: true
        property bool batShowIcon: true
        property bool isCompact: false
        property bool lockLook: true
        property bool isPreview: false
        property bool skipIntroAnim: !!(el.ctx && el.ctx.skipIntroAnim)
        property bool moduleActive: true
        property string orientation: "horizontal"
        property real thickness: Math.round(Scaler.s(34))
        property var barWindow: null
    }

    Loader {
        active: el.showFestiveDecor && !el.isText && el.decorW > 0 && el.decorH > 0
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: el.capOffset
        width: el.decorW
        height: el.decorH
        z: -1
        sourceComponent: WidgetControlGlow {
            glowColor: Festive.gold
            activeGlow: false
            running: el.christmasRunning
            baseOpacity: 0.34
            spreadX: 12
            spreadY: 10
        }
    }

    Loader {
        id: faceLoader
        anchors.centerIn: parent
        source: Qt.resolvedUrl("../../../bar/faces/bat/BatFace.qml")
        onLoaded: item.module = host
    }

    Loader {
        active: el.showFestiveDecor && el.decorW > 0 && el.decorH > 0
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: el.capOffset
        width: el.decorW
        height: el.decorH
        z: 10
        sourceComponent: LockPillChristmasDecor {
            plain: el.isText
            cornerRadius: el.decorRadius
            cornerAccent: el.variant === "button" ? "bow" : "star"
            accentOnStart: false
            accentColor: Festive.red
            running: el.christmasRunning
            seed: 907
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
    }
}
