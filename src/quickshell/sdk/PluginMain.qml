import QtQuick

Item {
    property var plugin: null

    signal loaded()
    signal unloading()

    visible: false
}
