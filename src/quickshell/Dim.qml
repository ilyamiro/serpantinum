import QtQuick
import Quickshell
import Quickshell.Wayland

Scope {
    id: dimScope

    property bool active: false
    property real opacity: 0.5
    property bool blockInput: false
    property int duration: 250
    property string namespace: "serpantinum-dim"

    signal clicked()

    property bool _mounted: false
    property bool _fadedIn: false

    Component.onCompleted: {
        if (dimScope.active) {
            dimScope._mounted = true;
            Qt.callLater(function() {
                if (dimScope.active) dimScope._fadedIn = true;
            });
        }
    }

    onActiveChanged: {
        if (dimScope.active) {
            unmountTimer.stop();
            if (!dimScope._mounted) {
                dimScope._fadedIn = false;
                dimScope._mounted = true;
                Qt.callLater(function() {
                    if (dimScope.active) dimScope._fadedIn = true;
                });
            } else {
                dimScope._fadedIn = true;
            }
        } else {
            dimScope._fadedIn = false;
            if (dimScope._mounted) unmountTimer.restart();
        }
    }

    Timer {
        id: unmountTimer
        interval: Math.max(50, dimScope.duration + 50)
        repeat: false
        onTriggered: {
            if (!dimScope.active) dimScope._mounted = false;
        }
    }

    Variants {
        model: dimScope._mounted ? Quickshell.screens : []

        PanelWindow {
            id: dimWindow
            required property var modelData

            screen: modelData
            visible: dimRect.opacity > 0
            color: "transparent"

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            WlrLayershell.namespace: dimScope.namespace
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            mask: dimScope.blockInput ? null : emptyMask

            Region {
                id: emptyMask
            }

            Rectangle {
                id: dimRect
                anchors.fill: parent
                color: "black"
                opacity: (dimScope.active && dimScope._fadedIn) ? dimScope.opacity : 0.0

                Behavior on opacity {
                    NumberAnimation {
                        duration: dimScope.duration
                        easing.type: Easing.InOutQuad
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: dimScope.active && dimScope.blockInput
                hoverEnabled: dimScope.blockInput
                onClicked: dimScope.clicked()
            }
        }
    }
}
