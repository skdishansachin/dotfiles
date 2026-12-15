import QtQuick
import Quickshell
import Quickshell.Wayland

// Static wallpaper drawn on the background layer. Change the image by
// replacing ~/Pictures/wallpaper.jpg or editing the source below.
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
