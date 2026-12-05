pragma ComponentBehavior: Bound
import QtQuick
import "shared"

FocusScope {
    id: screen
    property string profile: ""
    property int clockRevision: 0
    property bool clockReady: false
    property bool batteryPresent: false
    property bool batteryCharging: false
    property bool powerConnected: false
    property bool batteryFull: false
    property real batteryPercentage: NaN
    property color accent: "#ffb1c8"
    property color accentText: "#56122e"
    property date date: new Date()
    property string dateCaption: ""
    property var clockPosition: null
    property alias controls: controls
    Timer { interval: 1000; running: true; repeat: true; onTriggered: screen.date = new Date() }
    Rectangle { anchors.fill: parent; color: controls.surface }
    Image {
        anchors.fill: parent
        source: screen.profile ? "file://" + screen.profile + "/assets/lock-wallpaper.jpg" : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle { anchors.fill: parent; color: Qt.alpha(controls.surface, 0.22) }
    MouseArea { anchors.fill: parent; onClicked: controls.focusPassword() }
    PlacedClock {
        id: clockGroup
        objectName: "lock-clock-group"
        position: screen.clockPosition
        safeTop: 64
        safeBottom: Math.max(140, controls.height + 44)
        readonly property real captionOffset: 12
        readonly property real dialSize: Math.max(1, Math.min(250, screen.width * 0.4, screen.height * 0.45,
            (screen.height - safeTop - safeBottom - captions.height - captionOffset) * 250 / 260))
        readonly property real dialHeight: dialSize * 260 / 250
        visible: screen.clockReady && screen.height - safeTop - safeBottom > captions.height + captionOffset + 4
        width: Math.min(screen.width - 32, Math.max(300, dialSize))
        height: dialHeight + captionOffset + captions.height
        defaultX: (screen.width - width) / 2
        defaultY: (screen.height - dialHeight) / 2
        Image {
            objectName: "lock-clock"
            anchors.horizontalCenter: parent.horizontalCenter
            width: clockGroup.dialSize
            height: clockGroup.dialHeight
            source: screen.profile ? "file://" + screen.profile + "/theme/lock-clock.png?revision=" + screen.clockRevision : ""
            cache: false
            asynchronous: true
            retainWhileLoading: true
        }
        Rectangle {
            id: captions
            y: clockGroup.dialHeight + clockGroup.captionOffset
            width: parent.width
            height: clockLabels.implicitHeight + 14
            radius: 14
            color: controls.insetColor
            border.width: 1
            border.color: controls.outline
            Column {
                id: clockLabels
                anchors.centerIn: parent
                width: parent.width - 16
                spacing: 3
                Text {
                    width: parent.width
                    text: "Locked"
                    color: controls.ink
                    font.family: controls.uiFont
                    font.pointSize: controls.fontSize
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }
                Text {
                    objectName: "lock-clock-date"
                    width: parent.width
                    text: screen.dateCaption || Qt.formatDateTime(screen.date, "dddd, MMMM d")
                    color: controls.muted
                    font.family: controls.uiFont
                    font.pointSize: controls.fontSize
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }
            }
        }
    }
    BatteryIndicator {
        objectName: "lock-battery"
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: 24
        width: Math.min(implicitWidth, screen.width - 48)
        present: screen.batteryPresent
        charging: screen.batteryCharging
        pluggedIn: screen.powerConnected
        fullyCharged: screen.batteryFull
        percentage: screen.batteryPercentage
        uiFont: controls.uiFont
        fontSize: Math.round(controls.fontSize * 4 / 3)
        barStyle: true
        surface: controls.insetColor
        textColor: controls.ink
        accent: screen.accent
        accentText: screen.accentText
    }
    LockControls {
        id: controls
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 20
        height: implicitHeight
        accent: screen.accent
        focus: true
    }
}
