import QtQuick
import QtTest
import "../../../roles/desktop/files/shell"

Item {
    id: fixture
    width: 960
    height: 600
    readonly property string thumbnail: Qt.resolvedUrl("../../../docs/images/desktop-preview.png").toString()
    ClipboardMenu {
        id: menu
        anchors.fill: parent
        uiFont: "DejaVu Sans"
        theme: ({surface: "#fff8f9", raised: "#ffe7eb", ink: "#3d2c32", accent: "#bd0056", onAccent: "white", muted: "#6f535e"})
        entries: [
            {id: "5", label: "Newest text", thumbnail: ""},
            {id: "4", label: "", thumbnail: fixture.thumbnail},
            {id: "3", label: "", thumbnail: fixture.thumbnail},
            {id: "2", label: "Older text", thumbnail: ""},
            {id: "1", label: "", thumbnail: fixture.thumbnail}
        ]
    }
    SignalSpy { id: picked; target: menu; signalName: "selected" }
    TestCase {
        name: "ClipboardMenu"
        when: windowShown
        function test_compact_text_rows_and_consecutive_images() {
            compare(menu.rows.map(row => row.map(entry => entry.id)), [["5"], ["4", "3"], ["2"], ["1"], ["clear"]]);
            const list = findChild(menu, "clipboard-rows");
            const textRow = list.itemAtIndex(0);
            const imageRow = list.itemAtIndex(1);
            compare(textRow.height, 24);
            const second = findChild(imageRow, "clipboard-entry-3");
            verify(second.x > 0);
            picked.clear();
            mouseClick(second);
            compare(picked.signalArguments[0][0], "3");
        }
        function test_keyboard_selects_individual_image() {
            picked.clear();
            menu.focusSearch();
            keyClick(Qt.Key_Down);
            keyClick(Qt.Key_Right);
            keyClick(Qt.Key_Return);
            compare(picked.signalArguments[0][0], "3");
        }
        function test_thumbnails_wrap_to_fit_the_menu() {
            const originalWidth = fixture.width;
            fixture.width = 440;
            try {
                compare(menu.rows.map(row => row.map(entry => entry.id)), [["5"], ["4"], ["3"], ["2"], ["1"], ["clear"]]);
            } finally {
                fixture.width = originalWidth;
            }
        }
    }
}
