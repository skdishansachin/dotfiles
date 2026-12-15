import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell

// One lock surface per screen, created by WlSessionLock. All surfaces
// share state through the context, so monitors stay in sync.
//
// There is no visible password field: the clock is the prompt. Each
// keystroke nudges the date/time a little and a rejected password shakes
// it harder, so the screen never shows anything but the clock.
Rectangle {
    id: root

    required property LockContext context

    property string fontFamily: "Adwaita Sans"
    property color colorText: "#FFFFFF"
    property color colorFailure: "#FF7777"

    color: "#000000"

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // Clicks only restore keyboard focus to the hidden input.
    MouseArea {
        anchors.fill: parent
        onClicked: passwordBox.forceActiveFocus()
    }

    // Blurred wallpaper background. If the image is missing, the black
    // root color (and the dim overlay below) still cover the screen.
    Item {
        anchors.fill: parent
        layer.enabled: true

        layer.effect: MultiEffect {
            blurEnabled: true
            blur: 1.0
            blurMax: 64
            // The effect spans the whole screen; without this, blur padding
            // grows the item past the surface and bleeds at the edges.
            autoPaddingEnabled: false
        }

        Image {
            anchors.fill: parent
            source: "file://" + Quickshell.env("HOME") + "/Pictures/wallpaper.jpg"
            sourceSize.width: root.width
            sourceSize.height: root.height
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.35
    }

    ColumnLayout {
        id: clockBlock

        anchors.centerIn: parent
        spacing: 2

        // Both shakes move this transform, never the layout anchors.
        transform: Translate {
            id: shakeTranslate
        }

        Text {
            id: dateText

            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
            color: root.colorText
            font.family: root.fontFamily
            font.pixelSize: 30
            font.weight: Font.Medium
            renderType: Text.NativeRendering
        }

        Text {
            id: timeText

            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDateTime(clock.date, "h:mm")
            color: root.colorText
            font.family: root.fontFamily
            font.pixelSize: 88
            font.weight: Font.Medium
            renderType: Text.NativeRendering
        }
    }

    // Hidden input: it exists only to receive keystrokes. Not `visible:
    // false`, because an invisible item cannot hold keyboard focus.
    TextInput {
        id: passwordBox

        opacity: 0
        width: 1
        height: 1
        focus: true
        enabled: !root.context.unlockInProgress
        echoMode: TextInput.Password
        inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData

        Component.onCompleted: forceActiveFocus()

        onTextEdited: {
            root.context.currentText = text;

            // A failing shake owns the transform until it finishes.
            if (!shakeLarge.running)
                shakeSmall.restart();
        }
        onAccepted: root.context.tryUnlock()
        Keys.onEscapePressed: root.context.currentText = ""

        Connections {
            target: root.context

            function onCurrentTextChanged() {
                if (passwordBox.text !== root.context.currentText)
                    passwordBox.text = root.context.currentText;
            }

            // Being disabled during authentication drops focus; take it
            // back so the next attempt is typed straight away.
            function onUnlockInProgressChanged() {
                if (!root.context.unlockInProgress)
                    passwordBox.forceActiveFocus();
            }
        }
    }

    // Per-keystroke nudge: short and small, just enough to feel the input.
    SequentialAnimation {
        id: shakeSmall

        NumberAnimation { target: shakeTranslate; property: "x"; to: -3; duration: 30; easing.type: Easing.OutQuad }
        NumberAnimation { target: shakeTranslate; property: "x"; to: 3; duration: 55; easing.type: Easing.InOutQuad }
        NumberAnimation { target: shakeTranslate; property: "x"; to: 0; duration: 45; easing.type: Easing.OutQuad }
    }

    // Rejected password: clearly larger and longer than the typing nudge.
    SequentialAnimation {
        id: shakeLarge

        NumberAnimation { target: shakeTranslate; property: "x"; to: -16; duration: 45; easing.type: Easing.OutQuad }
        NumberAnimation { target: shakeTranslate; property: "x"; to: 16; duration: 75; easing.type: Easing.InOutQuad }
        NumberAnimation { target: shakeTranslate; property: "x"; to: -11; duration: 75; easing.type: Easing.InOutQuad }
        NumberAnimation { target: shakeTranslate; property: "x"; to: 8; duration: 75; easing.type: Easing.InOutQuad }
        NumberAnimation { target: shakeTranslate; property: "x"; to: -4; duration: 60; easing.type: Easing.OutQuad }
        NumberAnimation { target: shakeTranslate; property: "x"; to: 0; duration: 60; easing.type: Easing.OutQuad }
    }

    // Same rejection, told in colour: the clock fades red and back out.
    // Linear so it reads as a smooth pulse rather than a hard flash.
    SequentialAnimation {
        id: colorFlash

        ParallelAnimation {
            ColorAnimation { target: dateText; property: "color"; to: root.colorFailure; duration: 110; easing.type: Easing.Linear }
            ColorAnimation { target: timeText; property: "color"; to: root.colorFailure; duration: 110; easing.type: Easing.Linear }
        }

        PauseAnimation { duration: 120 }

        ParallelAnimation {
            ColorAnimation { target: dateText; property: "color"; to: root.colorText; duration: 300; easing.type: Easing.Linear }
            ColorAnimation { target: timeText; property: "color"; to: root.colorText; duration: 300; easing.type: Easing.Linear }
        }
    }

    Connections {
        target: root.context

        function onShowFailureChanged() {
            if (!root.context.showFailure)
                return;

            shakeSmall.stop();
            shakeLarge.restart();
            colorFlash.restart();
        }
    }
}
