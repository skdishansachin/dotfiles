import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Minimal application launcher. Toggle with: quickshell ipc call launcher toggle
Scope {
    id: root

    property color colorPrimary: "#BBBBBB"
    property color colorText: "#FFFFFF"
    property color colorBackground: "#000000"
    property color colorAccent: "#33CCFF"
    property color colorMuted: "#666666"
    property color colorCard: "#111111"
    property color colorBorder: "#2A2A2A"
    property color colorSelection: "#1D2A2E"
    property string fontFamily: "Adwaita Sans"

    property bool isOpen: false
    property string query: ""
    property int selectedIndex: -1
    property var apps: []

    readonly property int rowHeight: 34
    readonly property int maxVisibleRows: 6

    readonly property var results: {
        const search = root.query.trim().toLowerCase();
        if (search.length === 0)
            return root.apps;

        const tokens = search.split(/\s+/).filter(token => token.length > 0);
        const scored = [];

        for (const app of root.apps) {
            const score = root.scoreApp(app, search, tokens);
            if (score >= 0)
                scored.push({ app: app, score: score });
        }

        scored.sort((a, b) => b.score - a.score || a.app.name.localeCompare(b.app.name));
        return scored.map(item => item.app);
    }

    onResultsChanged: {
        root.selectedIndex = root.results.length > 0 ? 0 : -1;
        if (list)
            list.positionViewAtBeginning();
    }

    onIsOpenChanged: {
        if (root.isOpen) {
            root.refreshApps();
            root.query = "";
            root.selectedIndex = root.results.length > 0 ? 0 : -1;
            input.text = "";
            focusTimer.restart();
        } else {
            root.query = "";
        }
    }

    Component.onCompleted: root.refreshApps()

    Connections {
        target: DesktopEntries

        function onApplicationsChanged() {
            root.refreshApps();
        }
    }

    function open() {
        if (!root.isOpen)
            root.isOpen = true;
    }

    function close() {
        if (root.isOpen)
            root.isOpen = false;
    }

    function toggle() {
        if (root.isOpen)
            root.close();
        else
            root.open();
    }

    function refreshApps() {
        const source = DesktopEntries.applications.values;
        const entries = [];

        for (let i = 0; i < source.length; i++) {
            const entry = source[i];
            if (!entry || !entry.name || entry.noDisplay)
                continue;

            const searchParts = [entry.name];
            if (entry.genericName)
                searchParts.push(entry.genericName);
            if (entry.comment)
                searchParts.push(entry.comment);
            if (entry.keywords) {
                for (let k = 0; k < entry.keywords.length; k++) {
                    if (entry.keywords[k])
                        searchParts.push(entry.keywords[k]);
                }
            }

            entries.push({
                entry: entry,
                name: entry.name,
                nameLower: entry.name.toLowerCase(),
                searchText: searchParts.join(" ").toLowerCase()
            });
        }

        entries.sort((a, b) => a.name.localeCompare(b.name));
        root.apps = entries;
    }

    function fuzzyScore(haystack, needle) {
        if (needle.length === 0)
            return 0;
        if (haystack === needle)
            return 1000;
        if (haystack.startsWith(needle))
            return 800 - Math.min(haystack.length, 100);

        const index = haystack.indexOf(needle);
        if (index >= 0) {
            const boundary = index === 0 || /[\s._-]/.test(haystack[index - 1]);
            return (boundary ? 650 : 550) - index * 4 - Math.min(haystack.length, 100) * 0.5;
        }

        let pos = 0;
        let previous = -2;
        let score = 0;

        for (let i = 0; i < needle.length; i++) {
            const found = haystack.indexOf(needle[i], pos);
            if (found < 0)
                return -1;

            let bonus = 15;
            if (found === 0 || /[\s._-]/.test(haystack[found - 1]))
                bonus += 35;
            if (found === previous + 1)
                bonus += 20;
            score += bonus;
            previous = found;
            pos = found + 1;
        }

        return 100 + score - Math.min(haystack.length - needle.length, 80) * 0.5;
    }

    function scoreApp(app, search, tokens) {
        let total = 0;

        for (let i = 0; i < tokens.length; i++) {
            const token = tokens[i];
            let best = root.fuzzyScore(app.nameLower, token);
            const alt = root.fuzzyScore(app.searchText, token);
            if (alt >= 0) {
                const altScore = alt * 0.35;
                if (best < 0 || altScore > best)
                    best = altScore;
            }
            if (best < 0)
                return -1;
            total += best;
        }

        const fullNameScore = root.fuzzyScore(app.nameLower, search);
        if (fullNameScore > 0)
            total += fullNameScore * 0.25;

        return total;
    }

    function iconSource(entry) {
        const icon = entry && entry.icon ? String(entry.icon) : "";
        if (icon.length === 0)
            return Quickshell.iconPath("application-x-executable");
        if (icon.startsWith("/"))
            return "file://" + icon;
        return Quickshell.iconPath(icon, "application-x-executable");
    }

    function moveSelection(delta) {
        const count = root.results.length;
        if (count === 0)
            return;

        const next = Math.max(0, Math.min(count - 1, root.selectedIndex + delta));
        if (next === root.selectedIndex)
            return;

        root.selectedIndex = next;
        list.positionViewAtIndex(next, ListView.Contain);
    }

    function launchSelected() {
        if (root.selectedIndex < 0 || root.selectedIndex >= root.results.length)
            return;
        root.launchApp(root.results[root.selectedIndex]);
    }

    function launchApp(app) {
        if (!app || !app.entry)
            return;

        const entry = app.entry;
        const command = entry.command;
        if (!command || command.length === 0)
            return;

        const argv = [];
        for (let i = 0; i < command.length; i++)
            argv.push(String(command[i]));

        if (entry.runInTerminal)
            argv.unshift("alacritty", "-e");

        const context = { command: argv };
        if (entry.workingDirectory && String(entry.workingDirectory).length > 0)
            context.workingDirectory = String(entry.workingDirectory);

        Quickshell.execDetached(context);
        root.close();
    }

    Timer {
        id: focusTimer
        interval: 10
        repeat: false
        running: false
        onTriggered: {
            if (root.isOpen)
                input.forceActiveFocus();
        }
    }

    PanelWindow {
        id: window

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        visible: root.isOpen
        color: "transparent"

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "launcher"
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        onVisibleChanged: {
            if (visible)
                focusTimer.restart();
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }

        Item {
            id: layout
            anchors.fill: parent

            Rectangle {
                id: card
                readonly property int searchHeight: 46
                readonly property int listPadding: 4
                readonly property int visibleRows: Math.max(1, Math.min(root.results.length, root.maxVisibleRows))

                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.max(48, Math.min(160, layout.height * 0.14))
                width: Math.min(460, Math.max(260, layout.width - 32))
                height: searchHeight + 1 + visibleRows * root.rowHeight + listPadding * 2
                radius: 12
                color: root.colorCard
                border.width: 1
                border.color: root.colorBorder

                Behavior on height {
                    NumberAnimation {
                        duration: 120
                        easing.type: Easing.OutCubic
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: input.forceActiveFocus()
                }

                Item {
                    id: searchArea
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: card.searchHeight

                    Text {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text.length === 0
                        text: "Search applications"
                        color: root.colorMuted
                        font.family: root.fontFamily
                        font.pixelSize: 16
                    }

                    TextInput {
                        id: input
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        verticalAlignment: TextInput.AlignVCenter
                        color: root.colorText
                        selectionColor: root.colorAccent
                        selectedTextColor: root.colorBackground
                        font.family: root.fontFamily
                        font.pixelSize: 16
                        clip: true
                        selectByMouse: true
                        focus: root.isOpen
                        onTextEdited: root.query = text

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                event.accepted = true;
                                root.close();
                            } else if (event.key === Qt.Key_Up) {
                                event.accepted = true;
                                root.moveSelection(-1);
                            } else if (event.key === Qt.Key_Down) {
                                event.accepted = true;
                                root.moveSelection(1);
                            } else if (event.key === Qt.Key_Tab) {
                                event.accepted = true;
                                root.moveSelection(1);
                            } else if (event.key === Qt.Key_Backtab) {
                                event.accepted = true;
                                root.moveSelection(-1);
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                event.accepted = true;
                                root.launchSelected();
                            }
                        }
                    }
                }

                Rectangle {
                    id: divider
                    anchors.top: searchArea.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    height: 1
                    color: "#242424"
                }

                ListView {
                    id: list
                    anchors.top: divider.bottom
                    anchors.topMargin: card.listPadding
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: card.listPadding
                    clip: true
                    model: root.results
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index

                        width: list.width
                        height: root.rowHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            radius: 7
                            color: row.index === root.selectedIndex
                                ? root.colorSelection
                                : (hoverArea.containsMouse ? "#1A1A1A" : "transparent")

                            Behavior on color {
                                ColorAnimation { duration: 90 }
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            spacing: 10

                            Image {
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 20
                                Layout.alignment: Qt.AlignVCenter
                                source: root.iconSource(row.modelData.entry)
                                sourceSize.width: 40
                                sourceSize.height: 40
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true
                            }

                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.name
                                color: row.index === root.selectedIndex ? root.colorText : root.colorPrimary
                                font.family: root.fontFamily
                                font.pixelSize: 14
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                            }
                        }

                        MouseArea {
                            id: hoverArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.launchApp(row.modelData)
                            onEntered: root.selectedIndex = row.index
                        }
                    }
                }

                Text {
                    anchors.centerIn: list
                    visible: root.results.length === 0
                    text: "No applications found"
                    color: root.colorMuted
                    font.family: root.fontFamily
                    font.pixelSize: 14
                }
            }
        }
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            root.toggle();
        }

        function open(): void {
            root.open();
        }

        function close(): void {
            root.close();
        }
    }
}
