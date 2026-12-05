pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

FocusScope {
    id: picker
    property string uiFont: "DejaVu Sans"
    property color surface: "#21161c"
    property color raised: "#35242c"
    property color ink: "#f9e2e8"
    property color accent: "#ffb1c8"
    property bool light: false
    property string loadError: ""
    property var groups: []
    property int category: 0
    property int selection: 0
    property alias query: search.text
    readonly property string emojiFont: "Noto Color Emoji"
    readonly property color secondaryInk: Qt.alpha(ink, 0.78)
    readonly property var categories: [{name: "All emoji", icon: "▦"}].concat(groups)
    readonly property var allEmojis: groups.reduce((emojis, group) => emojis.concat(group.emojis), [])
    readonly property var results: {
        const emojis = category === 0 ? allEmojis : categories[category]?.emojis || [];
        const needle = normalize(query).trim().replace(/\s+/g, " ");
        if (!needle) return emojis;

        const terms = needle.split(" ");
        const exact = [];
        const startsWith = [];
        const rest = [];
        for (const emoji of emojis) {
            if (emoji.searchGlyph === needle || emoji.searchName === needle) exact.push(emoji);
            else if (emoji.searchName.startsWith(needle)) startsWith.push(emoji);
            else if (terms.every(term => emoji.searchName.includes(term))) rest.push(emoji);
        }
        return exact.concat(startsWith, rest);
    }
    readonly property var selected: results[selection]
    signal dismissed()
    signal copyRequested(string value)
    implicitWidth: 570
    implicitHeight: 432

    function normalize(value) {
        return value.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f\ufe0f]/g, "");
    }
    function loadCatalog(data) {
        const icons = {
            "Smileys & Emotion": "😀", "People & Body": "👍", "Component": "🦱",
            "Animals & Nature": "🐻", "Food & Drink": "🍎", "Travel & Places": "🚀",
            "Activities": "⚽", "Objects": "💡", "Symbols": "❤️", "Flags": "🏁"
        };
        const parsed = [];
        let group = null;
        // https://www.unicode.org/Public/18.0.0/emoji/emoji-test.txt
        // Unicode's RGI set includes fully qualified sequences and standalone
        // components. The other rows duplicate those sequences without VS16.
        const entry = /^[\dA-F ]+;\s*(?:fully-qualified|component)\s*# (\S+) E[\d.]+ (.+)$/;
        for (const line of data.split(/\r?\n/)) {
            if (line.startsWith("# group: ")) {
                const name = line.slice(9);
                group = {name: name === "Component" ? "Skin tones & hair" : name, icon: icons[name], emojis: []};
                parsed.push(group);
                continue;
            }
            const match = group && line.match(entry);
            if (!match) continue;
            const [, glyph, name] = match;
            if (!group.icon) group.icon = glyph;
            group.emojis.push({glyph: glyph, name: name, searchGlyph: normalize(glyph), searchName: normalize(name)});
        }
        category = 0;
        groups = parsed.filter(group => group.emojis.length > 0);
        loadError = groups.length ? "" : "Emoji catalog is unavailable";
    }
    function reset() {
        category = 0;
        search.clear();
        resetSelection();
    }
    function focusSearch() { search.forceActiveFocus(); }
    function resetSelection() {
        selection = 0;
        grid.positionViewAtBeginning();
    }
    function setCategory(index) {
        category = (index + categories.length) % categories.length;
        focusSearch();
    }
    function moveSelection(step) {
        if (!results.length) return;
        selection = Math.max(0, Math.min(results.length - 1, selection + step));
        grid.positionViewAtIndex(selection, GridView.Contain);
    }
    function copy(emoji) {
        if (!emoji) return;
        dismissed();
        copyRequested(emoji.glyph);
    }

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    PaletteBackground {
        anchors.fill: parent
        surface: picker.surface
        ink: picker.ink
        accent: picker.accent
        light: picker.light
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 42
            spacing: 10
            Item {
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                Rectangle {
                    x: 4; y: 3; width: 15; height: 15; radius: 8
                    color: "transparent"; border.width: 2; border.color: picker.accent
                }
                Rectangle {
                    x: 17; y: 15; width: 8; height: 2; radius: 1
                    rotation: 45; transformOrigin: Item.Left; color: picker.accent
                }
            }
            TextField {
                id: search
                objectName: "emoji-search-input"
                Layout.fillWidth: true
                Layout.fillHeight: true
                padding: 2
                placeholderText: "Search emoji"
                Accessible.name: placeholderText
                color: picker.ink
                placeholderTextColor: picker.secondaryInk
                selectionColor: picker.accent
                selectedTextColor: picker.surface
                font.family: picker.uiFont
                font.pixelSize: 22
                selectByMouse: true
                background: null
                onAccepted: picker.copy(picker.selected)
                Keys.onPressed: event => {
                    const modifiers = event.modifiers & ~Qt.KeypadModifier;
                    if (event.key === Qt.Key_Escape) picker.dismissed();
                    else if (event.key === Qt.Key_Up) picker.moveSelection(-grid.columns);
                    else if (event.key === Qt.Key_Down) picker.moveSelection(grid.columns);
                    else if (event.key === Qt.Key_PageUp) picker.moveSelection(-grid.pageSize);
                    else if (event.key === Qt.Key_PageDown) picker.moveSelection(grid.pageSize);
                    else if ((event.key === Qt.Key_Left || event.key === Qt.Key_Right)
                             && (modifiers === Qt.NoModifier || modifiers === Qt.AltModifier)) {
                        picker.moveSelection(event.key === Qt.Key_Left ? -1 : 1);
                    } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                        const previous = event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier);
                        picker.setCategory(picker.category + (previous ? -1 : 1));
                    } else return;
                    event.accepted = true;
                }
            }
            Button {
                visible: search.text !== ""
                focusPolicy: Qt.NoFocus
                text: "Clear"
                onClicked: { search.clear(); picker.focusSearch(); }
                background: Rectangle { radius: 6; color: Qt.alpha(picker.raised, 0.68) }
                contentItem: Text { text: "Clear"; color: picker.ink; font.family: picker.uiFont; font.pixelSize: 12 }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 34
            spacing: 4
            Repeater {
                model: picker.categories
                Button {
                    id: tab
                    required property var modelData
                    required property int index
                    objectName: "emoji-category-" + index
                    implicitWidth: 42
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: 34
                    padding: 0
                    text: modelData.name
                    focusPolicy: Qt.NoFocus
                    checked: picker.category === index
                    hoverEnabled: true
                    Accessible.name: text
                    onClicked: picker.setCategory(index)
                    ToolTip.visible: hovered
                    ToolTip.delay: 450
                    ToolTip.text: text
                    background: Rectangle {
                        radius: 9
                        color: Qt.alpha(tab.checked ? picker.accent : picker.raised, tab.checked ? 0.25 : tab.hovered ? 0.80 : 0.55)
                        border.width: tab.checked ? 1 : 0
                        border.color: Qt.alpha(picker.accent, 0.66)
                    }
                    contentItem: Text {
                        text: tab.modelData.icon
                        font.family: tab.index === 0 ? picker.uiFont : picker.emojiFont
                        font.pixelSize: Math.max(1, Math.min(20, tab.width - 2))
                        color: picker.ink
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            GridView {
                id: grid
                objectName: "emoji-results"
                anchors.fill: parent
                anchors.rightMargin: 9
                readonly property int columns: Math.max(1, Math.floor(width / 46))
                readonly property int pageSize: columns * Math.max(1, Math.floor(height / cellHeight))
                cellWidth: Math.max(1, Math.floor(width / columns))
                cellHeight: 46
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: picker.results
                currentIndex: picker.selection
                onModelChanged: picker.resetSelection()
                ScrollBar.vertical: ScrollBar {
                    parent: grid.parent
                    anchors { top: grid.top; bottom: grid.bottom; right: parent.right }
                    policy: ScrollBar.AsNeeded
                }
                delegate: ItemDelegate {
                    id: button
                    required property var modelData
                    required property int index
                    width: grid.cellWidth
                    height: grid.cellHeight
                    padding: 0
                    focusPolicy: Qt.NoFocus
                    hoverEnabled: true
                    highlighted: index === picker.selection
                    Accessible.name: modelData.name
                    onClicked: picker.copy(modelData)
                    ToolTip.visible: hovered
                    ToolTip.delay: 450
                    ToolTip.text: modelData.name
                    background: Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 9
                        color: button.highlighted ? Qt.alpha(picker.accent, 0.24)
                            : button.hovered ? Qt.alpha(picker.raised, 0.8) : "transparent"
                    }
                    contentItem: Text {
                        text: button.modelData.glyph
                        textFormat: Text.PlainText
                        color: picker.ink
                        font.family: picker.emojiFont
                        font.pixelSize: 26
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
            Text {
                anchors.centerIn: parent
                visible: grid.count === 0
                text: picker.loadError || (picker.groups.length ? "No emoji found" : "Loading emoji…")
                color: picker.secondaryInk
                font.family: picker.uiFont
                font.pixelSize: 14
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Text {
                Layout.fillWidth: true
                text: picker.selected?.name || ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: picker.ink
                font.family: picker.uiFont
                font.pixelSize: 13
            }
            Text {
                text: "Enter to copy"
                visible: !!picker.selected
                color: picker.secondaryInk
                font.family: picker.uiFont
                font.pixelSize: 12
            }
        }
    }
}
