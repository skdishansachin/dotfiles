import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell

// One lock surface per screen, created by WlSessionLock. All surfaces
// share state through the context, so monitors stay in sync.
Rectangle {
    id: root

    required property LockContext context

    property string fontFamily: "Adwaita Sans"
    property color colorText: "#FFFFFF"
    property color colorSecondary: "#BBBBBB"
    property color colorAccent: "#33CCFF"
    property color colorFailure: "#FF7777"

    color: "#000000"

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // Clicking anywhere else on the surface focuses the password box.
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

        anchors {
            top: parent.top
            topMargin: Math.round(root.height * 0.08)
            horizontalCenter: parent.horizontalCenter
        }
        spacing: 2

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
            color: root.colorSecondary
            font.family: root.fontFamily
            font.pixelSize: 22
            font.weight: Font.Medium
            renderType: Text.NativeRendering
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDateTime(clock.date, "h:mm")
            color: root.colorText
            font.family: root.fontFamily
            font.pixelSize: 88
            font.weight: Font.Light
            renderType: Text.NativeRendering
        }
    }

    ColumnLayout {
        anchors {
            top: clockBlock.bottom
            topMargin: Math.round(root.height * 0.14)
            horizontalCenter: parent.horizontalCenter
        }
        spacing: 10

        Rectangle {
            id: pill

            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 340
            Layout.preferredHeight: 48
            radius: height / 2
            color: Qt.rgba(1, 1, 1, 0.10)
            border.width: 1
            border.color: passwordBox.activeFocus ? root.colorAccent : Qt.rgba(1, 1, 1, 0.35)
            opacity: root.context.unlockInProgress ? 0.6 : 1.0

            transform: Translate {
                id: shakeTranslate
            }

            // Placeholder: TextInput has no placeholderText property.
            Text {
                anchors.verticalCenter: parent.verticalCenter
                x: 22
                visible: passwordBox.text.length === 0
                text: "Enter Password"
                color: root.colorSecondary
                font.family: root.fontFamily
                font.pixelSize: 16
            }

            TextInput {
                id: passwordBox

                anchors.fill: parent
                anchors.leftMargin: 22
                anchors.rightMargin: 52
                verticalAlignment: Text.AlignVCenter

                focus: true
                enabled: !root.context.unlockInProgress
                echoMode: TextInput.Password
                passwordCharacter: "•"
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData
                color: root.colorText
                font.family: root.fontFamily
                font.pixelSize: 16

                // Keep the shared context text in sync with this box.
                onTextEdited: root.context.currentText = text
                onAccepted: root.context.tryUnlock()
                Keys.onEscapePressed: root.context.currentText = ""

                Connections {
                    target: root.context

                    function onCurrentTextChanged() {
                        if (passwordBox.text !== root.context.currentText)
                            passwordBox.text = root.context.currentText;
                    }
                }
            }

            Rectangle {
                id: arrowButton

                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 36
                height: 36
                radius: 18
                color: root.colorAccent
                visible: root.context.currentText !== "" && !root.context.unlockInProgress

                Text {
                    anchors.centerIn: parent
                    text: "→"
                    color: "#000000"
                    font.family: root.fontFamily
                    font.pixelSize: 18
                    font.weight: Font.Bold
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.context.tryUnlock()
                }
            }

            SequentialAnimation {
                id: shake

                NumberAnimation { target: shakeTranslate; property: "x"; to: -8; duration: 40 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: 8; duration: 80 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: -5; duration: 80 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: 0; duration: 60 }
            }

            Connections {
                target: root.context

                function onShowFailureChanged() {
                    if (root.context.showFailure)
                        shake.restart();
                }
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            visible: root.context.showFailure
            text: root.context.failureText
            color: root.colorFailure
            font.family: root.fontFamily
            font.pixelSize: 13
        }
    }
}
