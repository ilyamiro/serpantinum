import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../"
import "../../"
import "../../reusables"
import "../../reusables/guide"

GuideTab {
    id: communityTabRoot
    wide: true

    property bool skipConfirm: false
    readonly property string skipConfirmPath: Caching.stateDir + "/guide/skip_preset_confirm"

    FileView {
        path: communityTabRoot.skipConfirmPath
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: communityTabRoot.skipConfirm = text().trim() === "1"
    }

    function requestApply(preset) {
        if (skipConfirm) {
            CommunityPresets.apply(preset);
        } else {
            confirmPopupLoader.active = true;
            if (confirmPopupLoader.item) confirmPopupLoader.item.openFor(preset);
        }
    }

    onVisibleChanged: {
        if (!visible && confirmPopupLoader.item) confirmPopupLoader.item.close();
    }

    Loader {
        id: confirmPopupLoader
        active: false
        sourceComponent: ApplyPresetConfirmPopup {
            rootObj: communityTabRoot.rootObj
            onConfirmed: function(preset, dontShowAgain) {
                if (dontShowAgain) {
                    communityTabRoot.skipConfirm = true;
                    Quickshell.execDetached(["bash", "-c", "mkdir -p \"$(dirname \"$1\")\" && printf '1\\n' > \"$1\"", "_", communityTabRoot.skipConfirmPath]);
                }
                CommunityPresets.apply(preset);
            }
            onClosed: Qt.callLater(function() {
                if (!opened) confirmPopupLoader.active = false;
            })
        }
    }

    GuideScrollView {
        rootObj: communityTabRoot.rootObj

        CommunityPresetsView {
            tab: communityTabRoot
        }
    }
}
