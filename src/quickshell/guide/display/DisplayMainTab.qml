import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

DisplayMainState {
    id: displayTabRoot

    GuideScrollView {
        rootObj: displayTabRoot.rootObj
        rightPadding: displayTabRoot.rootObj.s(12)
        spacing: rootObj.s(12)

        onContentHeightChanged: {
            if (displayTabRoot.pendingScrollY >= 0 && displayTabRoot.pendingFlickable) {
                contentY = Math.min(displayTabRoot.pendingScrollY, Math.max(0, contentHeight - height));
            }
        }

        SettingsBlob {
            DisplayArrangementSection { tab: displayTabRoot }
        }

        Repeater {
            model: displayTabRoot.sortedMonitors
            delegate: DisplayMonitorCard { tab: displayTabRoot }
        }
    }
}
