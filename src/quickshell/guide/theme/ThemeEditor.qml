import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import "../../"
import "../../reusables"

GuideModal {
    id: themeEditorPopup

    title: themeEditorPopup.editingThemeName === ""
        ? I18n.t("guide.theme_editor.title", "Create custom theme")
        : I18n.t("guide.theme_editor.edit_title", "Edit custom theme")
    showHeader: false
    preferredWidth: s(680)
    padding: 0
    cornerRadius: ThemeBackend.clampedBorderRadius
    contentSpacing: 0

    background: Rectangle {
        radius: themeEditorPopup.cornerRadius
        color: ThemeBackend.base
    }

    property real tileWidth: 0
    property string editingThemeName: ""
    property var currentColors: ({})
    property real reveal: 0.0

    readonly property var accentKeys: [
        "rosewater", "flamingo", "pink", "mauve", "red", "maroon", "peach",
        "yellow", "green", "teal", "sky", "sapphire", "blue", "lavender"
    ]

    readonly property var colorKeys: [
        "base", "mantle", "crust",
        "surface0", "surface1", "surface2",
        "overlay0", "overlay1", "overlay2",
        "subtext0", "subtext1", "text",
        "lavender", "blue", "sapphire", "sky", "teal", "green",
        "yellow", "peach", "maroon", "red", "mauve", "pink", "flamingo", "rosewater"
    ]

    readonly property var colorTranslationKeys: ({
        "surface0": "surf0",
        "surface1": "surf1",
        "surface2": "surf2",
        "overlay0": "over0",
        "overlay1": "over1",
        "overlay2": "over2",
        "subtext0": "sub0",
        "subtext1": "sub1"
    })

    signal saveRequested(var themeObj)

    function colorLabel(key) {
        let translationKey = colorTranslationKeys[key] || key;
        return I18n.t("guide.theme_editor.colors." + translationKey, key);
    }

    function openForNew() {
        editingThemeName = "";
        themeNameInput.text = "";

        let initial = {};
        for (let i = 0; i < colorKeys.length; i++) {
            let k = colorKeys[i];
            initial[k] = ThemeBackend[k] !== undefined
                ? ThemeBackend[k].toString()
                : "#000000";
        }

        currentColors = initial;
        open();
        reveal = 0.0;
        revealAnim.restart();
        themeNameInput.forceInputFocus();
    }

    function openForEdit(themeObj) {
        if (!themeObj) return;

        editingThemeName = themeObj.name || "";
        themeNameInput.text = editingThemeName;

        let initial = {};
        let src = themeObj.colors || {};

        for (let i = 0; i < colorKeys.length; i++) {
            let k = colorKeys[i];

            if (src[k] !== undefined) {
                initial[k] = src[k];
            } else {
                initial[k] = ThemeBackend[k] !== undefined
                    ? ThemeBackend[k].toString()
                    : "#000000";
            }
        }

        currentColors = initial;
        open();
        reveal = 0.0;
        revealAnim.restart();
        themeNameInput.forceInputFocus();
    }

    function commitSave() {
        let name = themeNameInput.text.trim();

        if (!name) {
            themeNameInput.triggerShake();
            return;
        }

        let themeObj = {
            "name": name,
            "isCustom": true,
            "category": "user",
            "colors": currentColors
        };

        themeEditorPopup.saveRequested(themeObj);
        close();
    }

    NumberAnimation {
        id: revealAnim
        target: themeEditorPopup
        property: "reveal"
        to: 1.0
        duration: 360
        easing.type: Easing.OutCubic
    }

    Item {
        id: hero
        Layout.fillWidth: true
        Layout.preferredHeight: heroColumn.implicitHeight + themeEditorPopup.s(24) * 2

        Rectangle {
            id: heroMask
            anchors.fill: parent
            topLeftRadius: themeEditorPopup.cornerRadius
            topRightRadius: themeEditorPopup.cornerRadius
            visible: false
            layer.enabled: true
        }

        Item {
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: heroMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(ThemeBackend.mauve, 0.16)
            }

            Loader {
                anchors.fill: parent
                opacity: themeEditorPopup.reveal
                Component.onCompleted: setSource(Qt.resolvedUrl("../../notifications/styles/MaterialDecor.qml"), { card: decorCard })
            }
        }

        HoverHandler {
            id: heroHover
        }

        QtObject {
            id: decorCard
            property color accentColor: ThemeBackend.mauve
            property real contentTopPad: 0
            property bool showIcon: false
            property bool decorActive: true
            property bool isHovered: heroHover.hovered
            function s(v) { return themeEditorPopup.s(v * 1.8); }
        }

        CloseButton {
            anchors.top: parent.top
            anchors.right: I18n.rtl ? undefined : parent.right
            anchors.left: I18n.rtl ? parent.left : undefined
            anchors.margins: themeEditorPopup.s(16)
            size: themeEditorPopup.s(30)
            cornerRadius: themeEditorPopup.s(8)
            iconFontSize: themeEditorPopup.s(14)
            onClicked: themeEditorPopup.close()
        }

        ColumnLayout {
            id: heroColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: themeEditorPopup.s(24)
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                Layout.rightMargin: I18n.rtl ? 0 : themeEditorPopup.s(36)
                Layout.leftMargin: I18n.rtl ? themeEditorPopup.s(36) : 0
                layoutDirection: I18n.layoutDirection
                spacing: themeEditorPopup.s(14)

                Item {
                    Layout.preferredWidth: themeEditorPopup.s(46)
                    Layout.preferredHeight: themeEditorPopup.s(46)
                    scale: themeEditorPopup.reveal

                    ShaderEffect {
                        anchors.centerIn: parent
                        width: parent.width / 0.72
                        height: width
                        property vector2d itemSize: Qt.vector2d(width, height)
                        property color accentColor: ThemeBackend.mauve
                        property vector4d cfg1: Qt.vector4d(10, 0.055, 1, 1)
                        property vector4d cfg2: Qt.vector4d(10, 0.055, 1, 1)
                        property vector4d params: Qt.vector4d(0, 0, 0, 0)
                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/loader_blob.frag.qsb"
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "󰏘"
                        color: ThemeBackend.crust
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: themeEditorPopup.s(20)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: themeEditorPopup.title
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: themeEditorPopup.s(26)
                    font.bold: true
                    horizontalAlignment: I18n.textAlignment
                    elide: Text.ElideRight
                    opacity: themeEditorPopup.reveal
                    transform: Translate {
                        x: themeEditorPopup.s(I18n.rtl ? -10 : 10) * (1 - themeEditorPopup.reveal)
                    }
                }
            }

            Input {
                id: themeNameInput
                Layout.fillWidth: true
                Layout.topMargin: themeEditorPopup.s(22)
                Layout.preferredHeight: themeEditorPopup.s(44)
                placeholderText: I18n.t("guide.theme_editor.name_placeholder", "Theme name...")
                baseColor: Qt.alpha(ThemeBackend.base, 0.7)
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.text
                subTextColor: ThemeBackend.subtext0
                borderColor: Qt.alpha(ThemeBackend.mauve, 0.25)
                cornerRadius: ThemeBackend.clampedBorderRadius
                horizontalPadding: themeEditorPopup.s(14)
                fontPixelSize: themeEditorPopup.s(15)
                onAccepted: themeEditorPopup.commitSave()
            }

            Item {
                Layout.fillWidth: true
                Layout.topMargin: themeEditorPopup.s(14)
                Layout.preferredHeight: themeEditorPopup.s(10)
                opacity: themeEditorPopup.reveal

                Rectangle {
                    id: stripMask
                    anchors.fill: parent
                    radius: height / 2
                    visible: false
                    layer.enabled: true
                }

                RowLayout {
                    anchors.fill: parent
                    spacing: 0
                    layoutDirection: I18n.layoutDirection
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: stripMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                    }

                    Repeater {
                        model: themeEditorPopup.accentKeys

                        delegate: Rectangle {
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: themeEditorPopup.currentColors[modelData] || "#000000"
                        }
                    }
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.margins: themeEditorPopup.s(24)
        Layout.topMargin: themeEditorPopup.s(20)
        spacing: themeEditorPopup.s(18)

        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: themeEditorPopup.s(320)
            contentHeight: colorsGrid.implicitHeight
            contentWidth: width
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: StyledScrollBar {
                policy: ScrollBar.AlwaysOff
                rootObj: themeEditorPopup.rootObj
            }

            GridLayout {
                id: colorsGrid
                width: parent.width
                columns: 2
                rowSpacing: themeEditorPopup.s(8)
                columnSpacing: themeEditorPopup.s(8)
                layoutDirection: I18n.layoutDirection

                Repeater {
                    model: themeEditorPopup.colorKeys

                    delegate: Rectangle {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: themeEditorPopup.s(44)
                        radius: ThemeBackend.clampedBorderRadius
                        color: Qt.alpha(ThemeBackend.surface0, 0.55)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: themeEditorPopup.s(7)
                            anchors.rightMargin: themeEditorPopup.s(7)
                            layoutDirection: I18n.layoutDirection
                            spacing: themeEditorPopup.s(10)

                            Rectangle {
                                Layout.preferredWidth: themeEditorPopup.s(30)
                                Layout.preferredHeight: themeEditorPopup.s(30)
                                radius: Math.min(width / 2, ThemeBackend.clampedBorderRadius)
                                color: themeEditorPopup.currentColors[modelData] || "#000000"
                                border.width: 1
                                border.color: Qt.alpha(ThemeBackend.text, 0.12)
                            }

                            Text {
                                Layout.fillWidth: true
                                text: themeEditorPopup.colorLabel(modelData)
                                color: ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: themeEditorPopup.s(12)
                                font.weight: Font.Medium
                                horizontalAlignment: I18n.textAlignment
                                elide: Text.ElideRight
                            }

                            Input {
                                Layout.preferredWidth: themeEditorPopup.s(108)
                                Layout.preferredHeight: themeEditorPopup.s(30)
                                text: themeEditorPopup.currentColors[modelData] || ""
                                baseColor: ThemeBackend.base
                                accentColor: ThemeBackend.mauve
                                textColor: ThemeBackend.text
                                subTextColor: ThemeBackend.subtext0
                                borderColor: "transparent"
                                cornerRadius: Math.max(0, ThemeBackend.clampedBorderRadius - themeEditorPopup.s(7))
                                fontPixelSize: themeEditorPopup.s(11)

                                onTextEdited: newText => {
                                    let c = themeEditorPopup.currentColors;
                                    c[modelData] = newText;
                                    themeEditorPopup.currentColors = c;
                                }
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            layoutDirection: I18n.rtl ? Qt.RightToLeft : Qt.LeftToRight
            spacing: themeEditorPopup.s(8)

            ClickButton {
                implicitHeight: themeEditorPopup.s(34)
                buttonText: I18n.t("guide.theme_editor.cancel", "Cancel")
                accentColor: ThemeBackend.surface0
                textColor: ThemeBackend.text
                cornerRadius: ThemeBackend.clampedBorderRadius
                horizontalPadding: themeEditorPopup.s(16)
                textFontSize: themeEditorPopup.s(12)
                onTriggered: themeEditorPopup.close()
            }

            Item { Layout.fillWidth: true }

            ClickButton {
                implicitHeight: themeEditorPopup.s(34)
                buttonText: I18n.t("guide.theme_editor.save", "Save")
                buttonIcon: "󰄬"
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                cornerRadius: ThemeBackend.clampedBorderRadius
                horizontalPadding: themeEditorPopup.s(16)
                iconFontSize: themeEditorPopup.s(15)
                textFontSize: themeEditorPopup.s(12)
                onTriggered: themeEditorPopup.commitSave()
            }
        }
    }
}
