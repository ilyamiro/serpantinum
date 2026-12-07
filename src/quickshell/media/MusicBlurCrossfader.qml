import QtQuick
import QtQuick.Window
import QtQuick.Effects
import "../"

Item {
    required property var root
    id: blurCrossfader
    anchors.fill: parent
    visible: ThemeBackend.elementOpacity >= 0.999
    property string blurUrl: root.activeArtUrl ? (root.activeArtUrl.startsWith("file://") || root.activeArtUrl.startsWith("http") ? root.activeArtUrl : "file://" + root.activeArtUrl) : ""
    property bool showingA: true
    property bool swapping: false
    property bool hasReadyBlur: false
    Binding on hasReadyBlur {
        value: blurA.status === Image.Ready || blurB.status === Image.Ready
        delayed: true
    }

    Timer {
        id: swapEndTimer
        interval: 850
        onTriggered: {
            blurCrossfader.swapping = false;
            if (blurCrossfader.showingA) blurB.source = "";
            else blurA.source = "";
        }
    }

    Timer {
        id: swapTimer
        interval: 150
        onTriggered: {
            let incoming = blurCrossfader.showingA ? blurB : blurA;
            if (incoming.status === Image.Loading) swapTimer.restart();
            else if (incoming.status === Image.Ready) {
                blurCrossfader.swapping = true;
                blurCrossfader.showingA = !blurCrossfader.showingA;
                swapEndTimer.restart();
            }
        }
    }

    Item {
        anchors.fill: parent
        opacity: root.hasTargetPlayer ? 0.9 : 0.01
        layer.enabled: blurCrossfader.visible && root.active && blurCrossfader.hasReadyBlur
        Behavior on opacity { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }

        Image {
            id: blurA
            anchors.fill: parent
            anchors.margins: -96
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            sourceSize: Qt.size(256, 256)
            visible: false
        }

        Loader {
            anchors.fill: blurA
            z: blurCrossfader.showingA ? 2 : 1
            active: blurCrossfader.visible && root.active && blurA.status === Image.Ready && (blurCrossfader.showingA || blurCrossfader.swapping)
            sourceComponent: Component {
                MultiEffect {
                    anchors.fill: parent
                    source: blurA
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blurMax: 64
                    blur: 0.7
                    opacity: blurA.status === Image.Ready && (blurCrossfader.showingA || blurCrossfader.swapping) ? 1.0 : 0.01
                    Behavior on opacity { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }
                }
            }
        }

        Image {
            id: blurB
            anchors.fill: parent
            anchors.margins: -96
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            sourceSize: Qt.size(256, 256)
            visible: false
        }

        Loader {
            anchors.fill: blurB
            z: !blurCrossfader.showingA ? 2 : 1
            active: blurCrossfader.visible && root.active && blurB.status === Image.Ready && (!blurCrossfader.showingA || blurCrossfader.swapping)
            sourceComponent: Component {
                MultiEffect {
                    anchors.fill: parent
                    source: blurB
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blurMax: 64
                    blur: 0.7
                    opacity: blurB.status === Image.Ready && (!blurCrossfader.showingA || blurCrossfader.swapping) ? 1.0 : 0.01
                    Behavior on opacity { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        opacity: (root.hasTargetPlayer && root.activeArtUrl) ? 1.0 : 0.0
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(ThemeBackend.base, 0.62); Behavior on color { ColorAnimation { duration: 600 } } }
            GradientStop { position: 0.5; color: Qt.alpha(ThemeBackend.base, 0.77); Behavior on color { ColorAnimation { duration: 600 } } }
            GradientStop { position: 1.0; color: Qt.alpha(ThemeBackend.base, 0.92); Behavior on color { ColorAnimation { duration: 600 } } }
        }
        Behavior on opacity { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }
    }

    onBlurUrlChanged: {
        if (!blurUrl) {
            swapTimer.stop();
            swapEndTimer.stop();
            swapping = false;
            blurA.source = "";
            blurB.source = "";
            return;
        }
        if (showingA) blurB.source = blurUrl;
        else blurA.source = blurUrl;
        swapTimer.restart();
    }

    Component.onCompleted: {
        if (blurUrl) {
            blurA.source = blurUrl;
            showingA = true;
        }
    }
}
