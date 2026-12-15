import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../"
import "../../"

FocusScope {
    id: root
    implicitWidth: 180
    implicitHeight: root.multiLine ? 120 : 32

    property bool multiLine: false
    property alias multiline: root.multiLine

    readonly property var currentWindow: Window.window

    property color baseColor: ThemeBackend.surface0
    property color accentColor: ThemeBackend.blue
    property color textColor: ThemeBackend.text
    property color subTextColor: ThemeBackend.subtext0
    property color borderColor: ThemeBackend.surface1
    property color errorColor: ThemeBackend.red
    property color busyColor: ThemeBackend.peach

    property real cornerRadius: 12
    property real horizontalPadding: 8
    property real verticalPadding: 4

    property string iconFont: ThemeBackend.iconFont
    property string fontFamily: ThemeBackend.fontFamily
    property int fontPixelSize: 12

    property string text: ""
    property string placeholderText: ""
    property int maximumLength: -1
    property var validator: null

    property bool masked: false
    property bool revealTyping: true
    property int revealDuration: 300

    property int horizontalAlignment: I18n.rtl ? TextInput.AlignRight : TextInput.AlignLeft
    property int charSlotWidth: -1
    property int charSpacing: 1
    property alias symbolSpacing: root.charSpacing
    readonly property real charSlotStep: singleLoader.item ? singleLoader.item.charSlotStep : 0
    readonly property real scrollOffset: singleLoader.item ? singleLoader.item.scrollOffset : 0

    property var maskPainter: function(ctx, size, color) {
        ctx.beginPath();
        ctx.arc(size / 2, size / 2, size * 0.18, 0, Math.PI * 2);
        ctx.fillStyle = color.toString();
        ctx.fill();
    }

    property string leadingIcon: ""
    property string trailingIcon: ""
    property bool showClearButton: false

    property bool enabled: true
    property bool hasError: false
    property bool isBusy: false
    readonly property bool hasFocus: root.multiLine ? (multiLoader.item ? multiLoader.item.editorFocus : false) : (singleLoader.item ? singleLoader.item.hasFocus : false)
    property bool action_highlight: false
    property bool isHoveredOrHighlighted: mainHover.hovered || root.action_highlight
    property bool isWidgetVisible: true
    property bool showCaret: true

    property bool unfocusOnOutsideClick: true
    property alias loseFocusOnOutsideClick: root.unfocusOnOutsideClick

    readonly property color activeSignalColor: root.hasError ? root.errorColor : (root.isBusy ? root.busyColor : root.accentColor)
    property color caretColor: root.activeSignalColor

    property string keySound: "reusables/input/type.wav"
    property string errorSound: "reusables/inputfield/error.wav"
    property string clickSound: "reusables/button/click.wav"

    property real focusPop: 1.0

    signal textEdited(string newText)
    signal accepted(string finalText)
    signal cleared()
    signal clicked()
    signal triggered()

    Loader {
        active: root.unfocusOnOutsideClick && root.hasFocus && root.currentWindow !== null
        sourceComponent: Item {
            parent: root.currentWindow ? root.currentWindow.contentItem : null
            width: parent ? parent.width : 0
            height: parent ? parent.height : 0
            visible: true

            PointHandler {
                acceptedButtons: Qt.AllButtons
                grabPermissions: PointerHandler.TakeOverForbidden
                target: null
                onActiveChanged: {
                    if (root.unfocusOnOutsideClick && active && point) {
                        let pt = point.scenePosition || point.position;
                        if (pt) {
                            let pos = root.mapFromItem(null, pt.x, pt.y);
                            if (pos.x < 0 || pos.x > root.width || pos.y < 0 || pos.y > root.height) {
                                root.releaseFocus();
                            }
                        }
                    }
                }
            }
        }
    }

    function copyToClipboard(str) {
        if (!str || str.length === 0) return;
        Quickshell.execDetached(["wl-copy", "--", str]);
    }

    function clear() {
        let nonEmpty = root.multiLine ? (multiLoader.item && multiLoader.item.editorText !== "") : (singleLoader.item && singleLoader.item.inputText !== "");
        if (nonEmpty && typeof Sounds !== "undefined") {
            Sounds.playSfx(root.keySound);
        }
        if (root.multiLine) {
            if (multiLoader.item) multiLoader.item.setText("");
        } else if (singleLoader.item) {
            singleLoader.item.clear();
        }
        root.text = "";
        root.cleared();
    }

    function forceInputFocus() {
        if (root.multiLine) {
            if (multiLoader.item) multiLoader.item.focusEditor();
        } else if (singleLoader.item) {
            singleLoader.item.forceInputFocus();
        }
    }

    function releaseFocus() {
        if (root.multiLine) {
            if (multiLoader.item) multiLoader.item.unfocusEditor();
        } else if (singleLoader.item) {
            singleLoader.item.releaseFocus();
        }
        root.focus = false;
    }

    function triggerShake() {
        shakeAnim.restart();
        if (typeof Sounds !== "undefined") {
            Sounds.playSfx(root.errorSound);
        }
    }

    function updateScroll() {
        if (singleLoader.item) singleLoader.item.updateScroll();
    }

    onTextChanged: {
        if (root.multiLine) {
            if (multiLoader.item && multiLoader.item.editorText !== root.text) {
                multiLoader.item.setText(root.text);
            }
        } else if (singleLoader.item && singleLoader.item.text !== root.text) {
            singleLoader.item.text = root.text;
        }
    }

    onHasErrorChanged: {
        if (ThemeBackend.liquidGlass && hasError) {
            root.triggerShake();
        }
    }

    onHasFocusChanged: {
        if (hasFocus && !ThemeBackend.liquidGlass) {
            focusPopAnim.restart();
        }
    }

    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: shakeT; property: "x"; from: 0; to: -6; duration: 50 }
        NumberAnimation { target: shakeT; property: "x"; from: -6; to: 6; duration: 50 }
        NumberAnimation { target: shakeT; property: "x"; from: 6; to: -4; duration: 50 }
        NumberAnimation { target: shakeT; property: "x"; from: -4; to: 4; duration: 50 }
        NumberAnimation { target: shakeT; property: "x"; from: 4; to: 0; duration: 50 }
    }

    SequentialAnimation {
        id: focusPopAnim
        NumberAnimation { target: root; property: "focusPop"; to: 1.03; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "focusPop"; to: 1.0; duration: 380; easing.type: Easing.OutQuint }
    }

    HoverHandler {
        id: mainHover
        enabled: root.enabled
        cursorShape: Qt.IBeamCursor
    }

    TapHandler {
        onPressedChanged: {
            if (pressed) {
                root.forceInputFocus();
                root.clicked();
            }
        }
        onTapped: {
            root.forceInputFocus();
            root.clicked();
        }
    }

    property real bgOpacity: 1.0
    readonly property real effectiveRadius: root.multiLine ? root.cornerRadius : ThemeBackend.glassControlRadius(root.cornerRadius, height)
    function withBgOpacity(c) { return Qt.rgba(c.r, c.g, c.b, c.a * root.bgOpacity); }

    Rectangle {
        id: focusRing
        anchors.fill: bgShape
        anchors.margins: -3
        radius: bgShape.radius > 0 ? bgShape.radius + 3 : 3
        color: "transparent"
        border.width: 3
        border.color: root.hasError
            ? Qt.alpha(ThemeBackend.glassAccentColor(root.errorColor), 0.72)
            : Qt.alpha(ThemeBackend.glassAccentColor(root.accentColor), 0.50)
        opacity: (ThemeBackend.liquidGlass && (root.hasError || root.hasFocus)) ? 1.0 : 0.0
        visible: ThemeBackend.liquidGlass && opacity > 0.001
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 140 } }
        transform: Translate { x: shakeT.x }
    }

    Rectangle {
        id: bgShape
        anchors.fill: parent
        radius: root.effectiveRadius
        clip: true
        opacity: root.enabled ? 1.0 : (ThemeBackend.liquidGlass ? 0.4 : 0.5)
        color: ThemeBackend.liquidGlass ? "transparent" : root.withBgOpacity(root.isHoveredOrHighlighted ? Qt.darker(root.baseColor, 1.14) : root.baseColor)
        Behavior on color { enabled: !ThemeBackend.liquidGlass; ColorAnimation { duration: 150 } }

        GlassFill {
            id: glass
            readonly property real effBgOpacity: ThemeBackend.liquidGlass ? (root.bgOpacity > 0.01 ? 1.0 : 0.0) : root.bgOpacity
            anchors.fill: parent
            allowed: effBgOpacity > 0.01
            role: "well"
            radius: parent.radius
            tintColor: root.baseColor
            press: root.hasFocus ? 0.35 : (root.isHoveredOrHighlighted ? 0.15 : 0)
            Behavior on press { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            tintAmount: (root.hasFocus ? 0.32 : (root.isHoveredOrHighlighted ? 0.26 : 0.22)) * effBgOpacity
            Behavior on tintAmount { NumberAnimation { duration: 150 } }
        }

        scale: ThemeBackend.liquidGlass
            ? (root.isBusy ? 0.99 : 1.0)
            : ((root.hasError ? 1.04 : (root.isBusy ? 0.98 : 1.0)) * root.focusPop)
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
        transform: Translate { id: shakeT; x: 0 }
    }

    RowLayout {
        layoutDirection: I18n.layoutDirection
        anchors.fill: parent
        anchors.leftMargin: root.horizontalPadding
        anchors.rightMargin: root.horizontalPadding
        spacing: 8

        Text {
            visible: root.leadingIcon !== ""
            text: root.leadingIcon
            font.family: root.iconFont
            font.pixelSize: root.fontPixelSize
            color: (root.hasFocus || root.action_highlight || (ThemeBackend.liquidGlass && root.hasError)) ? (ThemeBackend.liquidGlass ? ThemeBackend.glassAccentColor(root.activeSignalColor) : root.activeSignalColor) : root.subTextColor
            Behavior on color { ColorAnimation { duration: 150 } }
            Layout.alignment: Qt.AlignVCenter
        }

        Item {
            id: fieldArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            Loader {
                id: singleLoader
                anchors.fill: parent
                active: !root.multiLine
                visible: active
                sourceComponent: AnimatedCharField {
                    anchors.fill: parent
                    text: root.text
                    placeholderText: root.placeholderText
                    fontFamily: root.fontFamily
                    fontPixelSize: root.fontPixelSize
                    textColor: root.textColor
                    placeholderColor: root.subTextColor
                    placeholderOpacity: glass.active ? 0.78 : 0.45
                    selectionColor: root.activeSignalColor
                    caretColor: root.caretColor
                    horizontalAlignment: root.horizontalAlignment
                    charSlotWidth: root.charSlotWidth
                    charSpacing: root.charSpacing
                    maximumLength: root.maximumLength
                    validator: root.validator
                    masked: root.masked
                    revealTyping: root.revealTyping
                    revealDuration: root.revealDuration
                    maskPainter: root.maskPainter
                    enabled: root.enabled && !root.isBusy
                    inputFocus: true
                    showCaret: root.showCaret
                    actionHighlight: root.action_highlight
                    isWidgetVisible: root.isWidgetVisible

                    onCopyRequested: function(sel) { root.copyToClipboard(sel); }
                    onTextEdited: function(newText) {
                        root.text = newText;
                        if (typeof Sounds !== "undefined") {
                            Sounds.playSfx(root.keySound);
                        }
                        root.textEdited(newText);
                    }
                    onAccepted: function(finalText) {
                        root.accepted(finalText);
                        root.triggered();
                    }
                }
            }

            Loader {
                id: multiLoader
                anchors.fill: parent
                active: root.multiLine
                visible: active
                sourceComponent: Flickable {
                    id: multiFlickable
                    anchors.fill: parent
                    anchors.topMargin: root.verticalPadding
                    anchors.bottomMargin: root.verticalPadding
                    contentWidth: width
                    contentHeight: Math.max(height, innerTextEdit.height)
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    readonly property bool editorFocus: innerTextEdit.activeFocus
                    readonly property string editorText: innerTextEdit.text
                    function setText(t) { innerTextEdit.text = t; }
                    function focusEditor() { innerTextEdit.forceActiveFocus(); }
                    function unfocusEditor() { innerTextEdit.focus = false; }

                    Component.onCompleted: {
                        if (innerTextEdit.text !== root.text) innerTextEdit.text = root.text;
                    }

                    TapHandler {
                        onPressedChanged: {
                            if (pressed) {
                                root.forceInputFocus();
                                root.clicked();
                            }
                        }
                        onTapped: {
                            root.forceInputFocus();
                            root.clicked();
                        }
                    }

                    ScrollBar.vertical: StyledScrollBar {}

                    Text {
                        id: multiPlaceholder
                        anchors.fill: parent
                        horizontalAlignment: I18n.textAlignment
                        text: root.placeholderText
                        font.family: root.fontFamily
                        font.pixelSize: root.fontPixelSize
                        color: root.subTextColor
                        opacity: (innerTextEdit.text.length === 0) ? (glass.active ? 0.78 : 0.45) : 0.0
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                    }

                    TextEdit {
                        id: innerTextEdit
                        width: multiFlickable.width
                        height: Math.max(multiFlickable.height, contentHeight)
                        focus: true
                        color: root.textColor
                        font.family: root.fontFamily
                        font.pixelSize: root.fontPixelSize
                        horizontalAlignment: I18n.textAlignment
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        cursorVisible: false
                        selectionColor: Qt.rgba(root.activeSignalColor.r, root.activeSignalColor.g, root.activeSignalColor.b, 0.28)
                        selectedTextColor: root.textColor
                        enabled: root.enabled && !root.isBusy

                        onCursorPositionChanged: {
                            let cr = innerTextEdit.cursorRectangle;
                            if (cr.y < multiFlickable.contentY) {
                                multiFlickable.contentY = cr.y;
                            } else if (cr.y + cr.height > multiFlickable.contentY + multiFlickable.height) {
                                multiFlickable.contentY = cr.y + cr.height - multiFlickable.height;
                            }
                        }

                        onTextChanged: {
                            if (root.multiLine) {
                                if (text.length === root.text.length + 1 && cursorPosition > 0) {
                                    let ch = text.charAt(cursorPosition - 1);
                                    if (ch !== "\n" && ch !== "\r") {
                                        let r = positionToRectangle(cursorPosition - 1);
                                        typingPop.popChar = ch;
                                        typingPop.popX = r.x;
                                        typingPop.popY = r.y;
                                        popAnim.restart();
                                    }
                                } else {
                                    popAnim.stop();
                                    typingPop.popOpacity = 0.0;
                                }
                                root.text = text;
                                if (typeof Sounds !== "undefined") {
                                    Sounds.playSfx(root.keySound);
                                }
                                root.textEdited(text);
                            }
                        }
                    }

                    Item {
                        id: typingPop
                        property string popChar: ""
                        property real popX: 0
                        property real popY: 0
                        property real popScale: 1.0
                        property real popOffsetY: 0
                        property real popOpacity: 0.0

                        x: popX
                        y: popY + popOffsetY
                        scale: popScale
                        opacity: popOpacity
                        visible: popOpacity > 0.01

                        Text {
                            text: typingPop.popChar
                            color: root.textColor
                            font.family: root.fontFamily
                            font.pixelSize: root.fontPixelSize
                        }

                        ParallelAnimation {
                            id: popAnim
                            onFinished: typingPop.popOpacity = 0.0
                            NumberAnimation { target: typingPop; property: "popScale"; from: 0.3; to: 1.0; duration: 400; easing.type: Easing.OutBack; easing.overshoot: 3.2 }
                            NumberAnimation { target: typingPop; property: "popOffsetY"; from: 10; to: 0; duration: 400; easing.type: Easing.OutBack; easing.overshoot: 2.5 }
                            NumberAnimation { target: typingPop; property: "popOpacity"; from: 0.0; to: 1.0; duration: 150; easing.type: Easing.OutCubic }
                        }
                    }

                    Rectangle {
                        id: multiCaretRect
                        width: 2
                        height: root.fontPixelSize * 1.2
                        color: root.caretColor
                        visible: root.showCaret && root.hasFocus && root.isWidgetVisible
                        x: innerTextEdit.cursorRectangle.x
                        y: innerTextEdit.cursorRectangle.y + (innerTextEdit.cursorRectangle.height - height) / 2

                        Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
                        Behavior on y { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }

                        SequentialAnimation on opacity {
                            running: multiCaretRect.visible
                            loops: Animation.Infinite
                            NumberAnimation { to: 0; duration: 100; easing.type: Easing.InQuad }
                            PauseAnimation { duration: 400 }
                            NumberAnimation { to: 1; duration: 100; easing.type: Easing.OutQuad }
                            PauseAnimation { duration: 400 }
                        }
                    }
                }
            }
        }

        Item {
            id: trailingWrapper
            readonly property bool hasInputText: singleLoader.item ? singleLoader.item.inputText.length > 0 : false
            visible: (root.trailingIcon !== "" || (root.showClearButton && hasInputText)) && !root.multiLine
            Layout.preferredWidth: trailingTxt.implicitWidth + 16
            Layout.fillHeight: true

            scale: trailingMa.pressed ? 0.85 : (trailingMa.containsMouse ? 1.05 : 1.0)
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: width
                radius: root.cornerRadius - 2
                color: root.textColor
                opacity: trailingMa.pressed ? 0.12 : (trailingMa.containsMouse ? 0.06 : 0.0)
                Behavior on opacity { NumberAnimation { duration: 150 } }
            }

            Text {
                id: trailingTxt
                anchors.centerIn: parent
                text: root.showClearButton && trailingWrapper.hasInputText ? "󰅖" : root.trailingIcon
                font.family: root.iconFont
                font.pixelSize: root.fontPixelSize
                color: trailingMa.containsMouse ? root.textColor : root.subTextColor
                Behavior on color { ColorAnimation { duration: 150 } }
            }

            MouseArea {
                id: trailingMa
                anchors.fill: parent
                hoverEnabled: root.enabled
                cursorShape: Qt.PointingHandCursor
                visible: root.showClearButton && trailingWrapper.hasInputText
                onClicked: {
                    if (typeof Sounds !== "undefined") {
                        Sounds.playSfx(root.clickSound);
                    }
                    root.clear();
                    root.forceInputFocus();
                    root.clicked();
                }
            }
        }
    }
}
