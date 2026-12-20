import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland

// Session locker: `qs ipc call locker lock`. Unlocking requires PAM success.
Scope {
    id: root

    property string currentText: ""
    property bool unlockInProgress: false
    property bool showFailure: false

    property string fontFamily: "Adwaita Sans"
    property color colorText: "#FFFFFF"
    property color colorFailure: "#FF7777"

    onCurrentTextChanged: {
        if (currentText !== "")
            showFailure = false;
    }

    function reset() {
        currentText = "";
        unlockInProgress = false;
        showFailure = false;
    }

    function tryUnlock() {
        if (currentText === "" || unlockInProgress)
            return;

        root.unlockInProgress = true;

        if (!pam.start()) {
            root.unlockInProgress = false;
            root.showFailure = true;
        }
    }

    function runPowerAction(action) {
        if (action === "suspend")
            Quickshell.execDetached(["systemctl", "suspend"]);
        else if (action === "reboot")
            Quickshell.execDetached(["systemctl", "reboot"]);
        else if (action === "poweroff")
            Quickshell.execDetached(["systemctl", "poweroff"]);

        passwordBox.forceActiveFocus();
    }

    component PowerButton: Item {
        id: button

        property string glyph
        property string label
        signal activated()

        width: 36
        height: 36

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "#FFFFFF"
            opacity: mouseArea.containsMouse ? 0.14 : 0

            Behavior on opacity {
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }
        }

        Text {
            anchors.centerIn: parent
            text: button.glyph
            color: root.colorText
            font.family: root.fontFamily
            font.pixelSize: 18
            renderType: Text.NativeRendering
            opacity: mouseArea.containsMouse ? 1 : 0.6

            Behavior on opacity {
                NumberAnimation { duration: 120 }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.top
            anchors.bottomMargin: 8
            visible: mouseArea.containsMouse
            text: button.label
            color: root.colorText
            opacity: 0.8
            font.family: root.fontFamily
            font.pixelSize: 11
            renderType: Text.NativeRendering
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.activated()
        }
    }

    // Repo-local PAM config, resolved relative to this file.
    PamContext {
        id: pam
        configDirectory: "pam"
        config: "password.conf"

        onPamMessage: {
            if (this.responseRequired)
                this.respond(root.currentText);
        }

        onCompleted: result => {
            if (result == PamResult.Success) {
                lock.locked = false;
                root.reset();
            } else {
                root.currentText = "";
                root.showFailure = true;
            }

            root.unlockInProgress = false;
        }
    }

    WlSessionLock {
        id: lock

        // Pause file watching while locked so a reload cannot destroy the lock.
        onLockedChanged: Quickshell.watchFiles = !locked

        WlSessionLockSurface {
            color: "#000000"

            Rectangle {
                id: surface
                anchors.fill: parent
                color: "#000000"

                SystemClock {
                    id: clock
                    precision: SystemClock.Minutes
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: passwordBox.forceActiveFocus()
                }

                Item {
                    anchors.fill: parent
                    layer.enabled: true

                    layer.effect: MultiEffect {
                        blurEnabled: true
                        blur: 1.0
                        blurMax: 64
                        autoPaddingEnabled: false
                    }

                    Image {
                        anchors.fill: parent
                        source: "file://" + Quickshell.env("HOME") + "/Pictures/wallpaper.jpg"
                        sourceSize.width: surface.width
                        sourceSize.height: surface.height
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

                    transform: Translate {
                        id: shakeTranslate
                    }

                    Text {
                        id: dateText

                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
                        color: root.colorText
                        font.family: root.fontFamily
                        font.pixelSize: 25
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
                        font.weight: Font.Bold
                        renderType: Text.NativeRendering
                    }
                }

                // Hidden input must stay visible to hold keyboard focus.
                TextInput {
                    id: passwordBox

                    opacity: 0
                    width: 1
                    height: 1
                    focus: true
                    enabled: !root.unlockInProgress
                    echoMode: TextInput.Password
                    inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData

                    Component.onCompleted: forceActiveFocus()

                    onTextEdited: {
                        root.currentText = text;

                        if (!shakeLarge.running)
                            shakeSmall.restart();
                    }
                    onAccepted: root.tryUnlock()
                    Keys.onEscapePressed: root.currentText = ""

                    Connections {
                        target: root

                        function onCurrentTextChanged() {
                            if (passwordBox.text !== root.currentText)
                                passwordBox.text = root.currentText;
                        }

                        function onUnlockInProgressChanged() {
                            if (!root.unlockInProgress)
                                passwordBox.forceActiveFocus();
                        }
                    }
                }

                SequentialAnimation {
                    id: shakeSmall

                    NumberAnimation { target: shakeTranslate; property: "x"; to: -3; duration: 30; easing.type: Easing.OutQuad }
                    NumberAnimation { target: shakeTranslate; property: "x"; to: 3; duration: 55; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: shakeTranslate; property: "x"; to: 0; duration: 45; easing.type: Easing.OutQuad }
                }

                SequentialAnimation {
                    id: shakeLarge

                    NumberAnimation { target: shakeTranslate; property: "x"; to: -16; duration: 45; easing.type: Easing.OutQuad }
                    NumberAnimation { target: shakeTranslate; property: "x"; to: 16; duration: 75; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: shakeTranslate; property: "x"; to: -11; duration: 75; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: shakeTranslate; property: "x"; to: 8; duration: 75; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: shakeTranslate; property: "x"; to: -4; duration: 60; easing.type: Easing.OutQuad }
                    NumberAnimation { target: shakeTranslate; property: "x"; to: 0; duration: 60; easing.type: Easing.OutQuad }
                }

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
                    target: root

                    function onShowFailureChanged() {
                        if (!root.showFailure)
                            return;

                        shakeSmall.stop();
                        shakeLarge.restart();
                        colorFlash.restart();
                    }
                }

                Row {
                    id: powerRow
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 28
                    anchors.bottomMargin: 24
                    spacing: 8
                    width: implicitWidth
                    height: implicitHeight

                    PowerButton {
                        glyph: "\uf186"
                        label: "Sleep"
                        onActivated: root.runPowerAction("suspend")
                    }

                    PowerButton {
                        glyph: "\uf021"
                        label: "Restart"
                        onActivated: root.runPowerAction("reboot")
                    }

                    PowerButton {
                        glyph: "\uf011"
                        label: "Power off"
                        onActivated: root.runPowerAction("poweroff")
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "locker"

        // Quickshell 0.3 requires explicit types for IPC registration.
        function lock(): void {
            if (lock.locked)
                return;

            root.reset();
            lock.locked = true;
        }
    }
}
