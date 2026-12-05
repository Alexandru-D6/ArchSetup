import QtQuick
import QtTest
import "../../../roles/desktop/files/shell"

Item {
    width: 700
    height: 500

    EmojiPicker {
        id: picker
        width: implicitWidth
        height: implicitHeight
    }

    SignalSpy { id: copied; target: picker; signalName: "copyRequested" }
    SignalSpy { id: dismissed; target: picker; signalName: "dismissed" }

    TestCase {
        name: "EmojiPicker"
        when: windowShown

        function initTestCase() {
            const request = new XMLHttpRequest();
            request.open("GET", Qt.resolvedUrl("../../../roles/desktop/files/shell/emoji-test.txt"), false);
            request.send();
            verify(request.responseText.length > 0);
            picker.loadCatalog(request.responseText);
        }

        function init() {
            picker.reset();
            picker.focusSearch();
            copied.clear();
            dismissed.clear();
            tryCompare(findChild(picker, "emoji-search-input"), "activeFocus", true);
            verify(waitForRendering(picker));
        }

        function test_complete_unicode_catalog() {
            compare(picker.allEmojis.length, 3972);
            compare(new Set(picker.allEmojis.map(emoji => emoji.glyph)).size, 3972);
            compare(picker.categories.length, 11);
            compare(picker.categories.find(category => category.name === "Skin tones & hair").emojis.length, 9);
            verify(picker.allEmojis.some(emoji => emoji.name === "cracking face"));
        }

        function test_search_and_copy_complete_sequences_data() {
            return [
                {tag: "presentation selector", query: "❤", glyph: "❤️"},
                {tag: "skin tone and joiner", query: "woman technologist: medium skin tone", glyph: "👩🏽‍💻"},
                {tag: "country flag", query: "FLAG SPAIN", glyph: "🇪🇸"},
                {tag: "subdivision flag", query: "flag: scotland",
                    glyph: "\u{1f3f4}\u{e0067}\u{e0062}\u{e0073}\u{e0063}\u{e0074}\u{e007f}"}
            ];
        }

        function test_search_and_copy_complete_sequences(data) {
            picker.query = data.query;
            keyClick(Qt.Key_Return);
            compare(copied.count, 1);
            compare(copied.signalArguments[0][0], data.glyph);
            compare(dismissed.count, 1);
        }

        function test_categories_navigation_and_reopen() {
            keyClick(Qt.Key_Tab, Qt.ShiftModifier);
            compare(picker.categories[picker.category].name, "Flags");
            verify(picker.results.length > 250);
            keyClick(Qt.Key_Right);
            compare(picker.selection, 1);
            keyClick(Qt.Key_Down);
            compare(picker.selection, 1 + findChild(picker, "emoji-results").columns);
            picker.query = "spain";
            compare(picker.selection, 0);
            keyClick(Qt.Key_Escape);
            compare(dismissed.count, 1);
            compare(copied.count, 0);
            picker.reset();
            compare(picker.category, 0);
            compare(picker.query, "");
        }

        function test_horizontal_navigation_with_search_text() {
            picker.query = "heart";
            verify(picker.results.length > 1);
            const input = findChild(picker, "emoji-search-input");
            input.cursorPosition = 2;

            keyClick(Qt.Key_Right);
            compare(picker.selection, 1);
            keyClick(Qt.Key_Left);
            compare(picker.selection, 0);
            compare(input.cursorPosition, 2);

            keyClick(Qt.Key_Right, Qt.AltModifier);
            compare(picker.selection, 1);
            keyClick(Qt.Key_Left, Qt.ShiftModifier);
            compare(input.selectedText, "e");
            compare(picker.selection, 1);

            keyClick(Qt.Key_Return);
            compare(copied.count, 1);
            compare(copied.signalArguments[0][0], picker.results[1].glyph);
        }

        function test_mouse_selection_and_empty_search() {
            mouseClick(findChild(picker, "emoji-category-1"));
            compare(picker.category, 1);
            picker.query = "nothing-to-copy";
            compare(picker.results.length, 0);
            keyClick(Qt.Key_Return);
            compare(copied.count, 0);
            picker.query = "rocket";
            compare(picker.results.length, 0);
            mouseClick(findChild(picker, "emoji-category-0"));
            const grid = findChild(picker, "emoji-results");
            tryCompare(grid, "count", 1);
            grid.forceLayout();
            const choice = grid.itemAtIndex(0);
            verify(choice);
            mouseClick(choice, choice.width / 2, choice.height / 2);
            compare(copied.count, 1);
            compare(copied.signalArguments[0][0], "🚀");
        }
    }
}
