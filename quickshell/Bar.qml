import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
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

    // Niri state mirrored from its event stream.
    property string niriSocket: Quickshell.env("NIRI_SOCKET") || ""
    property var workspaces: []
    property var windows: []
    // Actions use a separate socket; the event stream is read-only.
    property var actionQueue: []

    readonly property var activeWorkspace: root.workspaces.find(ws => ws.is_focused) ?? null

    readonly property var activeWindows: {
        const workspace = root.activeWorkspace;
        if (!workspace)
            return [];
        return root.windows
            .filter(window => window.workspace_id === workspace.id)
            .sort((a, b) => a.id - b.id);
    }

    // Niri can reuse workspace indices across outputs; prefer the focused one.
    readonly property var workspacesByIndex: {
        const byIndex = {};
        for (const workspace of root.workspaces) {
            const existing = byIndex[workspace.idx];
            if (!existing || workspace.is_focused)
                byIndex[workspace.idx] = workspace;
        }
        return Object.keys(byIndex)
            .map(key => byIndex[key])
            .sort((a, b) => a.idx - b.idx);
    }

    readonly property var wifiDevice: Networking.devices.values.find(d => d.connected && d.name.startsWith("wl")) ?? null
    readonly property var wiredDevice: Networking.devices.values.find(d => d.connected && !d.name.startsWith("wl")) ?? null
    readonly property var linkDevice: wifiDevice ?? wiredDevice
    readonly property string networkName: linkDevice?.networks.values.find(n => n.connected)?.name ?? "?"

    property int volume: Math.round((Pipewire.defaultAudioSink?.audio?.volume ?? 0) * 100)
    property bool isMuted: Pipewire.defaultAudioSink?.audio?.muted ?? false
    property int brightness: 0
    property bool backlightReady: false

    readonly property var visibleWindows: root.activeWindows.slice(0, root.maxWindows)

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
        for (const workspace of root.workspacesByIndex) {
            const isActive = workspace.is_focused === true;
            const hasWindows = isActive && root.visibleWindows.length > 0;

            segments.push({
                text: isActive ? `( ${root.toRoman(workspace.idx)} )` : root.toRoman(workspace.idx),
                active: isActive,
                focused: false,
                workspaceIndex: isActive ? null : workspace.idx,
                leadingGap: first ? 0 : root.spacingWorkspace,
                trailingGap: hasWindows ? root.spacingIconText : 0
            });
            first = false;

            if (!isActive)
                continue;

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

            if (root.activeWindows.length > root.maxWindows)
                segments.push({
                    text: " ...", active: false, focused: false,
                    workspaceIndex: null, leadingGap: 0, trailingGap: 0
                });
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

    function handleNiriEvent(line) {
        if (!line)
            return;

        const text = String(line).trim();
        if (text.length === 0)
            return;

        let event;
        try {
            event = JSON.parse(text);
        } catch (e) {
            return;
        }
        if (!event || typeof event !== "object")
            return;

        if (event.WorkspacesChanged) {
            root.workspaces = event.WorkspacesChanged.workspaces ?? [];
            return;
        }

        if (event.WindowsChanged) {
            root.windows = event.WindowsChanged.windows ?? [];
            return;
        }

        if (event.WorkspaceActivated) {
            const changed = event.WorkspaceActivated;
            root.workspaces = root.workspaces.map(workspace => {
                const next = Object.assign({}, workspace);
                if (changed.focused) {
                    next.is_focused = workspace.id === changed.id;
                    if (workspace.id === changed.id)
                        next.is_active = true;
                }
                return next;
            });
            return;
        }

        if (event.WindowOpenedOrChanged) {
            const window = event.WindowOpenedOrChanged.window;
            if (!window)
                return;

            let next = root.windows.filter(existing => existing.id !== window.id);
            if (window.is_focused)
                next = next.map(existing => Object.assign({}, existing, { is_focused: false }));
            next.push(window);
            root.windows = next;
            return;
        }

        if (event.WindowClosed) {
            const id = event.WindowClosed.id;
            root.windows = root.windows.filter(window => window.id !== id);
            return;
        }

        if (event.WindowFocusChanged) {
            const id = event.WindowFocusChanged.id;
            root.windows = root.windows.map(window =>
                Object.assign({}, window, { is_focused: window.id === id }));
        }
    }

    function focusWorkspace(index) {
        root.sendAction({ FocusWorkspace: { reference: { Index: index } } });
    }

    function sendAction(action) {
        const line = JSON.stringify({ Action: action }) + "\n";
        if (actionSocket.connected) {
            actionSocket.write(line);
            actionSocket.flush();
        } else {
            root.actionQueue = root.actionQueue.concat([line]);
            actionSocket.connected = true;
        }
    }

    function flushActions() {
        if (!actionSocket.connected || root.actionQueue.length === 0)
            return;

        const queued = root.actionQueue;
        root.actionQueue = [];
        for (const line of queued)
            actionSocket.write(line);
        actionSocket.flush();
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

    Socket {
        id: eventSocket
        path: root.niriSocket
        connected: false

        parser: SplitParser {
            onRead: line => root.handleNiriEvent(line)
        }

        onConnectedChanged: {
            if (connected) {
                eventSocket.write("\"EventStream\"\n");
                eventSocket.flush();
            } else {
                // Force the target state to false so the retry below always reconnects.
                eventSocket.connected = false;
                reconnectTimer.restart();
            }
        }

        onError: {
            eventSocket.connected = false;
            reconnectTimer.restart();
        }
    }

    Socket {
        id: actionSocket
        path: root.niriSocket
        connected: false

        parser: SplitParser {
            onRead: line => {}
        }

        onConnectedChanged: {
            if (connected)
                root.flushActions();
        }

        onError: {
            actionSocket.connected = false;
            if (root.actionQueue.length > 0)
                actionRetryTimer.restart();
        }
    }

    Timer {
        id: actionRetryTimer
        interval: 500
        repeat: false
        running: false
        onTriggered: {
            if (root.actionQueue.length > 0 && root.niriSocket.length > 0)
                actionSocket.connected = true;
        }
    }

    Timer {
        id: reconnectTimer
        interval: 500
        repeat: false
        running: false
        onTriggered: {
            if (root.niriSocket.length > 0)
                eventSocket.connected = true;
        }
    }

    Component.onCompleted: {
        if (root.niriSocket.length > 0)
            eventSocket.connected = true;
    }

    component StatusBlock: RowLayout {
        property string icon
        property string value
        property int maxValueWidth: 0

        spacing: root.spacingIconText

        Text {
            text: icon
            color: root.colorPrimary
            font.family: root.fontFamily
            font.pixelSize: root.fontSize
            Layout.preferredWidth: root.statusIconWidth
            horizontalAlignment: Text.AlignHCenter
        }

        Text {
            text: value
            color: root.colorPrimary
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
                            root.focusWorkspace(modelData.workspaceIndex);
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
        }
    }
}
