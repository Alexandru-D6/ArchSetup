pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

FocusScope {
    id: panel
    property string home: ""
    property string uiFont: "DejaVu Sans"
    property color surface: "#21161c"
    property color raised: "#35242c"
    property color ink: "#f9e2e8"
    property color accent: "#ffb1c8"
    property bool light: false
    property var appItems: []
    property var windowItems: []
    property var filePaths: []
    property string calculation: ""
    property string fileError: ""
    property bool searchingFiles: false
    property var iconSource: name => ""
    property var bindings: []
    property string keyboardOptions: ""
    property string loadError: ""
    property string scope: "All"
    property alias query: search.text
    readonly property var scopes: ["All", "Apps", "Files", "Actions"]
    property string selectedId: ""
    readonly property int selection: Math.max(0, results.findIndex(item => item.id === selectedId))
    readonly property var selected: results[selection]
    readonly property color secondaryInk: Qt.alpha(ink, 0.78)
    readonly property string emptyText: {
        if (scope === "Actions" && loadError) return loadError;
        if (scope === "Files" && !query.trim()) return "Search files and folders by name";
        if (searchingFiles) return "Searching files…";
        if (fileError) return fileError;
        return query.trim() ? "No results found" : "No results available";
    }
    implicitHeight: content.implicitHeight + 28
    signal dismissed()
    signal actionRequested(string action)
    signal appRequested(string id)
    signal fileRequested(string path)
    signal copyRequested(string value)

    // Bindings that require a focused client, a compositor mode or a physical
    // key remain visible as shortcut references.
    readonly property var runnableActions: [
        "terminal", "browser", "files", "code-editor", "text-editor", "office",
        "configuration", "settings", "notifications", "media", "overview",
        "task-manager", "clipboard", "emoji", "calculator", "audio", "network",
        "bluetooth", "color", "screenshot", "screenshot-full", "screenshot-monitor",
        "screenshot-save", "screenshot-region-save", "ocr",
        "record-region", "record-full", "record-full-audio", "record-stop", "theme", "theme-select",
        "wallpaper", "wallpaper-random", "dnd", "lock", "session", "poweroff"
    ]

    function normalize(text) {
        return text.toLowerCase().replace(/\+/g, " ").replace(/\s+/g, " ").trim();
    }
    function keyLabels(key) {
        const names = {
            super: "Super", ctrl: "Ctrl", alt: "Alt", shift: "Shift", return: "Enter",
            escape: "Esc", space: "Space", tab: "Tab", print: "Print", delete: "Delete",
            left: "←", right: "→", up: "↑", down: "↓", page_up: "Page Up", page_down: "Page Down",
            slash: "/", comma: ",", period: ".", minus: "−", equal: "=", bracketleft: "[", bracketright: "]",
            super_l: "Left Super", super_r: "Right Super", mouse_up: "Scroll up", mouse_down: "Scroll down",
            "mouse:272": "Left mouse", "mouse:273": "Right mouse", "mouse:275": "Mouse back"
        };
        return key.split("+").map(part => {
            const label = part.trim();
            return names[label.toLowerCase()] || label;
        });
    }
    function rank(item, needle, terms) {
        const title = normalize(item.title);
        const details = normalize(item.title + " " + item.detail + " " + (item.searchTerms || ""));
        const words = details.split(/[\s:]+/);
        if (!terms.every(term => term.length === 1 && item.kind === "action"
                              ? words.includes(term) : details.includes(term))) return -1;
        if (title === needle) return 30;
        if (title.startsWith(needle)) return 20;
        return title.includes(needle) ? 10 : 0;
    }
    readonly property var shortcutItems: {
        const items = bindings.slice();
        if (keyboardOptions.split(",").includes("grp:alt_shift_toggle"))
            items.push({key: "ALT + SHIFT", description: "Switch keyboard layout", category: "Input"});
        return items.map((binding, index) => {
            const keys = keyLabels(binding.key);
            const category = binding.category?.trim() || "Other";
            return {
                id: "shortcut:" + index, kind: "action", title: binding.description,
                detail: category, keys: keys, searchTerms: binding.key + " " + keys.join(" ") + " " + (binding.action || ""),
                target: runnableActions.includes(binding.action) ? binding.action : ""
            };
        });
    }
    readonly property var commandItems: [
        {target: "calculator", title: "Calculator", detail: "Applications"},
        {target: "office", title: "Office", detail: "Applications"},
        {target: "theme-select", title: "Color theme", detail: "Appearance"}
    ].filter(item => !bindings.some(binding => binding.action === item.target)).map(item => ({
        id: "command:" + item.target, kind: "action", title: item.title,
        detail: item.detail, target: item.target, searchTerms: item.target
    }))
    readonly property var fileItems: filePaths.map(path => {
        const directory = path.endsWith("/");
        const name = path.replace(/\/$/, "");
        const lastSlash = name.lastIndexOf("/");
        const parent = name.slice(0, lastSlash) || "/";
        return {
            id: "file:" + path, kind: "file", title: name.slice(lastSlash + 1).replace(/[\r\n]/g, " "),
            detail: (parent === home || parent.startsWith(home + "/") ? "~" + parent.slice(home.length) : parent)
                .replace(/[\r\n]/g, " "),
            icon: directory ? "folder" : "text-x-generic", target: path
        };
    })
    readonly property var results: {
        const needle = normalize(query);
        const terms = needle.split(" ").filter(Boolean);
        if (scope === "Files") return fileItems.slice().sort((a, b) => rank(b, needle, terms) - rank(a, needle, terms));
        if (scope === "All" && !query.trim()) return [];
        const actions = shortcutItems.concat(commandItems);
        const items = scope === "Apps" ? appItems : scope === "Actions" ? actions
            : appItems.concat(windowItems, actions, fileItems);
        let matches = !terms.length ? items : items.map(item => ({item: item, score: rank(item, needle, terms)}))
            .filter(match => match.score >= 0 || match.item.kind === "file")
            .sort((a, b) => b.score - a.score).map(match => match.item);
        if (scope === "Actions") {
            const categories = [...new Set(matches.map(item => item.detail))];
            const grouped = [];
            for (const category of categories) grouped.push(...matches.filter(item => item.detail === category));
            return grouped;
        }
        if (scope === "All") {
            // Each scope retains its full list, while the combined view avoids
            // filling the first screen with aliases for identical actions.
            const seen = new Set();
            matches = matches.filter(item => {
                if (item.kind !== "action") return true;
                if (seen.has(item.title)) return false;
                seen.add(item.title);
                return true;
            });
            if (calculation) matches.unshift({id: "calculation", kind: "calculation", title: calculation,
                detail: "Calculator result", icon: "accessories-calculator", target: calculation});
        }
        return matches;
    }

    function open(newScope) {
        search.clear();
        setScope(newScope);
    }
    function focusSearch() { search.forceActiveFocus(); }
    function resetSelection() {
        selectedId = "";
        list.positionViewAtBeginning();
    }
    function setScope(newScope) {
        scope = newScope;
        resetSelection();
        focusSearch();
    }
    function moveSelection(step) {
        if (results.length === 0) return;
        const index = Math.max(0, Math.min(results.length - 1, selection + step));
        selectedId = results[index].id;
        list.positionViewAtIndex(index, ListView.Contain);
    }
    function activate(item) {
        if (!item || !item.target) return;
        dismissed();
        if (item.kind === "app") {
            appRequested(item.target);
        } else if (item.kind === "window") {
            item.target.activate();
        } else if (item.kind === "action") {
            actionRequested(item.target);
        } else if (item.kind === "file") {
            fileRequested(item.target);
        } else if (item.kind === "calculation") {
            copyRequested(item.target);
        }
    }

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    PaletteBackground {
        anchors.fill: parent
        surface: panel.surface
        ink: panel.ink
        accent: panel.accent
        light: panel.light
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 14
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            spacing: 10
            Item {
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                Rectangle {
                    x: 4; y: 3; width: 15; height: 15; radius: 8
                    color: "transparent"; border.width: 2; border.color: panel.accent
                }
                Rectangle {
                    x: 17; y: 15; width: 8; height: 2; radius: 1
                    rotation: 45; transformOrigin: Item.Left; color: panel.accent
                }
            }
            TextField {
                id: search
                objectName: "desktop-search-input"
                Layout.fillWidth: true
                Layout.fillHeight: true
                padding: 2
                placeholderText: panel.scope === "Actions" ? "Search actions or keys"
                    : panel.scope === "Files" ? "Search files and folders"
                    : panel.scope === "Apps" ? "Search applications" : "Search your desktop"
                Accessible.name: placeholderText
                color: panel.ink
                placeholderTextColor: panel.secondaryInk
                selectionColor: panel.accent
                selectedTextColor: panel.surface
                font.family: panel.uiFont
                font.pixelSize: 22
                selectByMouse: true
                background: null
                onTextChanged: panel.resetSelection()
                onAccepted: panel.activate(panel.selected)
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) panel.dismissed();
                    else if (event.key === Qt.Key_Up) panel.moveSelection(-1);
                    else if (event.key === Qt.Key_Down) panel.moveSelection(1);
                    else if (event.key === Qt.Key_PageUp) panel.moveSelection(-6);
                    else if (event.key === Qt.Key_PageDown) panel.moveSelection(6);
                    else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                        const next = event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) ? -1 : 1;
                        const index = panel.scopes.indexOf(panel.scope) + next + panel.scopes.length;
                        panel.setScope(panel.scopes[index % panel.scopes.length]);
                    } else if ((event.modifiers & Qt.ControlModifier) && event.key >= Qt.Key_0 && event.key <= Qt.Key_3) {
                        panel.setScope(panel.scopes[event.key - Qt.Key_0]);
                    } else return;
                    event.accepted = true;
                }
            }
            Button {
                visible: search.text !== ""
                focusPolicy: Qt.NoFocus
                text: "Clear"
                onClicked: { search.clear(); panel.focusSearch(); }
                background: Rectangle { radius: 6; color: Qt.alpha(panel.raised, 0.68) }
                contentItem: Text { text: "Clear"; color: panel.ink; font.family: panel.uiFont; font.pixelSize: 12 }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: panel.scopes
                Button {
                    id: tab
                    required property string modelData
                    text: modelData
                    focusPolicy: Qt.NoFocus
                    checked: panel.scope === modelData
                    hoverEnabled: true
                    leftPadding: 13; rightPadding: 13
                    onClicked: panel.setScope(modelData)
                    background: Rectangle {
                        radius: 9
                        color: Qt.alpha(tab.checked ? panel.accent : panel.raised, tab.checked ? 0.25 : tab.hovered ? 0.8 : 0.55)
                        border.width: tab.checked ? 1 : 0
                        border.color: Qt.alpha(panel.accent, 0.66)
                    }
                    contentItem: Text {
                        text: tab.text
                        color: panel.ink
                        font.family: panel.uiFont
                        font.pixelSize: 13
                        font.bold: tab.checked
                    }
                }
            }
            Item { Layout.fillWidth: true }
        }

        ListView {
            id: list
            objectName: "desktop-search-results"
            readonly property bool grouped: panel.scope === "Actions"
            readonly property int rowHeight: grouped ? 44 : 54
            readonly property int headingHeight: 24
            readonly property int headingCount: grouped ? new Set(panel.results.map(item => item.detail)).size : 0
            Layout.fillWidth: true
            Layout.preferredHeight: grouped
                ? Math.min(count * rowHeight + headingCount * headingHeight, 378,
                    Math.max(rowHeight + headingHeight, panel.parent.height - 184))
                : rowHeight * Math.min(count, Math.max(1, Math.floor((panel.parent.height - 184) / rowHeight)), 7)
            visible: count > 0
            clip: true
            model: panel.results
            currentIndex: panel.selection
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            section.property: grouped ? "detail" : ""
            section.delegate: RowLayout {
                id: categoryHeading
                required property string section
                width: list.width - 9
                height: list.headingHeight
                spacing: 9

                Text {
                    Layout.leftMargin: 7
                    Layout.maximumWidth: categoryHeading.width - 16
                    text: categoryHeading.section
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.family: panel.uiFont
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: panel.secondaryInk
                    Accessible.role: Accessible.Heading
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Qt.alpha(panel.ink, 0.18)
                }
            }
            delegate: ItemDelegate {
                id: result
                required property var modelData
                required property int index
                width: ListView.view.width - 9
                height: list.rowHeight
                focusPolicy: Qt.NoFocus
                hoverEnabled: true
                highlighted: index === panel.selection
                Accessible.name: modelData.title + ", " + modelData.detail + (modelData.keys ? ", " + modelData.keys.join(" + ") : "")
                onClicked: {
                    panel.selectedId = modelData.id;
                    panel.activate(modelData);
                }
                background: Rectangle {
                    anchors.topMargin: 2; anchors.bottomMargin: 2
                    radius: 10
                    color: result.highlighted ? Qt.alpha(panel.accent, 0.22)
                        : result.hovered ? Qt.alpha(panel.raised, 0.68) : "transparent"
                }
                contentItem: RowLayout {
                    spacing: 9
                    Rectangle {
                        Layout.preferredWidth: 29
                        Layout.preferredHeight: 29
                        radius: 8
                        color: Qt.alpha(panel.raised, 0.7)
                        Image {
                            id: icon
                            anchors.centerIn: parent
                            width: 21; height: 21
                            sourceSize.width: 21; sourceSize.height: 21
                            source: result.modelData.icon ? panel.iconSource(result.modelData.icon) : ""
                            asynchronous: true
                        }
                        Text {
                            visible: icon.status !== Image.Ready
                            anchors.centerIn: parent
                            text: result.modelData.kind === "action" ? "↗" : result.modelData.title.charAt(0).toUpperCase()
                            color: panel.accent; font.family: panel.uiFont; font.pixelSize: 15
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            Layout.fillWidth: true
                            text: result.modelData.title; textFormat: Text.PlainText
                            elide: Text.ElideRight; color: panel.ink
                            font.family: panel.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: !list.grouped
                            text: result.modelData.detail; textFormat: Text.PlainText
                            elide: Text.ElideLeft; color: panel.secondaryInk
                            font.family: panel.uiFont; font.pixelSize: 11
                        }
                    }
                    Rectangle {
                        visible: !!result.modelData.keys
                        Layout.maximumWidth: result.width * 0.54
                        implicitWidth: keyCap.implicitWidth + 14
                        implicitHeight: 24
                        radius: 6
                        color: Qt.alpha(panel.raised, 0.8)
                        Text {
                            id: keyCap
                            anchors.fill: parent
                            anchors.leftMargin: 7; anchors.rightMargin: 7
                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                            text: result.modelData.keys ? result.modelData.keys.join(" + ") : ""
                            textFormat: Text.PlainText; elide: Text.ElideRight
                            color: panel.ink; font.family: panel.uiFont; font.pixelSize: 11
                        }
                    }
                }
            }
        }

        Text {
            visible: !list.count && (panel.scope !== "All" || panel.query.trim() !== "")
            Layout.fillWidth: true
            Layout.leftMargin: 5
            Layout.preferredHeight: 37
            verticalAlignment: Text.AlignVCenter
            text: panel.emptyText; color: panel.secondaryInk
            font.family: panel.uiFont; font.pixelSize: 13
            elide: Text.ElideRight
        }

        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.alpha(panel.accent, 0.23) }
        Text {
            Layout.fillWidth: true
            Layout.leftMargin: 5
            text: panel.scope === "Actions" && panel.loadError && list.count ? panel.loadError
                : panel.selected?.kind === "calculation" ? "Enter to copy   ·   Esc to close"
                : panel.selected?.kind === "action" && panel.selected.target ? "↑ ↓ Select   ·   Enter to run   ·   Tab to change scope"
                : panel.selected?.target ? "↑ ↓ Select   ·   Enter to open   ·   Tab to change scope"
                : panel.selected?.kind === "action" ? "↑ ↓ Select   ·   Tab to change scope   ·   Esc to close"
                : "Tab to change scope   ·   Esc to close"
            color: panel.secondaryInk
            font.family: panel.uiFont; font.pixelSize: 11
            elide: Text.ElideRight
        }
    }
}
