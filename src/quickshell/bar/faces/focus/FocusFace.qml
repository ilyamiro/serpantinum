import QtQuick
import Quickshell
import "../../../reusables"
import "../../../"
import "../../"

BarFaceBase {
    id: root

    readonly property bool isSolid: module ? module.isSolid : false
    readonly property bool distinctPills: module ? module.distinctPills : false
    readonly property color moduleAccent: themeAccent("focus")

    readonly property string focusStyle: {
        let dummy = configRevision;
        if (module && module.variant) return module.variant;
        return String(readSetting("focusStyle", "", "default"));
    }

    SubscriptionGate {
        target: CurrentFocus
        wanted: !root.isPreview && root.moduleActive
    }

    readonly property string displayText: isPreview ? "Serpantinum" : CurrentFocus.displayText
    readonly property string appClass: isPreview ? "serpantinum" : CurrentFocus.appClass
    readonly property bool isFocused: isPreview ? true : CurrentFocus.isFocused
    readonly property bool isFaceVisible: isFocused

    readonly property real maxLength: s(300)
    readonly property real defaultCross: s(36)

    property real targetLength: (moduleActive && isFocused && faceLoader.item)
        ? Math.min(maxLength, isVertical ? faceLoader.item.implicitHeight : faceLoader.item.implicitWidth)
        : 0

    function syncImplicitSize() {
        let cross = isPreview
            ? defaultCross
            : (module ? module.thickness : (parent ? (isVertical ? parent.width : parent.height) : defaultCross));
        implicitWidth = isVertical ? cross : targetLength;
        implicitHeight = isVertical ? targetLength : cross;
    }

    onTargetLengthChanged: syncImplicitSize()
    onIsVerticalChanged: syncImplicitSize()
    onModuleChanged: syncImplicitSize()
    onParentChanged: syncImplicitSize()
    onIsPreviewChanged: syncImplicitSize()

    Connections {
        target: root.module
        function onThicknessChanged() {
            root.syncImplicitSize();
        }
    }

    Component.onCompleted: Qt.callLater(root.syncImplicitSize)

    function faceSourceFor(style) {
        if (style === "prism") return Qt.resolvedUrl("PrismFace.qml");
        return Qt.resolvedUrl("DefaultFace.qml");
    }

    Loader {
        id: faceLoader
        anchors.fill: parent
        source: root.faceSourceFor(root.focusStyle)
        onLoaded: {
            if (item) item.widget = root;
        }
    }

    Binding {
        target: faceLoader.item
        property: "widget"
        value: root
    }
}
