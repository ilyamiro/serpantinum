import QtQuick
import "../../"
import "../../widgets"
import "../../reusables/canvas/CanvasGeometry.js" as CanvasGeometry

Item {
    id: view

    property string scope: "screen"
    property var ctx: null
    property var passwordItem: null
    property real reveal: 1
    property real coreLeft: 0
    property real coreRight: 1e9
    property bool asyncFaces: false
    readonly property var passwordInput: view.passwordItem ? view.passwordItem.input : null
    readonly property var itemsModel: LockLayoutStore.modelFor(view.scope)
    readonly property bool pluginsReady: !view.ctx || view.ctx.pluginsReady !== false
    readonly property bool mediaReady: !view.ctx || view.ctx.backdropSettled !== false

    Repeater {
        model: view.itemsModel

        delegate: Item {
            id: slot

            readonly property string sType: model.itype ?? ""
            readonly property string sVariant: model.ivariant ?? ""
            readonly property string sImage: model.iimage ?? ""
            readonly property real sRotation: model.irotation ?? 0
            readonly property real sOpacity: model.iopacity ?? 1
            readonly property var sProps: model.iprops ?? ({})
            readonly property real gX: model.ix ?? 0
            readonly property real gY: model.iy ?? 0
            readonly property real gW: model.iw ?? 0
            readonly property real gH: model.ih ?? 0
            readonly property bool plugin: LockElementRegistry.isPlugin(slot.sType)
            readonly property bool sClicks: slot.plugin && slot.sProps.iclicks === true
            readonly property bool scaled: LockElementRegistry.isScaled(slot.sType)
            readonly property bool auto: slot.gW <= 0 || slot.gH <= 0
            readonly property bool rot90: Math.abs(Math.round(slot.sRotation)) % 180 !== 0
            readonly property real bw: slot.auto ? slot.refW : slot.gW
            readonly property real bh: slot.auto ? slot.refH : slot.gH
            readonly property real faceIW: faceLoader.item ? faceLoader.item.implicitWidth : 0
            readonly property real faceIH: faceLoader.item ? faceLoader.item.implicitHeight : 0
            readonly property bool inCore: slot.x + slot.width / 2 >= view.coreLeft && slot.x + slot.width / 2 <= view.coreRight
            property int focusGrabs: 0
            property real refW: 0
            property real refH: 0

            z: LockElementRegistry.providesPasswordInput(slot.sType) ? 1 : 0
            opacity: slot.inCore ? 1.0 : view.reveal

            x: slot.auto ? slot.gX - slot.bw / 2 : slot.gX
            y: slot.auto ? slot.gY - slot.bh / 2 : slot.gY
            width: slot.rot90 ? slot.bh : slot.bw
            height: slot.rot90 ? slot.bw : slot.bh

            onFaceIWChanged: slot.captureRef()
            onFaceIHChanged: slot.captureRef()

            function captureRef() {
                if (!slot.scaled || slot.faceIW <= 0 || slot.faceIH <= 0) return;
                slot.refW = slot.faceIW;
                slot.refH = slot.faceIH;
            }

            function syncCustomProps() {
                let it = faceLoader.item;
                if (!it) return;
                let vProps = LockElementRegistry.variantProps(slot.sType, slot.sVariant, slot.sProps);
                if (vProps) CanvasGeometry.applyCustomProps(it, vProps);
                CanvasGeometry.applyCustomProps(it, slot.sProps);
            }

            Connections {
                target: LockLayoutStore
                function onRevisionChanged() {
                    slot.syncCustomProps();
                }
            }

            Item {
                id: rotatable
                width: slot.bw
                height: slot.bh
                anchors.centerIn: parent
                rotation: slot.sRotation
                opacity: !slot.plugin || faceLoader.status === Loader.Ready ? 1 : 0
                Behavior on opacity { enabled: !view.asyncFaces; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                Loader {
                    id: faceLoader
                    readonly property url pluginUrl: slot.plugin && view.pluginsReady ? LockElementRegistry.faceSource(slot.sType, slot.sVariant) : ""
                    onPluginUrlChanged: loadPlugin()
                    Component.onCompleted: loadPlugin()

                    function loadPlugin() {
                        if (slot.plugin) WidgetRegistry.applyFace(faceLoader, LockElementRegistry.widgetKey(slot.sType), pluginUrl);
                    }

                    readonly property real factor: slot.scaled && slot.refH > 0 ? rotatable.height / slot.refH : 1
                    asynchronous: view.asyncFaces || slot.plugin
                    x: (rotatable.width - width * factor) / 2
                    y: (rotatable.height - height * factor) / 2
                    width: slot.scaled && slot.refW > 0 ? slot.refW : rotatable.width
                    height: slot.scaled && slot.refH > 0 ? slot.refH : rotatable.height
                    scale: factor
                    transformOrigin: Item.TopLeft
                    opacity: (item && item.surfaceOpacity !== undefined) ? 1.0 : slot.sOpacity
                    Binding on source { when: !slot.plugin; value: LockElementRegistry.faceSource(slot.sType, slot.sVariant) }
                    enabled: slot.focusGrabs < 10

                    onActiveFocusChanged: {
                        if (!activeFocus || !slot.plugin || !view.ctx) return;
                        slot.focusGrabs++;
                        focus = false;
                        view.ctx.restoreFocus();
                    }

                    onLoaded: {
                        if (!item) return;
                        if (LockElementRegistry.isWidget(slot.sType)) {
                            if (item.imagePath !== undefined) item.imagePath = Qt.binding(() => view.mediaReady ? slot.sImage : "");
                            if (item.surfaceOpacity !== undefined) item.surfaceOpacity = Qt.binding(() => slot.sOpacity);
                            if (slot.plugin) {
                                if (item.lockScreen !== undefined) item.lockScreen = true;
                                if (item.widgetId !== undefined) item.widgetId = Qt.binding(() => slot.sProps.iwidget || model.iid);
                                if (item.variant !== undefined) item.variant = Qt.binding(() => slot.sVariant);
                                if (item.previewMode !== undefined) item.previewMode = view.asyncFaces;
                            }
                        } else {
                            if (item.variant !== undefined) item.variant = Qt.binding(() => slot.sVariant);
                            if (item.ctx !== undefined) item.ctx = Qt.binding(() => view.ctx);
                            if (LockElementRegistry.providesPasswordInput(slot.sType)) view.passwordItem = item;
                        }
                        slot.syncCustomProps();
                        slot.captureRef();
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    visible: slot.plugin && faceLoader.status === Loader.Ready
                    acceptedButtons: Qt.AllButtons
                    hoverEnabled: !slot.sClicks
                    preventStealing: true
                    onPressed: mouse => {
                        slot.focusGrabs = 0;
                        mouse.accepted = !slot.sClicks;
                    }
                    onClicked: view.ctx.backgroundClicked()
                    onWheel: wheel => wheel.accepted = !slot.sClicks
                }
            }
        }
    }
}
