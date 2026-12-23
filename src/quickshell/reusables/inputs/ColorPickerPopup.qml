import QtQuick
import QtQuick.Layouts
import "../../"
import "../"

GuideModal {
    id: colorPopup

    title: I18n.t("common.color.title", "Pick a color")
    preferredWidth: s(340)

    property var hsv: ({ h: 0, s: 0, v: 1 })

    signal colorSelected(string color)

    function openWith(initial) {
        let c = Qt.color(initial || ThemeBackend.mauve);
        colorPopup.hsv = { h: Math.max(0, c.hsvHue), s: c.hsvSaturation, v: c.hsvValue };
        open();
    }

    ColorPicker {
        Layout.fillWidth: true
        scaleFunc: (v) => colorPopup.s(v)
        hsv: colorPopup.hsv
        onHsvEdited: (next) => colorPopup.hsv = next
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: colorPopup.s(4)
        layoutDirection: I18n.layoutDirection
        spacing: colorPopup.s(8)

        Rectangle {
            Layout.preferredWidth: colorPopup.s(34)
            Layout.preferredHeight: colorPopup.s(34)
            radius: ThemeBackend.borderRadius
            color: Qt.hsva(colorPopup.hsv.h, colorPopup.hsv.s, colorPopup.hsv.v, 1.0)
            border.width: 1
            border.color: Qt.alpha(ThemeBackend.text, 0.12)
        }

        Item { Layout.fillWidth: true }

        ClickButton {
            implicitHeight: colorPopup.s(34)
            buttonText: I18n.t("common.cancel", "Cancel")
            accentColor: ThemeBackend.surface0
            textColor: ThemeBackend.text
            cornerRadius: ThemeBackend.borderRadius
            horizontalPadding: colorPopup.s(16)
            textFontSize: colorPopup.s(12)
            onClicked: colorPopup.close()
        }

        ClickButton {
            implicitHeight: colorPopup.s(34)
            buttonText: I18n.t("common.color.apply", "Apply")
            buttonIcon: "󰄬"
            accentColor: ThemeBackend.mauve
            textColor: ThemeBackend.crust
            cornerRadius: ThemeBackend.borderRadius
            horizontalPadding: colorPopup.s(16)
            iconFontSize: colorPopup.s(15)
            textFontSize: colorPopup.s(12)
            onClicked: {
                colorPopup.colorSelected(Qt.hsva(colorPopup.hsv.h, colorPopup.hsv.s, colorPopup.hsv.v, 1.0).toString());
                colorPopup.close();
            }
        }
    }
}
