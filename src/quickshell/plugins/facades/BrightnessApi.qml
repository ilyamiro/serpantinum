import QtQuick
import "../../"

QtObject {
    readonly property bool available: Brightness.initialized && Brightness.available
    readonly property int value: Brightness.value

    function set(percent) {
        let target = parseFloat(percent);
        if (isFinite(target)) Brightness.set(target);
    }
}
