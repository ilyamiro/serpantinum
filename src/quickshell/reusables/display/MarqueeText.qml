import QtQuick
import QtQuick.Layouts
import "../../"

Item {
    id: root

    property string text: ""
    readonly property string singleLineText: text.replace(/\s*[\r\n]+\s*/g, " ")
    property color color: ThemeBackend.text
    property alias font: mainText.font
    property int horizontalAlignment: Text.AlignLeft
    property real marqueeSpacing: 40
    property int pauseDuration: 3000
    property real speed: 25
    property bool active: true

    readonly property real textWidth: mainText.implicitWidth
    readonly property real scrollDistance: textWidth + marqueeSpacing
    readonly property bool canMarquee: active && visible && (textWidth > width) && (width > 0)
    readonly property bool isRunning: marqueeLoader.item ? marqueeLoader.item.running : false
    readonly property real alignedX: root.horizontalAlignment === Text.AlignRight
        ? Math.max(0, root.width - root.textWidth)
        : (root.horizontalAlignment === Text.AlignHCenter
            ? Math.max(0, Math.round((root.width - root.textWidth) / 2))
            : 0)
    readonly property real scrollX: root.canMarquee ? -Math.round(root.scrollProgress * root.scrollDistance) : root.alignedX

    implicitWidth: textWidth
    implicitHeight: mainText.implicitHeight
    Layout.minimumWidth: 0
    clip: true

    function resetMarquee() {
        scrollProgress = 0.0;
        if (marqueeLoader.item) {
            marqueeLoader.item.reset();
        }
    }

    onCanMarqueeChanged: resetMarquee()
    onWidthChanged: resetMarquee()
    onTextChanged: resetMarquee()
    onActiveChanged: resetMarquee()

    property real scrollProgress: 0.0

    Item {
        id: marqueeContainer
        height: parent.height
        x: root.canMarquee ? 0 : root.alignedX

        Row {
            id: textRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.marqueeSpacing

            Text {
                id: mainText
                textFormat: Text.PlainText
                text: root.singleLineText
                color: root.color
                font.family: ThemeBackend.fontFamily
                font.pixelSize: 12
            }

            Loader {
                active: root.canMarquee
                visible: active
                sourceComponent: Text {
                    textFormat: Text.PlainText
                    text: root.singleLineText
                    color: root.color
                    font.family: mainText.font.family
                    font.pixelSize: mainText.font.pixelSize
                    font.weight: mainText.font.weight
                    font.bold: mainText.font.bold
                    font.italic: mainText.font.italic
                    font.capitalization: mainText.font.capitalization
                    font.letterSpacing: mainText.font.letterSpacing
                    font.wordSpacing: mainText.font.wordSpacing
                    font.strikeout: mainText.font.strikeout
                    font.underline: mainText.font.underline
                }
            }
        }
    }

    Loader {
        id: marqueeLoader
        anchors.fill: parent
        active: root.canMarquee
        sourceComponent: Item {
            anchors.fill: parent
            readonly property bool running: scrollAnim.running

            function reset() {
                if (root.canMarquee) {
                    scrollAnim.restart();
                } else {
                    scrollAnim.stop();
                }
            }

            ShaderEffectSource {
                id: textSource
                sourceItem: textRow
                hideSource: true
                live: true
                visible: false
            }

            ShaderEffect {
                visible: textRow.width > 0
                width: root.width
                height: textRow.height
                y: Math.round((root.height - height) / 2)

                property variant source: textSource
                property vector2d itemSize: Qt.vector2d(width, height)
                property vector2d srcSize: Qt.vector2d(textRow.width, textRow.height)
                property real offset: -root.scrollX

                fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/marquee_scroll.frag.qsb"
            }

            SequentialAnimation {
                id: scrollAnim
                loops: Animation.Infinite
                running: true

                PauseAnimation {
                    duration: root.pauseDuration
                }

                NumberAnimation {
                    target: root
                    property: "scrollProgress"
                    from: 0.0
                    to: 1.0
                    duration: Math.max(1000, Math.round(root.scrollDistance * root.speed))
                    easing.type: Easing.Linear
                }

                PropertyAction {
                    target: root
                    property: "scrollProgress"
                    value: 0.0
                }
            }
        }
    }
}
