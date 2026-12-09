import QtQuick
import QtQuick.Layouts
import "../../"
import "../"

Item {
    id: root

    property var hsv: ({ h: 0, s: 0, v: 1 })
    property string format: "hex"
    property var scaleFunc: null
    property real areaHeight: s(200)

    readonly property color color: Qt.hsva(hsv.h, hsv.s, hsv.v, 1.0)
    readonly property string formattedColor: {
        let c = root.color;
        if (root.format === "rgb") {
            return Math.round(c.r * 255) + ", " + Math.round(c.g * 255) + ", " + Math.round(c.b * 255);
        }
        if (root.format === "hsl") {
            return Math.round(root.hsv.h * 360) + ", " + Math.round(Math.max(0, c.hslSaturation) * 100) + "%, " + Math.round(c.hslLightness * 100) + "%";
        }
        return c.toString();
    }

    signal hsvEdited(var hsv)

    function s(val) {
        return root.scaleFunc ? root.scaleFunc(val) : val;
    }

    function parseColor(text) {
        let t = String(text).trim();
        if (root.format === "hex") {
            if (!/^#?([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(t)) return null;
            return Qt.color(t.charAt(0) === "#" ? t : "#" + t);
        }
        let nums = t.match(/-?\d+(\.\d+)?/g);
        if (!nums || nums.length < 3) return null;
        let a = parseFloat(nums[0]), b = parseFloat(nums[1]), c = parseFloat(nums[2]);
        let clamp = (v, max) => Math.max(0, Math.min(max, v));
        if (root.format === "rgb") {
            return Qt.rgba(clamp(a, 255) / 255, clamp(b, 255) / 255, clamp(c, 255) / 255, 1.0);
        }
        return Qt.hsla((((a % 360) + 360) % 360) / 360, clamp(b, 100) / 100, clamp(c, 100) / 100, 1.0);
    }

    function applyText(text) {
        let c = root.parseColor(text);
        if (!c) return;
        let h = c.hsvHue >= 0 ? c.hsvHue : root.hsv.h;
        root.hsvEdited({ h: h, s: c.hsvSaturation, v: c.hsvValue });
    }

    implicitWidth: s(260)
    implicitHeight: pickerCol.implicitHeight

    ColumnLayout {
        id: pickerCol
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: root.s(16)

        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(16)

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.areaHeight
                radius: ThemeBackend.borderRadius
                color: Qt.hsva(root.hsv.h, 1, 1, 1)
                clip: true

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "white" }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: "black" }
                    }
                }

                Rectangle {
                    width: root.s(14); height: root.s(14)
                    radius: width / 2
                    border.width: root.s(2); border.color: "white"
                    color: "transparent"
                    x: (root.hsv.s * parent.width) - (width / 2)
                    y: ((1.0 - root.hsv.v) * parent.height) - (height / 2)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.CrossCursor
                    preventStealing: true
                    function updateSV(mouse) {
                        let ns = Math.max(0, Math.min(1, mouse.x / width));
                        let nv = 1.0 - Math.max(0, Math.min(1, mouse.y / height));
                        root.hsvEdited({ h: root.hsv.h, s: ns, v: nv });
                    }
                    onPressed: (mouse) => updateSV(mouse)
                    onPositionChanged: (mouse) => { if (pressed) updateSV(mouse) }
                }
            }

            Rectangle {
                Layout.preferredWidth: root.s(24)
                Layout.preferredHeight: root.areaHeight
                radius: ThemeBackend.borderRadius
                clip: true
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: "#ff0000" }
                    GradientStop { position: 0.166; color: "#ffff00" }
                    GradientStop { position: 0.333; color: "#00ff00" }
                    GradientStop { position: 0.5; color: "#00ffff" }
                    GradientStop { position: 0.666; color: "#0000ff" }
                    GradientStop { position: 0.833; color: "#ff00ff" }
                    GradientStop { position: 1.0; color: "#ff0000" }
                }

                Rectangle {
                    width: parent.width; height: root.s(8)
                    radius: root.s(4)
                    border.width: 1; border.color: "black"
                    color: "white"
                    y: (root.hsv.h * parent.height) - (height / 2)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true
                    function updateH(mouse) {
                        let nh = Math.max(0, Math.min(1, mouse.y / height));
                        root.hsvEdited({ h: nh, s: root.hsv.s, v: root.hsv.v });
                    }
                    onPressed: (mouse) => updateH(mouse)
                    onPositionChanged: (mouse) => { if (pressed) updateH(mouse) }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(10)
            layoutDirection: I18n.layoutDirection

            Row {
                spacing: root.s(4)
                layoutDirection: I18n.layoutDirection

                Repeater {
                    model: [
                        { id: "hex", label: I18n.t("common.color.hex", "Hex") },
                        { id: "rgb", label: I18n.t("common.color.rgb", "RGB") },
                        { id: "hsl", label: I18n.t("common.color.hsl", "HSL") }
                    ]

                    delegate: Rectangle {
                        id: formatChip
                        required property var modelData
                        readonly property bool selected: root.format === modelData.id

                        width: formatLabel.implicitWidth + root.s(14)
                        height: root.s(28)
                        radius: ThemeBackend.borderRadius
                        color: selected ? ThemeBackend.surface1 : (formatMouse.containsMouse ? Qt.alpha(ThemeBackend.surface0, 0.6) : "transparent")
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Text {
                            id: formatLabel
                            anchors.centerIn: parent
                            text: formatChip.modelData.label
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(12)
                            font.bold: true
                            color: formatChip.selected ? ThemeBackend.text : Qt.alpha(ThemeBackend.text, 0.6)
                        }

                        MouseArea {
                            id: formatMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.format = formatChip.modelData.id
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(28)
                color: ThemeBackend.surface0
                radius: ThemeBackend.borderRadius
                border.width: Festive.decorations ? 1 : 0
                border.color: Festive.decorations ? Qt.alpha(Festive.gold, 0.35) : "transparent"

                TextInput {
                    id: valueInput
                    anchors.fill: parent
                    anchors.margins: root.s(4)
                    clip: true
                    color: ThemeBackend.text
                    text: root.formattedColor
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(13)
                    selectByMouse: true
                    verticalAlignment: TextInput.AlignVCenter
                    horizontalAlignment: TextInput.AlignHCenter
                    onEditingFinished: {
                        root.applyText(text);
                        text = Qt.binding(() => root.formattedColor);
                    }
                }
            }
        }
    }
}
