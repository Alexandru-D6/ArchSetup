pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

FocusScope {
    id: menu
    required property var entries
    required property var theme
    required property string uiFont
    signal selected(string entryId)
    signal cancelled()

    readonly property int textHeight: 24
    readonly property int thumbnailWidth: 256
    readonly property int thumbnailHeight: 192
    readonly property int gap: 6
    readonly property int columns: Math.max(1, Math.floor((list.width + gap) / (thumbnailWidth + gap)))
    property int selectedRow: 0
    property int selectedColumn: 0
    readonly property var rows: {
        const terms = search.text.toLowerCase().trim().split(/\s+/).filter(Boolean);
        const groups = [];
        const history = entries.concat([{id: "clear", label: "Clear history", thumbnail: ""}]);
        let images = null;
        for (const entry of history) {
            const text = entry.thumbnail ? "image" : entry.label.toLowerCase();
            if (!terms.every(term => text.includes(term))) {
                if (!entry.thumbnail) images = null;
                continue;
            }
            if (entry.thumbnail) {
                if (!images || images.length === columns) groups.push(images = []);
                images.push(entry);
            } else {
                images = null;
                groups.push([entry]);
            }
        }
        return groups;
    }
    implicitWidth: 840
    implicitHeight: 70 + Math.min(660, Math.max(textHeight,
        rows.reduce((height, row) => height + (row[0].thumbnail ? thumbnailHeight + gap : textHeight), 0)))

    onRowsChanged: {
        selectedRow = 0;
        selectedColumn = 0;
        list.positionViewAtBeginning();
    }
    function focusSearch() { search.forceActiveFocus(); }

    PaletteBackground {
        anchors.fill: parent
        surface: menu.theme.surface
        ink: menu.theme.ink
        accent: menu.theme.accent
        light: menu.theme.light !== false
    }
    SessionIcon {
        anchors { left: parent.left; leftMargin: 15; verticalCenter: search.verticalCenter }
        name: "search"
        width: 25
        height: 25
        color: menu.theme.accent
    }
    TextField {
        id: search
        objectName: "clipboard-search"
        anchors { left: parent.left; leftMargin: 48; right: parent.right; rightMargin: 14; top: parent.top; topMargin: 10 }
        height: 42
        padding: 2
        font.family: menu.uiFont
        font.pixelSize: 22
        placeholderText: "Search clipboard"
        placeholderTextColor: menu.theme.muted
        color: menu.theme.ink
        selectionColor: menu.theme.accent
        selectedTextColor: menu.theme.onAccent
        Accessible.name: placeholderText
        background: null
        focus: true
        Keys.onEscapePressed: menu.cancelled()
        Keys.onPressed: event => {
            const row = menu.rows[menu.selectedRow];
            if (!row) return;
            switch (event.key) {
            case Qt.Key_Up:
            case Qt.Key_Down:
                const step = event.key === Qt.Key_Up ? -1 : 1;
                menu.selectedRow = Math.max(0, Math.min(menu.rows.length - 1, menu.selectedRow + step));
                menu.selectedColumn = Math.min(menu.selectedColumn, menu.rows[menu.selectedRow].length - 1);
                list.positionViewAtIndex(menu.selectedRow, ListView.Contain);
                break;
            case Qt.Key_Left:
            case Qt.Key_Right:
                if (!row[0].thumbnail || event.modifiers !== Qt.NoModifier) return;
                const offset = event.key === Qt.Key_Left ? -1 : 1;
                menu.selectedColumn = Math.max(0, Math.min(row.length - 1, menu.selectedColumn + offset));
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
                menu.selected(row[menu.selectedColumn].id);
                break;
            default:
                return;
            }
            event.accepted = true;
        }
    }
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: search.bottom; leftMargin: 14; rightMargin: 14 }
        height: 1
        color: Qt.alpha(menu.theme.ink, 0.18)
    }
    ListView {
        id: list
        objectName: "clipboard-rows"
        anchors { top: search.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: 14; topMargin: 6; rightMargin: 20 }
        clip: true
        model: menu.rows
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        delegate: Row {
            id: row
            required property var modelData
            required property int index
            width: list.width
            height: modelData[0].thumbnail ? menu.thumbnailHeight + menu.gap : menu.textHeight
            spacing: menu.gap
            Repeater {
                model: row.modelData
                delegate: AbstractButton {
                    id: entry
                    required property var modelData
                    required property int index
                    objectName: "clipboard-entry-" + modelData.id
                    readonly property bool image: modelData.thumbnail !== ""
                    readonly property bool highlighted: row.index === menu.selectedRow && index === menu.selectedColumn
                    width: image ? Math.min(menu.thumbnailWidth, row.width) : row.width
                    height: image ? menu.thumbnailHeight : menu.textHeight
                    focusPolicy: Qt.NoFocus
                    hoverEnabled: true
                    Accessible.name: image ? "Clipboard image" : modelData.label
                    onClicked: menu.selected(modelData.id)
                    background: Rectangle {
                        radius: 8
                        color: entry.highlighted ? Qt.alpha(menu.theme.accent, 0.22)
                            : entry.hovered ? Qt.alpha(menu.theme.raised, 0.68) : "transparent"
                    }
                    contentItem: Item {
                        Text {
                            anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                            visible: !entry.image
                            text: entry.modelData.label
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                            font.family: menu.uiFont
                            font.pixelSize: 13
                            color: menu.theme.ink
                        }
                        Image {
                            anchors.fill: parent
                            anchors.margins: 3
                            source: entry.modelData.thumbnail
                            fillMode: Image.PreserveAspectFit
                            mipmap: true
                            cache: false
                        }
                    }
                }
            }
        }
        Text {
            visible: !list.count
            anchors { left: parent.left; top: parent.top; leftMargin: 6 }
            text: "No matching entries"
            font.family: menu.uiFont
            font.pixelSize: 13
            color: menu.theme.muted
        }
    }
}
