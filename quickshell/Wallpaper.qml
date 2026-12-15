import QtQuick
import Quickshell
import Quickshell.Wayland

// Static wallpaper on the background layer; replace ~/Pictures/wallpaper.jpg to change it.
Scope {
    PanelWindow {
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        color: "#000000"

        Image {
            anchors.fill: parent
            source: "file://" + Quickshell.env("HOME") + "/Pictures/wallpaper.jpg"
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }
}
