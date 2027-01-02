import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../plugins"

DisplayMainState {
    id: displayTabRoot

    GuideScrollView {
        rootObj: displayTabRoot.rootObj
        spacing: rootObj.s(12)

        Repeater {
            model: displayTabRoot.monitorsList
            delegate: DisplayMonitorCard { tab: displayTabRoot }
        }

        PluginCards { page: "display"; tab: displayTabRoot }
    }
}
