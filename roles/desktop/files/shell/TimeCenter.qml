pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: center
    property color surface: "#fff8f9"
    property color raised: "#ffe7eb"
    property color textColor: "#3d2c32"
    property color accent: "#bd0056"
    property color accentText: "white"
    property string uiFont: "DejaVu Sans"
    property bool reducedMotion: false
    property var tasks: []
    property bool tasksEditable: true
    property string calendarMode: "days"
    property int yearStart: Math.floor(now.getFullYear() / 12) * 12
    property int pickerYear: now.getFullYear()
    property bool showCompleted: false
    property var zones: []
    property var timezoneTimes: ({})
    property string timezoneError: ""
    property bool zonesEditable: true
    readonly property var availableZones: Object.keys(timezoneTimes)
    property int timerHours: 0
    property int timerMinutes: 5
    property int timerSeconds: 0
    property double lastWheelChange: 0
    property int wheelGestureAxis: 0 // 0: undecided, 1: horizontal, 2: vertical
    property real wheelGestureX: 0
    property real wheelGestureY: 0
    property alias currentPage: pageSlider.currentIndex
    onCurrentPageChanged: if (currentPage !== 1) showCompleted = false
    property date now: new Date()
    property date selectedDate: new Date()
    property date month: new Date(now.getFullYear(), now.getMonth(), 1)
    readonly property string today: dayKey(now)
    readonly property color mutedText: Qt.alpha(textColor, 0.72)
    readonly property color insetColor: Qt.alpha(textColor, 0.06)
    readonly property color lineColor: Qt.alpha(textColor, 0.16)
    property double timerRemaining: 0
    property double timerDeadline: 0
    property bool timerRunning: false
    property bool timerFinished: false
    property double stopwatchElapsed: 0
    property double stopwatchStarted: 0
    property bool stopwatchRunning: false
    property var laps: []
    readonly property var pages: ["Calendar", "Todo", "Clock", "Timer", "Stopwatch"]
    readonly property string selectedDay: dayKey(selectedDate)
    readonly property double elapsed: stopwatchElapsed + (stopwatchRunning ? now.getTime() - stopwatchStarted : 0)
    signal zonesEdited()
    signal tasksEdited()
    signal closed()
    signal timerCompleted()
    radius: 20
    color: surface
    gradient: panelGradient
    border.color: Qt.alpha(textColor, 0.21)
    Gradient {
        id: panelGradient
        GradientStop { position: 0; color: Qt.alpha(Qt.tint(center.surface, Qt.alpha(center.accent, 0.08)), 0.96) }
        GradientStop { position: 1; color: Qt.alpha(center.surface, 0.88) }
    }
    focus: true
    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: center.visible
        onActivated: center.closed()
    }
    Keys.onLeftPressed: switchPage(-1)
    Keys.onRightPressed: switchPage(1)
    function switchPage(delta) { currentPage = (currentPage + delta + pages.length) % pages.length; }
    function wheelPage(delta) {
        if (!delta || Date.now() - lastWheelChange < 300) return;
        lastWheelChange = Date.now(); switchPage(delta < 0 ? 1 : -1);
    }
    function dayKey(date) { return Qt.formatDate(date, "yyyy-MM-dd"); }
    function calendarDate(index) {
        const mondayOffset = (month.getDay() + 6) % 7;
        return new Date(month.getFullYear(), month.getMonth(), index + 1 - mondayOffset);
    }
    function weekNumber(monday) {
        // The ISO week belongs to the year containing its Thursday. UTC keeps
        // the calculation independent of any daylight-saving-time changes.
        const thursday = Date.UTC(monday.getFullYear(), monday.getMonth(), monday.getDate() + 3);
        const year = new Date(thursday).getUTCFullYear();
        return 1 + Math.floor((thursday - Date.UTC(year, 0, 1)) / (7 * 86400000));
    }
    function duration(ms, fractions) {
        const seconds = Math.floor(Math.max(0, ms) / 1000);
        const result = String(Math.floor(seconds / 3600)).padStart(2, "0") + ":" + String(Math.floor(seconds / 60) % 60).padStart(2, "0") + ":" + String(seconds % 60).padStart(2, "0");
        return result + (fractions ? "." + String(Math.floor(ms / 10) % 100).padStart(2, "0") : "");
    }
    function addTask(text, date) {
        if (!tasksEditable || !text.trim()) return;
        tasks = tasks.concat([{text: text.trim(), day: date, done: false}]);
        tasksEdited();
    }
    function changeTask(index, remove) {
        if (!tasksEditable) return;
        let updated = tasks.slice();
        if (remove) updated.splice(index, 1);
        else updated[index] = Object.assign({}, updated[index], {done: !updated[index].done});
        tasks = updated; tasksEdited();
    }
    function goToday() {
        headerClick.stop(); now = new Date(); selectedDate = now;
        month = new Date(now.getFullYear(), now.getMonth(), 1); calendarMode = "days";
    }
    function openYearPicker() {
        pickerYear = month.getFullYear(); yearStart = Math.floor(pickerYear / 12) * 12; calendarMode = "years";
    }
    function pickYear(year) { pickerYear = year; calendarMode = "months"; }
    function pickMonth(index) { month = new Date(pickerYear, index, 1); calendarMode = "days"; }
    function navigateCalendar(delta) {
        if (calendarMode === "years") yearStart += delta * 12;
        else if (calendarMode === "months") pickerYear += delta;
        else moveMonth(delta);
    }
    function addZone(zone) {
        if (!zonesEditable || availableZones.indexOf(zone) < 0 || zones.indexOf(zone) >= 0) return;
        zones = zones.concat([zone]); zonesEdited();
    }
    function removeZone(zone) { if (!zonesEditable) return; zones = zones.filter(value => value !== zone); zonesEdited(); }
    function setTimerPart(part, value) {
        if (timerRunning) return;
        if (timerRemaining > 0) {
            const total = Math.ceil(timerRemaining / 1000);
            timerHours = Math.floor(total / 3600); timerMinutes = Math.floor(total / 60) % 60; timerSeconds = total % 60;
        }
        center[part] = value; timerRemaining = 0; timerFinished = false;
    }
    function todoEntries(done) {
        return tasks.map((task, index) => ({task: task, sourceIndex: index})).filter(entry => entry.task.day === "" && entry.task.done === done);
    }
    function moveMonth(delta) { month = new Date(month.getFullYear(), month.getMonth() + delta, 1); }
    function tick() {
        now = new Date();
        if (timerRunning) {
            timerRemaining = Math.max(0, timerDeadline - now.getTime());
            if (timerRemaining === 0) { timerRunning = false; timerFinished = true; timerCompleted(); }
        }
    }
    Timer { id: headerClick; interval: 300; onTriggered: center.openYearPicker() }
    Timer { interval: center.stopwatchRunning ? 30 : 200; running: true; repeat: true; onTriggered: center.tick() }
    function handlePageWheel(event) {
        const pixels = event.pixelDelta.x !== 0 || event.pixelDelta.y !== 0;
        const dx = pixels ? event.pixelDelta.x : event.angleDelta.x / 8;
        const dy = pixels ? event.pixelDelta.y : event.angleDelta.y / 8;
        if (event.phase === Qt.ScrollBegin) {
            wheelGestureAxis = 0;
            wheelGestureX = 0;
            wheelGestureY = 0;
        }
        const phased = event.phase !== Qt.NoScrollPhase;
        if (phased && wheelGestureAxis === 0) {
            wheelGestureX += dx;
            wheelGestureY += dy;
            // Ignore a few pixels of initial sideways finger jitter.
            if (Math.max(Math.abs(wheelGestureX), Math.abs(wheelGestureY)) >= 8)
                wheelGestureAxis = Math.abs(wheelGestureX) > Math.abs(wheelGestureY) ? 1 : 2;
        }
        const horizontal = phased ? wheelGestureAxis === 1 : Math.abs(dx) > Math.abs(dy);
        event.accepted = horizontal && dx !== 0 && event.phase !== Qt.ScrollEnd;
        if (event.accepted) wheelPage(dx);
        if (event.phase === Qt.ScrollEnd) wheelGestureAxis = 0;
    }
    // Let neutral phases and vertical gestures reach the page's scrolling controls.
    MouseArea {
        anchors.fill: parent
        z: 100
        acceptedButtons: Qt.NoButton
        onWheel: event => center.handlePageWheel(event)
    }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 16; spacing: 10
        RowLayout {
            id: navigationRail
            objectName: "time-navigation"
            Layout.fillWidth: true
            spacing: 3
            Repeater {
                model: center.pages
                TimeButton {
                    required property int index
                    required property string modelData
                    text: modelData; highlighted: center.currentPage === index
                    Layout.fillWidth: true; Layout.preferredWidth: Math.ceil(implicitWidth)
                    onClicked: center.currentPage = index
                }
            }
        }
        StackView {
            id: pageSlider
            objectName: "time-pages"
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true
            property int currentIndex: 0
            property int displayedIndex: 0
            property int direction: 1
            readonly property var panes: [calendarPage, todoPage, clockPage, timerPage, stopwatchPage]
            initialItem: calendarPage
            Component.onCompleted: showPage()
            onCurrentIndexChanged: showPage()
            onBusyChanged: if (!busy) Qt.callLater(showPage)
            function showPage() {
                if (busy || !currentItem || currentIndex === displayedIndex) return;
                const distance = currentIndex - displayedIndex;
                direction = (Math.abs(distance) === panes.length - 1 ? -1 : 1) * Math.sign(distance);
                displayedIndex = currentIndex;
                replaceCurrentItem(panes[currentIndex], {}, center.reducedMotion ? StackView.Immediate : StackView.ReplaceTransition);
            }
            replaceEnter: Transition {
                NumberAnimation { property: "x"; from: pageSlider.direction * pageSlider.width; to: 0; duration: 220; easing.type: Easing.OutCubic }
            }
            replaceExit: Transition {
                NumberAnimation { property: "x"; from: 0; to: -pageSlider.direction * pageSlider.width; duration: 220; easing.type: Easing.OutCubic }
            }
            DragHandler {
                id: pageDrag
                property real distance: 0
                target: null
                xAxis.enabled: true
                yAxis.enabled: false
                onTranslationChanged: if (active) distance = activeTranslation.x
                onActiveChanged: {
                    if (active) distance = 0;
                    else if (Math.abs(distance) > Math.min(100, pageSlider.width / 4)) center.switchPage(distance < 0 ? 1 : -1);
                }
            }
            property Item calendarPage: ColumnLayout {
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    TimeButton {
                        id: monthHeading
                        objectName: "calendar-heading"
                        Layout.fillWidth: true; Layout.minimumWidth: 0
                        text: center.calendarMode === "years" ? center.yearStart + "–" + (center.yearStart + 11)
                            : center.calendarMode === "months" ? String(center.pickerYear) : Qt.formatDate(center.month, "MMM yyyy")
                        hint: "Choose month or year"
                        Accessible.description: "Choose a year and month, or double-click to return to today"
                        contentItem: Text {
                            text: monthHeading.text; color: center.textColor
                            font.family: center.uiFont; font.pixelSize: 17; font.weight: Font.DemiBold
                            verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                        }
                        onClicked: headerClick.restart()
                        onDoubleClicked: center.goToday()
                    }
                    TimeButton {
                        text: "‹"; labelSize: 21
                        hint: "Previous " + (center.calendarMode === "years" ? "12 years" : center.calendarMode === "months" ? "year" : "month")
                        Accessible.name: hint
                        onClicked: center.navigateCalendar(-1)
                    }
                    TimeButton {
                        text: "○"; labelSize: 17; hint: "Today"
                        Accessible.name: hint
                        onClicked: center.goToday()
                    }
                    TimeButton {
                        text: "›"; labelSize: 21
                        hint: "Next " + (center.calendarMode === "years" ? "12 years" : center.calendarMode === "months" ? "year" : "month")
                        Accessible.name: hint
                        onClicked: center.navigateCalendar(1)
                    }
                }
                GridLayout {
                    visible: center.calendarMode !== "days"
                    columns: 3; Layout.fillWidth: true; Layout.fillHeight: false; Layout.preferredHeight: 212
                    Repeater {
                        model: 12
                        TimeButton {
                            required property int index
                            Layout.fillWidth: true; Layout.fillHeight: true
                            text: center.calendarMode === "years" ? String(center.yearStart + index) : Qt.formatDate(new Date(center.pickerYear, index, 1), "MMM")
                            highlighted: center.calendarMode === "years" ? center.yearStart + index === center.month.getFullYear() : index === center.month.getMonth() && center.pickerYear === center.month.getFullYear()
                            onClicked: center.calendarMode === "years" ? center.pickYear(center.yearStart + index) : center.pickMonth(index)
                        }
                    }
                }
                RowLayout {
                    id: monthGrid
                    readonly property int weekdayHeight: 20
                    readonly property real dayHeight: (height - weekdayHeight) / 6
                    visible: center.calendarMode === "days"
                    Layout.fillWidth: true; Layout.fillHeight: false
                    Layout.preferredHeight: 212; Layout.minimumHeight: 152
                    Layout.maximumHeight: 212
                    spacing: 4
                    Column {
                        Layout.preferredWidth: 22; Layout.fillHeight: true
                        Item { width: parent.width; height: monthGrid.weekdayHeight }
                        Repeater {
                            model: 6
                            Text {
                                required property int index
                                width: parent.width; height: monthGrid.dayHeight
                                text: center.weekNumber(center.calendarDate(index * 7))
                                color: center.mutedText; font.family: center.uiFont; font.pixelSize: 10
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                Accessible.name: "Week " + text
                            }
                        }
                    }
                    Item {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        Rectangle {
                            anchors { right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: monthGrid.weekdayHeight }
                            width: parent.width * 2 / 7
                            color: Qt.alpha(center.textColor, 0.07); radius: 8
                        }
                        GridLayout {
                            anchors.fill: parent
                            columns: 7; uniformCellWidths: true; rowSpacing: 0; columnSpacing: 0
                            Repeater {
                                model: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
                                Text {
                                    required property string modelData
                                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.minimumWidth: 0
                                    Layout.preferredHeight: monthGrid.weekdayHeight
                                    text: modelData; color: center.mutedText
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    font.family: center.uiFont; font.pixelSize: 10; font.weight: Font.DemiBold
                                }
                            }
                            Repeater {
                                model: 42
                                Button {
                                    id: day
                                    required property int index
                                    readonly property date date: center.calendarDate(index)
                                    readonly property string key: center.dayKey(date)
                                    readonly property bool inMonth: date.getMonth() === center.month.getMonth()
                                    readonly property bool selected: key === center.selectedDay
                                    readonly property bool isToday: key === center.today
                                    objectName: "calendar-day-" + index
                                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.minimumWidth: 0
                                    Layout.preferredHeight: monthGrid.dayHeight
                                    implicitWidth: 1; padding: 0
                                    hoverEnabled: true
                                    text: String(date.getDate())
                                    background: Rectangle {
                                        x: (day.width - width) / 2; y: 1
                                        width: Math.max(0, Math.min(34, day.width - 4)); height: Math.max(0, day.height - 2)
                                        radius: 7
                                        color: day.selected || day.isToday ? Qt.alpha(center.accent, 0.15)
                                            : day.hovered || day.down ? Qt.alpha(center.textColor, 0.10) : "transparent"
                                        border.width: day.selected || day.visualFocus ? 1 : 0
                                        border.color: center.accent
                                    }
                                    contentItem: Item {
                                        Text {
                                            objectName: "day-number"
                                            anchors.centerIn: parent; anchors.verticalCenterOffset: -2
                                            text: day.text
                                            color: day.selected || day.isToday || day.inMonth ? center.textColor : Qt.alpha(center.textColor, 0.52)
                                            font.family: center.uiFont; font.pixelSize: 13
                                            font.weight: day.selected || day.isToday ? Font.Bold : Font.Medium
                                        }
                                        Rectangle {
                                            objectName: "task-dot"
                                            visible: center.tasks.some(task => task.day === day.key && !task.done)
                                            width: 4; height: 4; radius: 2
                                            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 3 }
                                            color: center.accent
                                        }
                                    }
                                    onClicked: center.selectedDate = date
                                    Accessible.name: Qt.formatDate(date, "dddd d MMMM yyyy")
                                    Accessible.description: day.isToday ? "Today" : ""
                                }
                            }
                        }
                    }
                }
                SectionDivider {
                    label: center.selectedDay === center.today ? "Today" : Qt.formatDate(center.selectedDate, "dddd, d MMMM")
                }
                TaskList {
                    dayFilter: center.selectedDay
                    Layout.fillWidth: true; Layout.fillHeight: true
                }
                TaskComposer { taskDay: center.selectedDay; placeholder: "Task for this day" }
            }
            property Item todoPage: ColumnLayout {
                spacing: 8
                RowLayout {
                    Text {
                        text: center.showCompleted ? "Completed tasks" : "Pending tasks"
                        Layout.fillWidth: true
                        color: center.textColor; font.family: center.uiFont; font.pixelSize: 17; font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    TimeButton {
                        text: center.showCompleted ? "Back to pending" : "Completed (" + center.todoEntries(true).length + ")"
                        highlighted: center.showCompleted
                        onClicked: center.showCompleted = !center.showCompleted
                    }
                }
                TaskList { objectName: "todo-list"; dayFilter: ""; completionFilter: center.showCompleted ? 1 : 0; Layout.fillWidth: true; Layout.fillHeight: true }
                TaskComposer { visible: !center.showCompleted; taskDay: ""; placeholder: "New todo" }
            }
            property Item clockPage: ScrollView {
                id: clockScroll
                objectName: "world-clock-scroll"
                clip: true
                contentWidth: availableWidth
                ColumnLayout {
                    width: clockScroll.availableWidth; spacing: 8
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        ClockReadout { label: "Machine time"; utc: false; Layout.fillWidth: true }
                        ClockReadout { label: "UTC+0"; utc: true; Layout.fillWidth: true }
                    }
                    ReadOnlyValue {
                        text: "Unix seconds: " + Math.floor(center.now.getTime() / 1000)
                        horizontalAlignment: TextEdit.AlignHCenter
                    }
                    SectionDivider { label: "World clocks" }
                    TimezoneSearch { Layout.fillWidth: true }
                    Text {
                        visible: center.availableZones.length === 0; text: center.timezoneError || "Loading timezones…"
                        Layout.fillWidth: true; wrapMode: Text.Wrap
                        color: center.mutedText; font.family: center.uiFont; font.pixelSize: 12
                    }
                    GridLayout {
                        Layout.fillWidth: true; columns: 2; uniformCellWidths: true
                        rowSpacing: 8; columnSpacing: 8
                        Repeater {
                            model: center.zones
                            ColumnLayout {
                                id: zoneCard
                                required property string modelData
                                readonly property var time: center.timezoneTimes[modelData] || ({hour: 0, minute: 0})
                                Layout.fillWidth: true
                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    implicitWidth: 108; implicitHeight: 108
                                    Rectangle { anchors.fill: parent; radius: width / 2; color: center.insetColor; border.color: center.lineColor }
                                    Repeater {
                                        model: 12
                                        Item {
                                            required property int index
                                            anchors.fill: parent; rotation: index * 30
                                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 6; width: 2; height: 7; color: center.textColor }
                                        }
                                    }
                                    Item {
                                        anchors.fill: parent; rotation: (zoneCard.time.hour % 12 + zoneCard.time.minute / 60) * 30
                                        Rectangle { width: 4; height: 28; radius: 2; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.verticalCenter; color: center.textColor }
                                    }
                                    Item {
                                        anchors.fill: parent; rotation: zoneCard.time.minute * 6
                                        Rectangle { width: 3; height: 40; radius: 1.5; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.verticalCenter; color: center.accent }
                                    }
                                    Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: center.accent }
                                    Accessible.role: Accessible.Clock
                                    Accessible.name: zoneCard.modelData + " " + zoneCard.time.hour + ":" + String(zoneCard.time.minute).padStart(2, "0")
                                }
                                Text {
                                    text: zoneCard.modelData; textFormat: Text.PlainText
                                    color: center.textColor; font.family: center.uiFont; font.pixelSize: 11
                                    Layout.fillWidth: true; Layout.minimumWidth: 0
                                    horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                                }
                                TimeButton {
                                    text: "Remove"; Layout.alignment: Qt.AlignHCenter
                                    enabled: center.zonesEditable
                                    Accessible.name: "Remove " + zoneCard.modelData
                                    onClicked: center.removeZone(zoneCard.modelData)
                                }
                            }
                        }
                    }
                    TimeButton { id: conversionsButton; text: checked ? "Hide conversions" : "More conversions"; checkable: true; highlighted: checked }
                    ColumnLayout {
                        visible: conversionsButton.checked; Layout.fillWidth: true
                        ReadOnlyValue { text: "Unix milliseconds: " + center.now.getTime() }
                        TimeField { id: timestampInput; Layout.fillWidth: true; placeholderText: "Convert Unix seconds to date" }
                        ReadOnlyValue {
                            text: { const value = Number(timestampInput.text); const date = new Date(value * 1000); return !timestampInput.text.trim() ? "" : isFinite(value) && !isNaN(date.getTime()) ? date.toISOString() + "\n" + date.toString() : "Enter a valid Unix timestamp"; }
                        }
                    }
                }
            }
            property Item timerPage: ColumnLayout {
                Layout.maximumWidth: Infinity
                Item { Layout.fillHeight: true }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter; Layout.fillWidth: true; Layout.maximumWidth: 300; spacing: 4
                    TimerNumber { objectName: "timer-hours"; label: "Hours"; value: center.timerHours; maximum: 99; displayed: Math.floor(Math.ceil(center.timerRemaining / 1000) / 3600); onEdited: value => center.setTimerPart("timerHours", value) }
                    TimerSeparator {}
                    TimerNumber { objectName: "timer-minutes"; label: "Minutes"; value: center.timerMinutes; maximum: 59; displayed: Math.floor(Math.ceil(center.timerRemaining / 1000) / 60) % 60; onEdited: value => center.setTimerPart("timerMinutes", value) }
                    TimerSeparator {}
                    TimerNumber { objectName: "timer-seconds"; label: "Seconds"; value: center.timerSeconds; maximum: 59; displayed: Math.ceil(center.timerRemaining / 1000) % 60; onEdited: value => center.setTimerPart("timerSeconds", value) }
                }
                Text {
                    text: "Time is up!"; visible: center.timerFinished; color: center.textColor
                    Layout.alignment: Qt.AlignHCenter
                    font.family: center.uiFont; font.pixelSize: 13
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    TimeButton {
                        text: center.timerRunning ? "Pause" : center.timerRemaining > 0 ? "Resume" : "Start"
                        highlighted: true; Layout.preferredWidth: 66
                        onClicked: {
                            center.tick();
                            if (center.timerRunning) center.timerRunning = false;
                            else {
                                if (center.timerRemaining <= 0) center.timerRemaining = (center.timerHours * 3600 + center.timerMinutes * 60 + center.timerSeconds) * 1000;
                                center.timerFinished = false;
                                center.timerDeadline = Date.now() + center.timerRemaining;
                                center.timerRunning = center.timerRemaining > 0;
                            }
                        }
                    }
                    TimeButton { text: "Reset"; Layout.preferredWidth: 66; onClicked: { center.timerRunning = false; center.timerRemaining = 0; center.timerFinished = false; } }
                }
                Item { Layout.fillHeight: true }
            }
            property Item stopwatchPage: Item {
                ColumnLayout {
                    id: stopwatchControls
                    anchors { verticalCenter: parent.verticalCenter; horizontalCenter: parent.horizontalCenter; verticalCenterOffset: -44 }
                    width: parent.width
                    Text {
                        objectName: "stopwatch-display"; text: center.duration(center.elapsed, true)
                        font.family: center.uiFont; font.pixelSize: 42; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 20
                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; color: center.accent
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        TimeButton {
                            text: center.stopwatchRunning ? "Pause" : "Start"; highlighted: true
                            Layout.preferredWidth: 66
                            onClicked: {
                                center.now = new Date();
                                if (center.stopwatchRunning) center.stopwatchElapsed = center.elapsed;
                                else center.stopwatchStarted = Date.now();
                                center.stopwatchRunning = !center.stopwatchRunning;
                            }
                        }
                        TimeButton { text: "Lap"; Layout.preferredWidth: 54; enabled: center.stopwatchRunning; onClicked: center.laps = [center.elapsed].concat(center.laps) }
                        TimeButton { text: "Reset"; Layout.preferredWidth: 54; onClicked: { center.stopwatchRunning = false; center.stopwatchElapsed = 0; center.laps = []; } }
                    }
                }
                SectionDivider {
                    id: lapHeading
                    anchors { top: stopwatchControls.bottom; left: parent.left; right: parent.right; topMargin: 20 }
                    visible: center.laps.length > 0
                    label: "Laps"
                }
                ListView {
                    id: lapList
                    objectName: "stopwatch-laps"
                    anchors { top: lapHeading.bottom; bottom: parent.bottom; left: parent.left; right: parent.right; topMargin: 8 }
                    clip: true; model: center.laps; spacing: 4
                    ScrollBar.vertical: ScrollBar {}
                    delegate: Rectangle {
                        id: lap
                        required property int index
                        required property double modelData
                        width: lapList.width; height: 34; radius: 8; color: center.insetColor
                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 12 }
                            Text {
                                text: "Lap " + (center.laps.length - lap.index)
                                Layout.fillWidth: true
                                color: center.mutedText; font.family: center.uiFont; font.pixelSize: 11
                            }
                            Text {
                                text: center.duration(lap.modelData, true)
                                color: center.textColor; font.family: center.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                            }
                        }
                    }
                }
            }
        }
    }
    component TimeButton: Button {
        id: timeButton
        property string hint: ""
        property int labelSize: 11
        implicitWidth: Math.ceil(implicitContentWidth + leftPadding + rightPadding)
        implicitHeight: 30
        horizontalPadding: 6
        verticalPadding: 4
        hoverEnabled: enabled
        opacity: enabled ? 1 : 0.55
        contentItem: Text {
            text: timeButton.text
            color: timeButton.highlighted ? center.textColor : center.mutedText
            font.family: center.uiFont; font.pixelSize: timeButton.labelSize; font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        background: Rectangle {
            radius: 8
            color: timeButton.highlighted ? Qt.alpha(center.accent, 0.19)
                : timeButton.hovered || timeButton.down ? Qt.alpha(center.textColor, 0.09) : "transparent"
            border.width: timeButton.visualFocus ? 1 : 0
            border.color: center.accent
        }
        ToolTip.text: hint
        ToolTip.visible: hovered && hint !== ""
        ToolTip.delay: 650
    }
    component TimeField: TextField {
        id: field
        implicitHeight: 34
        leftPadding: 8; rightPadding: 8
        color: center.textColor; placeholderTextColor: center.mutedText
        selectionColor: center.accent; selectedTextColor: center.accentText
        font.family: center.uiFont; font.pixelSize: 12
        selectByMouse: true
        background: Rectangle {
            radius: 8; color: center.insetColor
            border.color: field.activeFocus ? center.accent : center.lineColor
        }
    }
    component TaskComposer: RowLayout {
        id: composer
        required property string taskDay
        required property string placeholder
        Layout.fillWidth: true
        TimeField {
            id: taskInput
            Layout.fillWidth: true
            placeholderText: composer.placeholder
            enabled: center.tasksEditable
            onAccepted: if (addTaskButton.enabled) addTaskButton.clicked()
        }
        TimeButton {
            id: addTaskButton
            text: "Add"; highlighted: enabled
            enabled: center.tasksEditable && taskInput.text.trim().length > 0
            onClicked: {
                center.addTask(taskInput.text, composer.taskDay);
                taskInput.clear();
            }
        }
    }
    component SectionDivider: RowLayout {
        id: section
        required property string label
        Layout.fillWidth: true
        spacing: 8
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: center.lineColor }
        Text {
            text: section.label; color: center.mutedText; font.family: center.uiFont; font.pixelSize: 12
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: center.lineColor }
    }
    component ReadOnlyValue: TextEdit {
        Layout.fillWidth: true
        readOnly: true; selectByMouse: true; wrapMode: TextEdit.Wrap
        color: center.mutedText; selectionColor: center.accent; selectedTextColor: center.accentText
        font.family: center.uiFont; font.pixelSize: 12
    }
    component ClockReadout: Rectangle {
        id: readout
        required property string label
        required property bool utc
        Layout.minimumWidth: 0
        implicitHeight: readoutContent.implicitHeight + 20
        radius: 8; color: center.insetColor
        ColumnLayout {
            id: readoutContent
            anchors { fill: parent; margins: 10 }
            spacing: 4
            Text {
                text: readout.label; color: center.mutedText; Layout.alignment: Qt.AlignHCenter
                font.family: center.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold
            }
            Text {
                objectName: readout.utc ? "utc-clock-time" : "machine-clock-time"
                text: readout.utc ? center.now.toISOString().slice(11, 19) : Qt.formatTime(center.now, "HH:mm:ss")
                color: center.accent; font.family: center.uiFont; font.pixelSize: 24
                fontSizeMode: Text.HorizontalFit; minimumPixelSize: 14
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
            }
            Text {
                text: Qt.formatDate(readout.utc ? new Date(center.now.getUTCFullYear(), center.now.getUTCMonth(), center.now.getUTCDate()) : center.now, "ddd, d MMM yyyy")
                color: center.mutedText; font.family: center.uiFont; font.pixelSize: 11
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                fontSizeMode: Text.HorizontalFit; minimumPixelSize: 9
            }
        }
    }
    component TimezoneSearch: RowLayout {
        id: search
        objectName: "timezone-search"
        readonly property var matches: {
            const terms = input.text.trim().toLowerCase().replace(/_/g, " ").split(/\s+/).filter(Boolean);
            return center.availableZones.filter(zone => center.zones.indexOf(zone) < 0 && terms.every(term => zone.toLowerCase().replace(/_/g, " ").includes(term)));
        }
        onMatchesChanged: results.currentIndex = matches.length ? 0 : -1
        function choose(zone) {
            if (!center.zonesEditable || matches.indexOf(zone) < 0) return;
            center.addZone(zone);
            input.clear();
            input.forceActiveFocus();
        }
        function submit() {
            if (!input.text.trim() || !matches.length) return;
            const exact = matches.find(zone => zone.toLowerCase() === input.text.trim().toLowerCase());
            choose(exact || matches[Math.max(0, results.currentIndex)]);
        }
        function moveSelection(delta) {
            results.currentIndex = Math.max(0, Math.min(matches.length - 1, results.currentIndex + delta));
            results.positionViewAtIndex(results.currentIndex, ListView.Contain);
        }
        TimeField {
            id: input
            objectName: "timezone-search-input"
            Layout.fillWidth: true
            enabled: center.zonesEditable
            placeholderText: "Search timezones (e.g. Madrid)"
            Accessible.name: "Search timezones"
            onAccepted: search.submit()
            Keys.onDownPressed: search.moveSelection(1)
            Keys.onUpPressed: search.moveSelection(-1)
            Popup {
                id: suggestions
                objectName: "timezone-search-popup"
                y: input.height + 4
                width: input.width
                height: Math.min(216, Math.max(1, results.count) * 36) + padding * 2
                padding: 6
                popupType: Popup.Item
                focus: false
                modal: false
                dim: false
                closePolicy: Popup.CloseOnPressOutsideParent
                visible: center.visible && center.currentPage === 2 && input.activeFocus && input.text.trim().length > 0
                background: Rectangle {
                    radius: 8; color: center.surface
                    border.color: center.lineColor
                }
                contentItem: Item {
                    ListView {
                        id: results
                        objectName: "timezone-search-results"
                        anchors.fill: parent
                        visible: count > 0
                        clip: true
                        model: search.matches
                        highlightMoveDuration: 0
                        ScrollBar.vertical: ScrollBar {}
                        delegate: ItemDelegate {
                            id: result
                            required property string modelData
                            required property int index
                            width: results.width; height: 36
                            // Selecting a suggestion must not take typing focus
                            // and dismiss the popup before the click completes.
                            focusPolicy: Qt.NoFocus
                            text: modelData
                            highlighted: results.currentIndex === index
                            contentItem: Text { text: result.text; color: result.highlighted ? center.accentText : center.textColor; font.family: center.uiFont; font.pixelSize: 13; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                            background: Rectangle { radius: 10; color: result.highlighted ? center.accent : result.hovered ? center.raised : center.surface }
                            onClicked: search.choose(modelData)
                        }
                    }
                    Text {
                        objectName: "timezone-search-empty"
                        anchors.fill: parent; anchors.leftMargin: 6
                        visible: results.count === 0
                        text: "No matching timezones"
                        color: center.textColor; font.family: center.uiFont; font.pixelSize: 12
                        verticalAlignment: Text.AlignVCenter
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.NoButton
                        onWheel: event => center.handlePageWheel(event)
                    }
                }
            }
        }
        TimeButton {
            objectName: "timezone-search-add"
            text: "Add"; highlighted: enabled
            enabled: center.zonesEditable && input.text.trim().length > 0 && search.matches.length > 0
            onClicked: search.submit()
        }
    }
    component TimerSeparator: Text {
        text: ":"; font.family: center.uiFont; font.pixelSize: 24; color: center.mutedText
        Layout.alignment: Qt.AlignTop; Layout.topMargin: 32; Layout.preferredHeight: 60
        verticalAlignment: Text.AlignVCenter
    }
    component TimerArrow: Button {
        id: arrow
        implicitHeight: 28
        hoverEnabled: enabled
        opacity: enabled ? (hovered || visualFocus ? 1 : 0.55) : 0.25
        contentItem: Text { text: arrow.text; color: center.textColor; font.pixelSize: 22; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
        background: Rectangle { radius: 8; color: arrow.enabled && (arrow.hovered || arrow.visualFocus) ? center.insetColor : "transparent" }
    }
    component TimerNumber: ColumnLayout {
        id: number
        required property string label
        required property int value
        required property int maximum
        required property int displayed
        readonly property int currentValue: center.timerRemaining > 0 ? displayed : value
        property real wheelRemainder: 0
        signal edited(int value)
        function adjust(steps) {
            if (center.timerRunning) return;
            edited(Math.max(0, Math.min(maximum, currentValue + steps)));
            numberInput.text = Qt.binding(() => String(number.currentValue).padStart(2, "0"));
        }
        spacing: 4
        Layout.fillWidth: true; Layout.preferredWidth: 82; Layout.minimumWidth: 0
        TimerArrow { objectName: "increase"; text: "▴"; Layout.fillWidth: true; enabled: !center.timerRunning; Accessible.name: "Increase " + number.label; onClicked: number.adjust(1) }
        TimeField {
            id: numberInput
            objectName: "timer-number-input"
            Layout.fillWidth: true; Layout.minimumWidth: 0
            implicitHeight: 60
            leftPadding: 2; rightPadding: 2
            text: String(number.currentValue).padStart(2, "0")
            font.pixelSize: 38; horizontalAlignment: TextInput.AlignHCenter; color: center.accent
            readOnly: center.timerRunning
            hoverEnabled: !readOnly
            validator: IntValidator { bottom: 0; top: number.maximum }
            selectByMouse: true
            Accessible.name: number.label
            onActiveFocusChanged: if (activeFocus) selectAll()
            onTextEdited: if (acceptableInput) number.edited(Number(text))
            onEditingFinished: { text = Qt.binding(() => String(number.currentValue).padStart(2, "0")); }
            MouseArea {
                anchors.fill: parent
                z: 1
                acceptedButtons: Qt.NoButton
                onWheel: event => {
                    const pixels = event.pixelDelta.x !== 0 || event.pixelDelta.y !== 0;
                    const dx = pixels ? event.pixelDelta.x : event.angleDelta.x;
                    const dy = pixels ? event.pixelDelta.y : event.angleDelta.y;
                    event.accepted = Math.abs(dy) >= Math.abs(dx);
                    if (!event.accepted) return;
                    if (event.phase === Qt.ScrollBegin || event.phase === Qt.ScrollEnd || center.timerRunning)
                        number.wheelRemainder = 0;
                    if (center.timerRunning || !dy) return;
                    const delta = pixels ? dy / 24 : dy / 120;
                    if (number.wheelRemainder * delta < 0) number.wheelRemainder = 0;
                    number.wheelRemainder += delta;
                    const steps = Math.trunc(number.wheelRemainder);
                    if (steps) { number.wheelRemainder -= steps; number.adjust(steps); }
                }
            }
        }
        TimerArrow { objectName: "decrease"; text: "▾"; Layout.fillWidth: true; enabled: !center.timerRunning; Accessible.name: "Decrease " + number.label; onClicked: number.adjust(-1) }
        Text { text: number.label; color: center.mutedText; font.family: center.uiFont; font.pixelSize: 11; Layout.alignment: Qt.AlignHCenter }

    }
    component TaskList: ListView {
        id: list
        required property string dayFilter
        property int completionFilter: -1
        clip: true; spacing: 4
        model: center.tasks.map((task, index) => ({task: task, sourceIndex: index})).filter(entry => entry.task.day === dayFilter && (completionFilter < 0 || entry.task.done === (completionFilter === 1)))
        ScrollBar.vertical: ScrollBar {}
        Text {
            visible: list.count === 0
            text: "No tasks yet"
            color: center.mutedText
            font.family: center.uiFont
        }
        delegate: Rectangle {
            id: taskCard
            required property var modelData
            readonly property bool done: modelData.task.done
            width: list.width
            height: taskContents.implicitHeight + 10
            radius: 8
            color: Qt.alpha(done ? center.textColor : center.accent, done ? 0.06 : 0.12)
            Rectangle {
                anchors { top: parent.top; bottom: parent.bottom; left: parent.left; margins: 4 }
                width: 3; radius: 1.5
                color: taskCard.done ? center.mutedText : center.accent
            }
            RowLayout {
                id: taskContents
                anchors { fill: parent; margins: 5; leftMargin: 12 }
                spacing: 6
                CheckBox {
                    id: taskCheck
                    checked: taskCard.done
                    enabled: center.tasksEditable
                    padding: 4
                    indicator: Rectangle {
                        x: (taskCheck.width - width) / 2; y: (taskCheck.height - height) / 2
                        implicitWidth: 16; implicitHeight: 16; radius: 4
                        color: taskCheck.checked ? center.accent : "transparent"
                        border.color: taskCheck.visualFocus ? center.accent : center.mutedText
                        border.width: taskCheck.visualFocus ? 2 : 1
                        Text {
                            anchors.centerIn: parent; visible: taskCheck.checked
                            text: "✓"; color: center.accentText; font.pixelSize: 12
                        }
                    }
                    onClicked: center.changeTask(taskCard.modelData.sourceIndex, false)
                    Accessible.name: taskCard.modelData.task.text
                }
                Text {
                    Layout.fillWidth: true
                    text: taskCard.modelData.task.text; textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: taskCard.done ? center.mutedText : center.textColor
                    font.family: center.uiFont; font.pixelSize: 13; font.strikeout: taskCard.done
                }
                TimeButton {
                    text: "×"; labelSize: 16; hint: "Delete task"
                    enabled: center.tasksEditable
                    Accessible.name: hint
                    onClicked: center.changeTask(taskCard.modelData.sourceIndex, true)
                }
            }
        }
    }
}
