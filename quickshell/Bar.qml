import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland

PanelWindow {
    id: root

    property color colorPrimary: "#BBBBBB"
    property color colorBackground: "#000000"
    property real barOpacity: 1
    property color colorAccent: "#33CCFF"
    property string fontFamily: "Iosevka Nerd Font Thin"
    property int fontSize: 13
    property int barHeight: 30
    property int barMarginHorizontal: 13
    property int spacingWorkspace: 17
    property int spacingStatusBlock: 17
    property int spacingIconText: 7
    property int statusIconWidth: 16

    property int maxWindows: 3
    property int titleMaxLength: 20
    property int titleHeadLength: 5
    property int titleTailLength: 15

    anchors {
        top: false
        bottom: true
        left: true
        right: true
    }

    implicitHeight: barHeight
    color: Qt.rgba(colorBackground.r, colorBackground.g, colorBackground.b, root.barOpacity)

    readonly property var wifiDevice: Networking.devices.values.find(d => d.connected && d.name.startsWith("wl")) ?? null
    readonly property var wiredDevice: Networking.devices.values.find(d => d.connected && !d.name.startsWith("wl")) ?? null
    readonly property var linkDevice: wifiDevice ?? wiredDevice
    readonly property string networkName: linkDevice?.networks.values.find(n => n.connected)?.name ?? "?"

    property int volume: Math.round((Pipewire.defaultAudioSink?.audio?.volume ?? 0) * 100)
    property bool isMuted: Pipewire.defaultAudioSink?.audio?.muted ?? false
    property int brightness: 0
    property bool backlightReady: false
    readonly property var battery: UPower.displayDevice
    readonly property int batteryPercent: root.battery.ready ? Math.round(root.battery.percentage) : 0
    readonly property bool batteryCharging: root.battery.ready
        && (root.battery.state === UPowerDeviceState.Charging || root.battery.state === UPowerDeviceState.PendingCharge)
    readonly property string batteryIcon: {
        if (!root.battery.ready)
            return "\uf244";
        if (root.batteryCharging)
            return "\uf0e7";
        if (root.batteryPercent >= 80)
            return "\uf240";
        if (root.batteryPercent >= 60)
            return "\uf241";
        if (root.batteryPercent >= 40)
            return "\uf242";
        if (root.batteryPercent >= 20)
            return "\uf243";
        return "\uf244";
    }
    readonly property color batteryColor: root.battery.ready && !root.batteryCharging && root.batteryPercent < 20
        ? "#FF5555" : root.colorPrimary

    readonly property var visibleWindows: Niri.activeWindows.slice(0, root.maxWindows)

    function toRoman(num) {
        const map = [[10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]];
        let result = "";
        for (const [value, symbol] of map) {
            while (num >= value) {
                result += symbol;
                num -= value;
            }
        }
        return result;
    }

    readonly property var barSegments: {
        const segments = [];

        let first = true;
        for (const workspace of Niri.workspacesByIndex) {
            const isActive = workspace.is_focused === true;
            const hasWindows = root.visibleWindows.length > 0;

            if (isActive) {
                segments.push({
                    text: `( ${root.toRoman(workspace.idx)}`,
                    active: true,
                    focused: false,
                    workspaceIndex: null,
                    leadingGap: first ? 0 : root.spacingWorkspace,
                    trailingGap: root.spacingIconText
                });
                first = false;

                if (!hasWindows) {
                    segments.push({
                        text: "empty workspace",
                        active: false,
                        focused: false,
                        workspaceIndex: null,
                        leadingGap: 0,
                        trailingGap: 0
                    });
                } else {
                    root.visibleWindows.forEach((window, index) => {
                        if (index > 0)
                            segments.push({
                                text: " | ", active: false, focused: false,
                                workspaceIndex: null, leadingGap: 0, trailingGap: 0
                            });
                        segments.push({
                            text: root.windowLabel(window),
                            active: false,
                            focused: window.is_focused === true,
                            workspaceIndex: null,
                            leadingGap: 0,
                            trailingGap: 0
                        });
                    });

                    if (Niri.activeWindows.length > root.maxWindows)
                        segments.push({
                            text: " ...", active: false, focused: false,
                            workspaceIndex: null, leadingGap: 0, trailingGap: 0
                        });
                }

                segments.push({
                    text: " )",
                    active: true,
                    focused: false,
                    workspaceIndex: null,
                    leadingGap: 0,
                    trailingGap: 0
                });
                continue;
            }

            segments.push({
                text: root.toRoman(workspace.idx),
                active: false,
                focused: false,
                workspaceIndex: workspace.idx,
                leadingGap: first ? 0 : root.spacingWorkspace,
                trailingGap: 0
            });
            first = false;
        }

        return segments;
    }

    function prettyAppName(appId) {
        if (!appId)
            return "";

        let id = String(appId);
        if (id.toLowerCase().endsWith(".desktop"))
            id = id.slice(0, -8);

        // Reverse-DNS ids use their final component, skipping generic suffixes.
        const parts = id.split(".").filter(part => part.length > 0);
        const generic = ["client", "app", "application", "desktop", "launcher", "main"];
        let index = parts.length - 1;
        if (index > 0 && generic.includes(parts[index].toLowerCase()))
            index -= 1;
        let name = index >= 0 ? parts[index] : id;
        if (!name)
            name = id;

        return name.charAt(0).toUpperCase() + name.slice(1);
    }

    function truncateTitle(title) {
        if (title === null || title === undefined)
            return "";

        const text = String(title);
        if (text.length <= root.titleMaxLength)
            return text;

        return text.substring(0, root.titleHeadLength)
            + "..."
            + text.substring(text.length - root.titleTailLength);
    }

    function windowLabel(window) {
        const app = root.prettyAppName(window.app_id);
        const title = root.truncateTitle(window.title);
        if (!title)
            return app;
        if (!app)
            return title;
        return `${app}: ${title}`;
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }

    Process {
        id: backlightMonitor
        command: ["backlightctl", "monitor"]
        running: true

        stdout: SplitParser {
            onRead: data => {
                if (!data) return;
                const parts = data.split(",");
                if (parts.length < 4) return;
                root.brightness = parseInt(parts[3]);
                root.backlightReady = true;
            }
        }

        onExited: backlightMonitor.running = true
    }

    component StatusBlock: RowLayout {
        property string icon
        property string value
        property int maxValueWidth: 0
        property color textColor: root.colorPrimary

        spacing: root.spacingIconText

        Text {
            text: icon
            color: textColor
            font.family: root.fontFamily
            font.pixelSize: root.fontSize
            Layout.preferredWidth: root.statusIconWidth
            horizontalAlignment: Text.AlignHCenter
        }

        Text {
            text: value
            color: textColor
            font.family: root.fontFamily
            font.pixelSize: root.fontSize
            elide: Text.ElideRight
            Layout.maximumWidth: maxValueWidth > 0 ? maxValueWidth : implicitWidth
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: root.barMarginHorizontal
        anchors.rightMargin: root.barMarginHorizontal
        spacing: 0

        Repeater {
            model: root.barSegments

            Text {
                required property var modelData
                text: modelData.text
                color: (modelData.active || modelData.focused) ? root.colorAccent : root.colorPrimary
                font.family: root.fontFamily
                font.pixelSize: root.fontSize
                Layout.leftMargin: modelData.leadingGap
                Layout.rightMargin: modelData.trailingGap

                MouseArea {
                    anchors.fill: parent
                    enabled: modelData.workspaceIndex !== null && modelData.workspaceIndex !== undefined
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (modelData.workspaceIndex !== null && modelData.workspaceIndex !== undefined)
                            Niri.focusWorkspace(modelData.workspaceIndex);
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        RowLayout {
            spacing: root.spacingStatusBlock

            StatusBlock {
                icon: "\uf017"
                value: Qt.formatDateTime(clock.date, "hh:mm AP")
            }

            StatusBlock {
                icon: "\uf073"
                value: Qt.formatDateTime(clock.date, "yyyy-MM-dd")
            }

            StatusBlock {
                icon: root.isMuted ? "\uf026" : "\uf028"
                value: `${root.volume}%`
            }

            StatusBlock {
                icon: "\uf1eb"
                value: root.networkName
                maxValueWidth: 160
            }

            StatusBlock {
                icon: "\uf185"
                value: root.backlightReady ? `${root.brightness}%` : "?%"
            }

            StatusBlock {
                icon: root.batteryIcon
                value: root.battery.ready ? `${root.batteryPercent}%` : "?%"
                textColor: root.batteryColor
            }
        }
    }
}
