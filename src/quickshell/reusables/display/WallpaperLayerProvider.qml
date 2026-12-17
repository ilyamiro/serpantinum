import QtQuick
import Quickshell
import Quickshell.Io
import "../../"
import "../"

Item {
    id: provider

    property var hostScreen: null
    property bool active: true

    readonly property bool isWallpaperLayerProvider: true
    readonly property bool liquid: ThemeBackend.liquidGlass
    readonly property string screenName: hostScreen && hostScreen.name ? hostScreen.name : ""
    readonly property var engine: screenName !== "" ? (Wallpaper.engines[screenName] || null) : null
    readonly property bool transitioning: engine ? (engine.transitionProgress > 0.0 && engine.transitionProgress < 1.0) : false
    readonly property bool needsOldLayer: engine !== null && (transitioning || engine.isPreloading || engine.transitionProgress < 1.0)
    readonly property bool incomingPending: engine !== null && (engine.activeLayer === 0 ? (engine.isVideoA && !engine.snapReadyA) : (engine.isVideoB && !engine.snapReadyB))
    readonly property bool incomingWaiting: incomingPending || (layerLoader.item !== null && layerLoader.item.newLayer.loading)
    readonly property real screenWidth: hostScreen ? hostScreen.width : 1
    readonly property real screenHeight: hostScreen ? hostScreen.height : 1
    readonly property size textureSize: Qt.size(Math.max(1, Math.round(screenWidth / (liquid ? 2 : 4))), Math.max(1, Math.round(screenHeight / (liquid ? 2 : 4))))

    readonly property int incomingSlot: engine ? engine.activeLayer : 0
    readonly property bool live: active && hostScreen !== null && ThemeBackend.blurBackground && ThemeBackend.elementOpacity < 0.999

    property int revision: 0
    readonly property string snapshotDir: Caching.getCacheDir("wallpaper")
    readonly property string snapshotPath: snapshotDir + (screenName !== "" ? "/current_wallpaper_" + screenName + ".png" : "/current_wallpaper.png")
    readonly property string snapshotUrl: "file://" + snapshotPath + "?rev=" + revision

    signal textureReady()

    function layerSource(slot) {
        if (!provider.live) return "";
        if (!provider.engine) return slot === 0 ? provider.snapshotUrl : "";
        const e = provider.engine;
        if (slot === 0) {
            if (e.isVideoA) return e.snapReadyA ? "file://" + e.layerSnapshotPathA + "?rev=" + e.snapRevA : "";
            return e.pathA !== "" ? "file://" + e.pathA : "";
        }
        if (e.isVideoB) return e.snapReadyB ? "file://" + e.layerSnapshotPathB + "?rev=" + e.snapRevB : "";
        return e.pathB !== "" ? "file://" + e.pathB : "";
    }

    FileView {
        path: (provider.live && !provider.engine) ? provider.snapshotPath : ""
        watchChanges: true
        onFileChanged: provider.revision++
    }

    readonly property Item oldLayer: layerLoader.item ? layerLoader.item.oldLayer : null
    readonly property Item newLayer: layerLoader.item ? layerLoader.item.newLayer : null
    readonly property bool ready: !live || (layerLoader.item !== null && layerLoader.item.newReady)

    visible: false
    width: 0
    height: 0

    Loader {
        id: layerLoader
        active: provider.live
        onLoaded: provider.textureReady()
        sourceComponent: Component {
            Item {
                readonly property Item oldLayer: provider.incomingSlot === 0 ? slotB : slotA
                readonly property Item newLayer: provider.incomingSlot === 0 ? slotA : slotB
                readonly property bool newReady: newLayer.ready

                WallpaperSlotLayer {
                    id: slotA
                    slot: 0
                    host: provider
                    onImageStatusChanged: provider.textureReady()
                }

                WallpaperSlotLayer {
                    id: slotB
                    slot: 1
                    host: provider
                    onImageStatusChanged: provider.textureReady()
                }
            }
        }
    }
}
