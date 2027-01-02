import QtQuick
import QtQuick.Layouts
import "../../../"
import "../../../bar"
import "../../../reusables"

Rectangle {
    id: box
    required property var tab
    readonly property var rootObj: tab.rootObj

    property url source
    property Component widgetComponent: null
    property Component fallback: null
    property string variantId: ""
    property real sideHeight: 120
    property var widget: null
    property string moduleId: ""
    readonly property bool isPlugin: BarModuleRegistry.isPluginModule(moduleId)

    readonly property bool faceMissing: faceLoader.status === Loader.Error || !faceLoader.item

    function rebuildWidget() {
        if (widget) widget.destroy();
        widget = widgetComponent ? widgetComponent.createObject(box, { tab: box.tab, variantId: box.variantId }) : null;
    }

    onWidgetComponentChanged: rebuildWidget()
    onWidgetChanged: if (faceLoader.item) faceLoader.item.widget = widget
    Component.onCompleted: {
        rebuildWidget();
        loadPluginFace();
    }

    function loadPluginFace() {
        if (!isPlugin) return;
        if (onScreen) BarModuleRegistry.applyFace(faceLoader, moduleId, source, { "module": widget, "widget": widget });
        else faceLoader.source = "";
    }

    onSourceChanged: loadPluginFace()
    onOnScreenChanged: loadPluginFace()

    Layout.fillWidth: true
    implicitHeight: rootObj.s(tab.isSideBar ? sideHeight : 72)
    radius: ThemeBackend.borderRadius
    color: ThemeBackend.glassActive ? ThemeBackend.faded(ThemeBackend.base) : Qt.darker(ThemeBackend.mantle, 1.1)
    clip: true

    readonly property bool onScreen: box.tab.inView(box)

    WallpaperBlur {
        z: -1
        anchors.fill: parent
        radius: parent.radius
        standalone: true
        surfaceEnabled: !ThemeBackend.liquidGlass && box.onScreen
    }

    GlassFill {
        z: -1
        anchors.fill: parent
        radius: parent.radius
        allowed: box.onScreen
        tintColor: ThemeBackend.base
    }

    Item {
        anchors.fill: parent
        enabled: false

        Loader {
            id: faceLoader
            anchors.centerIn: parent
            width: item ? item.implicitWidth : 0
            height: item ? item.implicitHeight : 0
            scale: Math.min(1.0, Math.min((box.width - rootObj.s(16)) / Math.max(1, width), (box.height - rootObj.s(16)) / Math.max(1, height)))
            asynchronous: false
            active: box.isPlugin || box.onScreen
            Binding on source { when: !box.isPlugin; value: box.source }

            onLoaded: {
                if (item) {
                    item.width = Qt.binding(function() { return item.implicitWidth; });
                    item.height = Qt.binding(function() { return item.implicitHeight; });
                    item.widget = box.widget;
                    if (box.isPlugin && item.variant !== undefined) {
                        item.variant = Qt.binding(() => box.variantId || BarModuleRegistry.getModuleVariant(box.moduleId));
                    }
                }
            }
        }

        Loader {
            anchors.fill: parent
            active: box.fallback !== null && box.onScreen && box.faceMissing
            visible: active
            sourceComponent: box.fallback
            onLoaded: item.variantId = box.variantId
        }
    }
}
