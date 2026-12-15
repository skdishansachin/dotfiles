pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Niri IPC/state layer consumed by Bar.qml.
Singleton {
    id: root

    readonly property string socketPath: Quickshell.env("NIRI_SOCKET") || ""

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

    function handleEvent(line) {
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

    Socket {
        id: eventSocket
        path: root.socketPath
        connected: false

        parser: SplitParser {
            onRead: line => root.handleEvent(line)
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
        path: root.socketPath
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
            if (root.actionQueue.length > 0 && root.socketPath.length > 0)
                actionSocket.connected = true;
        }
    }

    Timer {
        id: reconnectTimer
        interval: 500
        repeat: false
        running: false
        onTriggered: {
            if (root.socketPath.length > 0)
                eventSocket.connected = true;
        }
    }

    Component.onCompleted: {
        if (root.socketPath.length > 0)
            eventSocket.connected = true;
    }
}
