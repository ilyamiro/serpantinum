import QtQuick
import Quickshell
import "../../"
import "../"

FilePicker {
    id: imagePickerRoot

    preferredWidth: Scaler.s(1180)
    previewWidth: Scaler.s(440)
    titleText: videoOnly
        ? (typeof I18n !== "undefined" ? I18n.t("guide.file_picker.video_title", "Choose video") : "Choose video")
        : (typeof I18n !== "undefined" ? I18n.t("guide.file_picker.title") : "Choose image")
    fileIcon: videoOnly ? "󰕧" : "󰋩"
    property bool allowVideo: false
    property bool videoOnly: false
    property var imageFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.svg", "*.gif"]
    readonly property var videoFilters: ["*.mp4", "*.mkv", "*.webm", "*.mov"]
    nameFilters: videoOnly ? videoFilters : (allowVideo ? imageFilters.concat(videoFilters) : imageFilters)
    showPreview: true

    extraPlaces: videoOnly ? [
        { name: typeof I18n !== "undefined" ? I18n.t("guide.file_picker.places.videos", "Videos") : "Videos", icon: "󰕧", path: "file://" + Caching.xdgVideosDir }
    ] : [
        { name: typeof I18n !== "undefined" ? I18n.t("guide.file_picker.places.pictures", "Pictures") : "Pictures", icon: "󰋩", path: "file://" + Caching.xdgPicturesDir }
    ]

    property bool showCircleMask: false
    readonly property bool selectedIsVideo: /\.(mp4|mkv|mov|webm)$/i.test(selectedFilePath)
    signal imageSelected(string filePath, string fileName)

    onFileSelected: function(filePath, fileName) {
        imagePickerRoot.imageSelected(filePath, fileName);
    }

    function openPicker(initialPath, circleMask) {
        if (circleMask !== undefined) {
            showCircleMask = Boolean(circleMask);
        }
        openWithOptionalPath(initialPath);
    }

    previewComponent: Component {
        Item {
            anchors.fill: parent

            Rectangle {
                property real side: Math.min(parent.width, parent.height)
                width: side
                height: side
                anchors.centerIn: parent
                color: ThemeBackend.surface0
                radius: imagePickerRoot.showCircleMask ? (side / 2) : imagePickerRoot.crMedium
                clip: true

                BoundedImage {
                    anchors.fill: parent
                    visible: !imagePickerRoot.selectedIsVideo
                    source: imagePickerRoot.selectedFilePath !== "" && !imagePickerRoot.selectedIsVideo ? "file://" + imagePickerRoot.selectedFilePath : ""
                    fillMode: imagePickerRoot.showCircleMask ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                    allowAnimation: true
                    playing: true
                }

                Loader {
                    anchors.fill: parent
                    active: imagePickerRoot.opened && imagePickerRoot.selectedIsVideo
                    source: "ImagePickerVideo.qml"
                    onLoaded: item.picker = imagePickerRoot
                }

                Canvas {
                    anchors.fill: parent
                    visible: imagePickerRoot.showCircleMask
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.reset();
                        if (width <= 0 || height <= 0) return;
                        ctx.fillStyle = Qt.alpha(ThemeBackend.crust, 0.7);
                        ctx.fillRect(0, 0, width, height);
                        ctx.globalCompositeOperation = "destination-out";
                        ctx.beginPath();
                        ctx.arc(width / 2, height / 2, width / 2, 0, 2 * Math.PI);
                        ctx.fill();
                    }
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                }
            }
        }
    }
}
