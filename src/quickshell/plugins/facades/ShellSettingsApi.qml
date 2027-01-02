import QtQuick
import "../../"

QtObject {
    function get(key, fallback) {
        return Config.getSetting(key, fallback);
    }

    function set(key, value) {
        Config.setSetting(key, value);
    }
}
