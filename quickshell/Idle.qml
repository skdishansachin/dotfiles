import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Idle overlay styled like the lock screen; any input dismisses it.
Scope {
    id: root

    property real idleTimeout: 300
    property real lockGracePeriod: 60
    property string fontFamily: "Adwaita Sans"
    property color colorText: "#FFFFFF"

    IdleMonitor {
        id: idle
        timeout: root.idleTimeout
        respectInhibitors: true
    }

    Connections {
        target: idle

        function onIsIdleChanged() {
            if (idle.isIdle)
                lockTimer.restart();
            else
                lockTimer.stop();
        }
    }

    // Lock after the grace period unless input resets the idle monitor.
    Timer {
        id: lockTimer
        interval: root.lockGracePeriod * 1000
        repeat: false
        running: false
        onTriggered: lockProcess.running = true
    }

    Process {
        id: lockProcess
        command: ["quickshell", "ipc", "call", "locker", "lock"]
        running: false
    }

    PanelWindow {
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        visible: idle.isIdle
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        color: "#000000"

        Rectangle {
            id: surface
            anchors.fill: parent
            color: "#000000"

            SystemClock {
                id: clock
                precision: SystemClock.Minutes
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
                anchors.centerIn: parent
                spacing: 2

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
                    color: root.colorText
                    font.family: root.fontFamily
                    font.pixelSize: 25
                    font.weight: Font.Medium
                    renderType: Text.NativeRendering
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDateTime(clock.date, "h:mm")
                    color: root.colorText
                    font.family: root.fontFamily
                    font.pixelSize: 88
                    font.weight: Font.Medium
                    renderType: Text.NativeRendering
                }
            }
        }
    }
}
