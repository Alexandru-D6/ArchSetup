import QtQuick
import QtTest
import "../../../roles/desktop/files/shell"

Item {
    id: fixture
    width: 1000; height: 800
    TimePopupSurface {
        id: popup
        anchors.fill: parent
        onDismissed: visible = false
        TimeCenter { id: center; anchors.fill: parent; onClosed: popup.dismissed() }
    }
    SignalSpy { id: dismissal; target: popup; signalName: "dismissed" }
    TestCase {
        name: "TimePopup"
        when: windowShown
        function init() { popup.visible = true; popup.bottomBar = false; center.currentPage = 3; dismissal.clear(); wait(300); }
        function test_outside_presses_close_data() {
            return [{tag: "left", x: 10, y: 250}, {tag: "right", x: 990, y: 250},
                    {tag: "above", x: 500, y: 10}, {tag: "below", x: 500, y: 790}];
        }
        function test_outside_presses_close(data) {
            mousePress(popup, data.x, data.y);
            compare(dismissal.count, 1);
            verify(!popup.visible);
            mouseRelease(fixture, data.x, data.y);
        }
        function test_empty_inside_space_and_controls_stay_open() {
            mouseClick(center, 5, 90);
            compare(dismissal.count, 0);
            const arrow = findChild(findChild(center, "timer-minutes"), "increase");
            const before = center.timerMinutes;
            mouseClick(arrow);
            compare(center.timerMinutes, before + 1);
            compare(dismissal.count, 0);
            verify(popup.visible);
        }
        function test_escape_closes_with_pointer_outside() {
            center.forceActiveFocus();
            mouseMove(popup, 5, 700);
            keyClick(Qt.Key_Escape);
            compare(dismissal.count, 1);
            verify(!popup.visible);
        }
        function test_outside_press_with_timezone_search_results_visible() {
            center.currentPage = 2;
            center.timezoneTimes = {"UTC": {hour: 12, minute: 30}};
            wait(300);
            center.zones = [];
            const input = findChild(center, "timezone-search-input");
            input.text = "utc";
            input.forceActiveFocus();
            tryCompare(findChild(center, "timezone-search-results"), "visible", true);
            mouseClick(popup, 5, 700);
            compare(dismissal.count, 1);
            verify(!popup.visible);
        }
        function test_escape_closes_with_timezone_search_results_visible() {
            center.currentPage = 2;
            center.timezoneTimes = {"UTC": {hour: 12, minute: 30}};
            center.zones = [];
            wait(300);
            const input = findChild(center, "timezone-search-input");
            input.text = "utc";
            input.forceActiveFocus();
            tryCompare(findChild(center, "timezone-search-popup"), "visible", true);
            mouseMove(popup, 5, 700);
            keyClick(Qt.Key_Escape);
            compare(dismissal.count, 1);
            verify(!popup.visible);
            verify(!findChild(center, "timezone-search-popup").visible);
        }
        function test_bottom_bar_placement_and_dismissal() {
            popup.bottomBar = true; wait(10);
            compare(popup.cardItem.y + popup.cardItem.height, popup.height - 46);
            mouseClick(popup, 500, 790);
            compare(dismissal.count, 1);
        }
        function test_pages_slide_in_a_fixed_popup() {
            const pages = findChild(center, "time-pages");
            const origin = popup.cardItem.x;
            const pageTop = pages.y;
            center.currentPage = 0;
            verify(pages.busy);
            tryVerify(() => pages.calendarPage.x < 0 && pages.calendarPage.x > -pages.width);
            verify(!pages.todoPage.parent || !pages.todoPage.visible);
            tryCompare(pages, "busy", false);
            center.lastWheelChange = 0;
            mouseWheel(pages, pages.width / 2, 120, -120, 0);
            compare(center.currentPage, 1);
            verify(pages.busy);
            compare(popup.cardItem.width, 344);
            compare(popup.cardItem.x, origin);
            compare(pages.y, pageTop);
            tryCompare(pages, "busy", false);
            compare(pages.currentItem, pages.todoPage);
            compare(pages.currentItem.x, 0);
            mouseClick(popup, 250, 300);
            compare(dismissal.count, 1);
        }
        function test_wrap_rapid_navigation_and_reduced_motion() {
            const pages = findChild(center, "time-pages");
            center.currentPage = 4;
            tryCompare(pages, "busy", false);
            center.forceActiveFocus();
            keyClick(Qt.Key_Right);
            compare(center.currentPage, 0);
            tryVerify(() => pages.calendarPage.x > 0 && pages.calendarPage.x < pages.width);
            center.currentPage = 1;
            center.currentPage = 2;
            tryCompare(pages, "currentItem", pages.clockPage);
            tryCompare(pages, "busy", false);
            compare(pages.currentItem.x, 0);
            center.reducedMotion = true;
            center.currentPage = 3;
            compare(pages.currentItem, pages.timerPage);
            verify(!pages.busy);
            compare(pages.currentItem.x, 0);
            center.reducedMotion = false;
        }
    }
}
