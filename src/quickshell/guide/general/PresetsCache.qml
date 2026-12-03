pragma Singleton
import QtQuick

QtObject {
    property var presets: []
    property var systemPresets: []
    property var capturedWidgets: ({})
    property string raw: ""
}
