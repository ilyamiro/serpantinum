import QtQuick
import QtQuick.Layouts
import "../../../"
import "../../../bar"
import "../../../reusables"
import "../../../reusables/guide"

Rectangle {
    id: card
    required property var tab
    readonly property var rootObj: tab.rootObj

    property string title
    readonly property string searchSection: title
    property string moduleId
    property bool showPreview: true
    property real previewSideHeight: 120
    property real variantPreviewSideHeight: 140
    property Component widgetComponent: null
    property Component variantFallback: null

    property var styles: []
    property string currentStyle
    property string styleSettingId
    property string styleKeywords
    property string styleIcon: "󰒓"
    property string styleTitle
    property string styleDescription
    property bool stylesFirst: false
    property bool showAccent: BarModuleRegistry.defaultAccent(moduleId) !== ""

    signal styleSelected(string id)

    default property alias content: contentCol.data

    Layout.fillWidth: true
    implicitHeight: cardLayout.implicitHeight + rootObj.s(24)
    radius: ThemeBackend.borderRadius
    color: ThemeBackend.liquidGlass ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)
    clip: true

    GlassFill {
        anchors.fill: parent
        allowed: card.tab.inView(parent)
        radius: parent.radius
        tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
        tintAmount: 0.25
    }

    ColumnLayout {
        id: cardLayout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: rootObj.s(12)
        spacing: rootObj.s(6)

        Text {
            Layout.bottomMargin: rootObj.s(6)
            Layout.leftMargin: rootObj.s(4)
            Layout.rightMargin: rootObj.s(4)
            text: card.title
            font.family: ThemeBackend.fontFamily
            font.pixelSize: rootObj.s(16)
            font.bold: true
            color: ThemeBackend.text
        }

        BarModulePreview {
            visible: card.showPreview
            tab: card.tab
            source: BarModuleRegistry.faceFile(card.moduleId)
            widgetComponent: card.widgetComponent
            sideHeight: card.previewSideHeight
        }

        Loader {
            Layout.fillWidth: true
            active: card.stylesFirst && card.styles.length > 0
            visible: active
            sourceComponent: styleRow
        }

        ColumnLayout {
            id: contentCol
            Layout.fillWidth: true
            spacing: rootObj.s(6)
        }

        Loader {
            Layout.fillWidth: true
            active: card.showAccent
            visible: active
            sourceComponent: accentRow
        }

        Loader {
            Layout.fillWidth: true
            active: !card.stylesFirst && card.styles.length > 0
            visible: active
            sourceComponent: styleRow
        }
    }

    Component {
        id: accentRow

        SettingsRow {
            rootObj: card.rootObj
            settingId: "bar_" + card.moduleId + "_accent"
            searchKeywords: "accent color colour theme highlight palette " + card.title
            baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
            icon: "󰏘"
            title: I18n.t("guide.bar.accent.title", "Accent color")
            description: I18n.t("guide.bar.accent.desc", "Choose which theme color this module uses")

            bottomContent: Flow {
                id: swatchFlow
                readonly property real swatchSize: rootObj.s(32)
                readonly property int perRow: Math.max(1, Math.min(swatchRepeater.count, Math.floor((width + spacing) / (swatchSize + spacing))))

                Layout.fillWidth: true
                layoutDirection: I18n.layoutDirection
                spacing: rootObj.s(8)
                leftPadding: Math.max(0, (width - perRow * swatchSize - (perRow - 1) * spacing) / 2)
                rightPadding: leftPadding

                Repeater {
                    id: swatchRepeater
                    model: {
                        let first = BarModuleRegistry.defaultAccent(card.moduleId);
                        return [first].concat(ThemeBackend.accentNames.filter(n => n !== first));
                    }

                    delegate: Item {
                        id: swatch
                        required property string modelData
                        readonly property bool selected: card.tab.accentFor(card.moduleId) === modelData

                        width: swatchFlow.swatchSize
                        height: width

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: "transparent"
                            border.width: rootObj.s(2)
                            border.color: ThemeBackend[swatch.modelData]
                            opacity: swatch.selected ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 150 } }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: rootObj.s(22)
                            height: width
                            radius: width / 2
                            color: ThemeBackend[swatch.modelData]
                            scale: swatchMouse.containsMouse && !swatch.selected ? 1.12 : 1
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            id: swatchMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: card.tab.setModuleAccent(card.moduleId, swatch.modelData)
                        }
                    }
                }
            }
        }
    }

    Component {
        id: styleRow

        SettingsRow {
            rootObj: card.rootObj
            settingId: card.styleSettingId
            searchKeywords: card.styleKeywords
            baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
            icon: card.styleIcon
            title: card.styleTitle
            description: card.styleDescription

            bottomContent: GridLayout {
                id: stylesGrid
                Layout.fillWidth: true
                columns: Math.max(1, Math.min(3, Math.floor(cardLayout.width / rootObj.s(160))))
                rowSpacing: rootObj.s(10)
                columnSpacing: rootObj.s(10)

                Repeater {
                    model: card.styles
                    delegate: BarModuleStyleCard {
                        required property var modelData
                        tab: card.tab
                        variant: modelData
                        moduleId: card.moduleId
                        selected: card.currentStyle === modelData.id
                        widgetComponent: card.widgetComponent
                        fallback: card.variantFallback
                        previewSideHeight: card.variantPreviewSideHeight
                        onPicked: id => card.styleSelected(id)
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    visible: stylesGrid.columns === 3
                }
            }
        }
    }
}
