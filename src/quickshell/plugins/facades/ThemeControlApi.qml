import QtQuick
import Quickshell
import "../../"

QtObject {
    function setPreset(name) {
        Quickshell.execDetached(["serpantinum", "set", "theme", "preset", String(name)]);
    }

    function setMatugen(enabled) {
        Quickshell.execDetached(["serpantinum", "set", "theme", "matugen", enabled ? "on" : "off"]);
    }

    function setIcons(theme) {
        IconTheme.use(theme);
    }
}
