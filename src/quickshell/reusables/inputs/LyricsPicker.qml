import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../"
import "../"

QtObject {
    id: lyricsPickerRoot

    property var targetScreen: null
    property bool visible: false
    property var _window: null
    property bool _destroyed: false
    readonly property bool opened: _window !== null && _window.opened

    signal lyricsSelected(string filePath, string fileName)

    Component.onDestruction: {
        _destroyed = true;
        if (_window) {
            _window.destroy();
            _window = null;
        }
    }

    function _ensureWindow() {
        if (_destroyed) return null;
        if (!_window) {
            _window = pickerWindowComp.createObject(lyricsPickerRoot);
        }
        return _window;
    }

    function _releaseWindow() {
        Qt.callLater(function() {
            if (_destroyed) return;
            if (!lyricsPickerRoot.visible && _window && !_window.opened) {
                let w = _window;
                _window = null;
                w.destroy();
            }
        });
    }

    function openPicker(initialPath) {
        let w = _ensureWindow();
        if (!w) return;
        lyricsPickerRoot.visible = true;
        w.visible = true;
        Qt.callLater(function() {
            if (_destroyed || !w || w !== _window || !lyricsPickerRoot.visible) return;
            w.openInternal(initialPath || "");
        });
    }

    function closePicker() {
        lyricsPickerRoot.visible = false;
        if (_window) {
            _window.closeInternal();
            _releaseWindow();
        }
    }

    property Component pickerWindowComp: Component {
        PanelWindow {
            id: lyricsPickerWindow

            color: "transparent"
            visible: false

            WlrLayershell.namespace: "qs-lyrics-picker"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

            exclusionMode: ExclusionMode.Ignore
            focusable: true

            anchors.top: true
            anchors.left: true
            anchors.right: true
            anchors.bottom: true

            margins.left: 0
            margins.top: 0

            screen: lyricsPickerRoot.targetScreen || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)

            readonly property bool opened: filePicker.opened

            function openInternal(initialPath) {
                filePicker.openWithOptionalPath(initialPath);
            }

            function closeInternal() {
                filePicker.close();
                visible = false;
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.45)
                visible: filePicker.opened

                MouseArea {
                    anchors.fill: parent
                    onClicked: lyricsPickerRoot.closePicker()
                }
            }

            FilePicker {
                id: filePicker
                rootObj: lyricsPickerWindow

                preferredWidth: Scaler.s(960)
                preferredHeight: Scaler.s(640)
                previewWidth: Scaler.s(340)
                titleText: typeof I18n !== "undefined" ? I18n.t("guide.lyrics_picker.title", "Select lyrics file") : "Select lyrics file"
                nameFilters: ["*.lrc", "*.txt", "*.yrc"]
                showPreview: true

                places: [
                    { name: typeof I18n !== "undefined" ? I18n.t("guide.file_picker.places.home") : "Home", icon: "󰋜", path: "file://" + (Quickshell.env("HOME") || "") },
                    { name: typeof I18n !== "undefined" ? I18n.t("guide.file_picker.places.downloads") : "Downloads", icon: "󰇚", path: "file://" + (Quickshell.env("HOME") || "") + "/Downloads" },
                    { name: typeof I18n !== "undefined" ? I18n.t("guide.file_picker.places.music", "Music") : "Music", icon: "󰎈", path: "file://" + (Quickshell.env("HOME") || "") + "/Music" },
                    { name: typeof I18n !== "undefined" ? I18n.t("guide.file_picker.places.documents") : "Documents", icon: "󰈙", path: "file://" + (Quickshell.env("HOME") || "") + "/Documents" }
                ]

                onFileSelected: function(filePath, fileName) {
                    lyricsPickerRoot.lyricsSelected(filePath, fileName);
                    lyricsPickerWindow.visible = false;
                    lyricsPickerRoot.visible = false;
                    lyricsPickerRoot._releaseWindow();
                }

                onClosed: {
                    lyricsPickerWindow.visible = false;
                    lyricsPickerRoot.visible = false;
                    lyricsPickerRoot._releaseWindow();
                }

                previewComponent: Component {
                    Item {
                        anchors.fill: parent

                        Rectangle {
                            anchors.fill: parent
                            color: ThemeBackend.surface0
                            radius: filePicker.crMedium
                            clip: true

                            ColumnLayout {
                                anchors.centerIn: parent
                                width: parent.width - Scaler.s(32)
                                spacing: Scaler.s(16)

                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: Scaler.s(80)
                                    Layout.preferredHeight: Scaler.s(80)
                                    radius: filePicker.crLarge
                                    color: ThemeBackend.surface1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰈔"
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: Scaler.s(36)
                                        color: filePicker.selectedFilePath !== "" ? ThemeBackend.mauve : ThemeBackend.subtext0
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: Scaler.s(4)

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: {
                                            if (filePicker.selectedFileName !== "") {
                                                try {
                                                    return decodeURIComponent(filePicker.selectedFileName);
                                                } catch (e) {
                                                    return filePicker.selectedFileName;
                                                }
                                            }
                                            return typeof I18n !== "undefined" ? I18n.t("guide.lyrics_picker.no_lyrics_selected", "No lyrics selected") : "No lyrics selected";
                                        }
                                        font.family: ThemeBackend.fontFamily
                                        font.weight: Font.Bold
                                        font.pixelSize: Scaler.s(14)
                                        color: filePicker.selectedFileName !== "" ? ThemeBackend.text : ThemeBackend.subtext0
                                        elide: Text.ElideMiddle
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: filePicker.selectedFilePath !== "" ? filePicker.selectedFilePath : ""
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: Scaler.s(11)
                                        color: ThemeBackend.subtext0
                                        elide: Text.ElideMiddle
                                        visible: filePicker.selectedFilePath !== ""
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
