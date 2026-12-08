pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

FocusScope {
    id: configuration
    required property var store
    property string uiFont: "DejaVu Sans"
    property color surface: "#fff8f9"
    property color raised: "#ffe7eb"
    property color textColor: "#3d2c32"
    property color muted: Qt.tint(textColor, Qt.alpha(surface, 0.24))
    property color accent: "#bd0056"
    property color accentText: "#ffffff"
    property var colorThemes: []
    property string colorTheme: ""
    property bool colorThemeBusy: false
    property string colorThemeError: ""
    property var deviceSources: ({})
    property bool inset: true
    property alias query: search.text
    property alias registry: settingsRegistry
    property alias frameItem: frame
    property int selectedResult: 0
    property string pendingSetting: ""
    property bool closeAfterApply: false
    readonly property bool searching: query.trim().length > 0
    readonly property var results: settingsRegistry.search(query)
    readonly property bool confirmingClose: closeDialog.visible
    readonly property var loadedPage: pageLoader.item
    readonly property string deviceSection: loadedPage?.deviceSection || ""
    readonly property color insetColor: Qt.tint(surface, Qt.alpha(raised, 0.52))
    readonly property color lineColor: Qt.alpha(textColor, 0.16)
    readonly property color selectionColor: Qt.tint(raised, Qt.alpha(accent, 0.14))
    signal closed()
    signal colorThemeRequested(string themeId)

    function focusSearch() { search.forceActiveFocus(); }
    function clearSearch() { search.clear(); focusSearch(); }
    function focusForm() { forceActiveFocus(); }
    function loadCategory() {
        const category = settingsRegistry.category(store.selectedCategory);
        if (category) pageLoader.setSource(category.page, {store: store, registry: settingsRegistry, theme: configuration});
    }
    function revealPending() {
        if (pendingSetting && pageLoader.status === Loader.Ready && loadedPage.revealSetting(pendingSetting)) pendingSetting = "";
    }
    function activateResult(index) {
        if (index < 0 || index >= results.length) return;
        selectedResult = index;
        revealSetting(results[index].id);
    }
    function revealSetting(id) {
        const setting = settingsRegistry.setting(id);
        if (!setting) return;
        pendingSetting = id;
        store.selectedCategory = setting.category;
        revealPending();
    }
    function moveResult(delta) {
        if (!searching || !results.length) return;
        selectedResult = (selectedResult + delta + results.length) % results.length;
        navigation.positionViewAtIndex(selectedResult, ListView.Contain);
    }
    function searchKey(event) {
        if (event.key === Qt.Key_Down) moveResult(1);
        else if (event.key === Qt.Key_Up) moveResult(-1);
        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && searching) activateResult(selectedResult);
        else return;
        event.accepted = true;
    }
    function requestClose() {
        if (store.busy) return;
        if (store.dirty) closeDialog.open();
        else closed();
    }
    function handleEscape() {
        if (configuration.store.screenTest) configuration.store.decideScreen(false);
        else if (closeDialog.visible) closeDialog.reject();
        else if (deviceSection) loadedPage.backToDevices();
        else if (query.length) clearSearch();
        else requestClose();
    }
    Component.onCompleted: loadCategory()
    onQueryChanged: { selectedResult = 0; navigation.contentY = 0; }
    onVisibleChanged: if (visible) Qt.callLater(focusSearch)
    Connections {
        target: configuration.store
        function onSelectedCategoryChanged() { configuration.loadCategory(); }
        function onAppliedSuccessfully() {
            if (configuration.closeAfterApply) { configuration.closeAfterApply = false; configuration.closed(); }
        }
        function onBusyChanged() {
            if (!configuration.store.busy && configuration.store.error) configuration.closeAfterApply = false;
        }
        function onErrorChanged() { if (configuration.store.error) configuration.closeAfterApply = false; }
    }
    Keys.onEscapePressed: handleEscape()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier)) {
            focusSearch(); search.selectAll(); event.accepted = true;
        }
    }

    SettingsRegistry { id: settingsRegistry }
    CenteredWindowFrame {
        id: frame
        objectName: "configuration-surface"
        title: "Configuration"
        closeObjectName: "configuration-close"
        closeEnabled: !configuration.store.busy
        inset: configuration.inset
        color: configuration.surface
        raised: configuration.raised
        textColor: configuration.textColor
        accent: configuration.accent
        accentText: configuration.accentText
        uiFont: configuration.uiFont
        onCloseRequested: configuration.requestClose()
        headerControls: TextField {
            id: search
            objectName: "settings-search"
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: frame.compactHeader ? 34 : 38
            leftPadding: 34
            rightPadding: clearButton.visible ? 36 : 12
            placeholderText: "Search settings…"
            Accessible.name: "Search settings"
            color: configuration.textColor
            placeholderTextColor: configuration.muted
            selectionColor: configuration.accent
            selectedTextColor: configuration.accentText
            font.family: configuration.uiFont
            font.pixelSize: 13
            selectByMouse: true
            Keys.onPressed: event => configuration.searchKey(event)
            background: Rectangle {
                radius: 11
                color: configuration.insetColor
                border.width: search.activeFocus ? 2 : 1
                border.color: search.activeFocus ? configuration.accent : configuration.lineColor
            }
            SessionIcon {
                anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter }
                width: 18
                height: 18
                name: "search"
                color: configuration.muted
            }
            Button {
                id: clearButton
                objectName: "settings-search-clear"
                anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter }
                width: 28
                height: 28
                padding: 5
                visible: configuration.query.length > 0
                hoverEnabled: true
                Accessible.name: "Clear settings search"
                ToolTip.visible: hovered
                ToolTip.text: Accessible.name
                ToolTip.delay: 500
                background: Rectangle {
                    radius: 8
                    color: clearButton.hovered || clearButton.visualFocus ? configuration.raised : "transparent"
                    border.width: clearButton.visualFocus ? 2 : 0
                    border.color: configuration.accent
                }
                contentItem: SessionIcon { name: "close"; color: configuration.textColor }
                onClicked: configuration.clearSearch()
            }
        }
        ColumnLayout {
            anchors.fill: parent
            spacing: frame.compactHeader ? 8 : 12
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: frame.compactHeader ? 8 : 16
                Pane {
                    Layout.preferredWidth: Math.max(112, Math.min(220, Math.round(frame.width * 0.23)))
                    Layout.minimumWidth: Layout.preferredWidth
                    Layout.maximumWidth: Layout.preferredWidth
                    Layout.fillHeight: true
                    padding: frame.compactHeader ? 5 : 8
                    background: Rectangle {
                        radius: 15
                        color: configuration.insetColor
                        border.width: 1
                        border.color: configuration.lineColor
                    }
                    contentItem: ListView {
                        id: navigation
                        objectName: "settings-navigation"
                        clip: true
                        layer.enabled: contentHeight > height
                        spacing: 4
                        boundsBehavior: Flickable.StopAtBounds
                        model: configuration.searching ? configuration.results : settingsRegistry.categories
                        currentIndex: configuration.searching ? configuration.selectedResult : settingsRegistry.categories.findIndex(item => item.id === configuration.store.selectedCategory)
                        section.property: configuration.searching ? "categoryTitle" : ""
                        section.delegate: Text {
                            required property string section
                            text: section
                            color: configuration.muted
                            font.family: configuration.uiFont
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            width: navigation.width - 6
                            elide: Text.ElideRight
                            leftPadding: 7
                            topPadding: 7
                            bottomPadding: 4
                        }
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                        Keys.onPressed: event => configuration.searchKey(event)
                        delegate: Button {
                            id: entry
                            required property var modelData
                            required property int index
                            readonly property bool selected: index === navigation.currentIndex
                            objectName: "settings-nav-" + modelData.id
                            width: Math.max(0, navigation.width - 6)
                            padding: frame.compactHeader ? 6 : 9
                            hoverEnabled: true
                            text: configuration.searching ? modelData.label : modelData.title
                            Accessible.name: text
                            Accessible.selected: selected
                            ToolTip.visible: hovered && entryLabel.truncated
                            ToolTip.text: text
                            ToolTip.delay: 500
                            onClicked: {
                                if (configuration.searching) configuration.activateResult(index);
                                else if (modelData.id === "devices" && configuration.deviceSection) configuration.loadedPage.backToDevices();
                                else configuration.store.selectedCategory = modelData.id;
                            }
                            background: Rectangle {
                                radius: 9
                                color: entry.selected ? configuration.selectionColor
                                    : entry.hovered || entry.down ? configuration.raised : "transparent"
                                border.width: entry.visualFocus ? 2 : entry.selected ? 1 : 0
                                border.color: entry.visualFocus ? configuration.accent : Qt.alpha(configuration.accent, 0.40)
                            }
                            contentItem: RowLayout {
                                spacing: 8
                                SessionIcon {
                                    visible: !configuration.searching && !frame.compactHeader && !!entry.modelData.icon
                                    implicitWidth: 18
                                    implicitHeight: 18
                                    name: entry.modelData.icon || ""
                                    color: entry.selected ? configuration.accent : configuration.muted
                                }
                                Text {
                                    id: entryLabel
                                    Layout.fillWidth: true
                                    text: entry.text
                                    textFormat: Text.PlainText
                                    wrapMode: configuration.searching ? Text.Wrap : Text.NoWrap
                                    elide: Text.ElideRight
                                    color: configuration.textColor
                                    font.family: configuration.uiFont
                                    font.pixelSize: frame.compactHeader ? 12 : 13
                                    font.weight: entry.selected ? Font.DemiBold : Font.Normal
                                }
                            }
                        }
                        Text {
                            objectName: "settings-search-empty"
                            visible: configuration.searching && !configuration.results.length
                            x: 7
                            y: 7
                            width: Math.max(0, parent.width - 14)
                            text: "No matching settings"
                            wrapMode: Text.Wrap
                            color: configuration.muted
                            font.family: configuration.uiFont
                            font.pixelSize: 12
                        }
                    }
                }
                Loader {
                    id: pageLoader
                    objectName: "settings-page-loader"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    onLoaded: Qt.callLater(configuration.revealPending)
                }
            }
            Pane {
                Layout.fillWidth: true
                padding: frame.compactHeader ? 6 : 8
                leftPadding: padding + 4
                background: Rectangle {
                    radius: 13
                    color: configuration.insetColor
                    border.width: 1
                    border.color: configuration.lineColor
                }
                contentItem: RowLayout {
                    spacing: 6
                    Text {
                        id: changeStatus
                        objectName: "settings-status"
                        text: configuration.store.sourceError || configuration.store.error || (configuration.store.busy ? "Applying changes…" : configuration.store.conflict ? "Settings changed elsewhere. Revert to reload." : configuration.store.dirty ? "Unsaved changes" : configuration.store.notice || (configuration.store.loaded ? "All changes saved" : "Loading settings…"))
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        color: configuration.store.sourceError || configuration.store.error || configuration.store.conflict
                            ? configuration.accent : configuration.store.dirty ? configuration.textColor : configuration.muted
                        font.family: configuration.uiFont
                        font.pixelSize: 12
                        Accessible.role: Accessible.StaticText
                        Accessible.name: text
                        HoverHandler { id: statusHover }
                        ToolTip.visible: statusHover.hovered && changeStatus.truncated
                        ToolTip.text: text
                    }
                    SettingsButton {
                        objectName: "settings-recover"
                        theme: configuration
                        text: "Recover"
                        visible: configuration.store.recoveryNeeded
                        enabled: !configuration.store.busy
                        onClicked: configuration.store.recover()
                    }
                    SettingsButton {
                        objectName: "settings-revert"
                        theme: configuration
                        text: "Revert"
                        enabled: configuration.store.loaded && !configuration.store.busy && (configuration.store.dirty || configuration.store.conflict)
                        onClicked: configuration.store.revert()
                    }
                    SettingsButton {
                        objectName: "settings-apply"
                        theme: configuration
                        text: "Apply"
                        primary: true
                        enabled: configuration.store.canApply
                        onClicked: configuration.store.apply()
                    }
                }
            }
        }
    }
    component ConfirmationDialog: Dialog {
        parent: configuration
        anchors.centerIn: parent
        width: Math.min(450, configuration.width - 24)
        padding: 20
        modal: true
        focus: true
        background: Rectangle {
            color: configuration.surface
            radius: 20
            border.width: 1
            border.color: Qt.alpha(configuration.textColor, 0.27)
        }
    }

    ConfirmationDialog {
        id: screenDialog
        objectName: "settings-screen-confirmation"
        visible: configuration.store.screenTest !== null
        closePolicy: Popup.NoAutoClose
        onOpened: keepScreen.forceActiveFocus()
        contentItem: ColumnLayout {
            Keys.onEscapePressed: configuration.store.decideScreen(false)
            spacing: 12
            Text {
                text: "Keep this screen configuration?"
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: configuration.textColor
                font.family: configuration.uiFont
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }
            Text {
                text: "Restoring the previous configuration in " + (configuration.store.screenTest ? configuration.store.screenTest.seconds : 0) + " seconds."
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: configuration.muted
                font.family: configuration.uiFont
                font.pixelSize: 13
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                SettingsButton {
                    objectName: "settings-screen-restore"
                    theme: configuration
                    text: "Restore previous"
                    onClicked: configuration.store.decideScreen(false)
                }
                SettingsButton {
                    id: keepScreen
                    objectName: "settings-screen-keep"
                    theme: configuration
                    text: "Keep changes"
                    primary: true
                    onClicked: configuration.store.decideScreen(true)
                }
            }
        }
    }
    ConfirmationDialog {
        id: closeDialog
        objectName: "settings-close-dialog"
        closePolicy: Popup.CloseOnEscape
        onClosed: configuration.focusForm()
        onOpened: stayButton.forceActiveFocus()
        contentItem: ColumnLayout {
            spacing: 12
            Text {
                text: "Save changes before closing?"
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: configuration.textColor
                font.family: configuration.uiFont
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }
            Text {
                text: "Apply your changes, discard them, or stay in Configuration."
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: configuration.muted
                font.family: configuration.uiFont
                font.pixelSize: 13
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                SettingsButton {
                    id: stayButton
                    objectName: "settings-close-stay"
                    theme: configuration
                    text: "Stay"
                    onClicked: closeDialog.reject()
                }
                SettingsButton {
                    objectName: "settings-close-discard"
                    theme: configuration
                    text: "Discard"
                    onClicked: { configuration.store.revert(); closeDialog.close(); configuration.closed(); }
                }
                SettingsButton {
                    objectName: "settings-close-apply"
                    theme: configuration
                    text: "Apply"
                    primary: true
                    enabled: configuration.store.canApply
                    onClicked: {
                        configuration.closeAfterApply = true;
                        closeDialog.close();
                        if (!configuration.store.apply()) configuration.closeAfterApply = false;
                    }
                }
            }
        }
    }
}
