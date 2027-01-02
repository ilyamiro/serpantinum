import QtQuick
import QtQuick.Layouts
import "../../reusables"
import "../../"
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

        SettingsSection {
            title: I18n.t("guide.sections.placement", "Size and position")

            BarPlacementSection { id: placementSection; tab: barTabRoot }
        }

        SettingsSection {
            title: I18n.t("guide.sections.style", "Style")

            BarStyleSection { tab: barTabRoot }

            BarAutohideSection { tab: barTabRoot }
        }

        SettingsSection {
            title: I18n.t("guide.sections.modules", "Modules on the bar")

            BarLayoutEditor { tab: barTabRoot }
        }

        PluginCards { page: "bar"; tab: barTabRoot }
    }
}
