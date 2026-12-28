import QtQuick
import QtQuick.Layouts
import "../../reusables"
import "general"
import "../plugins"

BarGeneralState {
    id: barTabRoot

    onVisibleChanged: {
        if (visible) {
            loadModuleModels();
            placementSection.barMonitorSelector.reloadMonitors();
        } else {
            clearPendingGroup();
            if (placementSection.barPosDropdown.isOpen) placementSection.barPosDropdown.closePopup();
        }
    }

    GuideScrollView {
        rootObj: barTabRoot.rootObj
        backgroundClickable: true
        onMovementStarted: barTabRoot.clearPendingGroup()
        onBackgroundClicked: barTabRoot.clearPendingGroup()

        BarPlacementSection { id: placementSection; tab: barTabRoot }

        BarStyleSection { tab: barTabRoot }

        BarAutohideSection { tab: barTabRoot }

        BarLayoutEditor { tab: barTabRoot }

        PluginCards { page: "bar"; tab: barTabRoot }
    }
}
