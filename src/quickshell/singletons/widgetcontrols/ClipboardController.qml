pragma Singleton
import QtQuick
import "../../"

ScreenToggleController {
    id: root

    property int revision: 0

    JsonStreamProcess {
        active: true
        command: ["serpantinum-core", "watch", "clipboard"]
        onMessage: root.revision++
    }
}
