pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes

Rectangle {
    id: indicator
    property bool present: false
    property bool charging: false
    property bool pluggedIn: false
    property bool fullyCharged: false
    property real percentage: NaN
    property bool interactive: false
    property bool barStyle: false
    property bool compact: false
    property bool showIcon: true
    property string uiFont: "DejaVu Sans"
    property int fontSize: 13
    property color surface: "#35242c"
    property color textColor: "#f9e2e8"
    property color accent: "#ffb1c8"
    property color accentText: "#56122e"
    readonly property bool valid: present && Number.isFinite(percentage) && percentage >= 0 && percentage <= 100
    readonly property bool externalPower: charging || pluggedIn
    readonly property string stateLabel: charging ? "Charging" : pluggedIn ? (fullyCharged || percentage >= 100 ? "Charged" : "Plugged in") : "Battery"
    readonly property string label: (externalPower && !compact ? stateLabel + " · " : "") + Math.round(percentage) + "%"
    readonly property color labelColor: externalPower && !barStyle ? accentText : textColor
    readonly property int horizontalInset: barStyle ? (compact ? 7 : 9) : 12
    signal clicked()
    visible: valid
    implicitWidth: Math.ceil(caption.implicitWidth) + 2 * horizontalInset + (showIcon && (externalPower || barStyle) ? 20 : 0)
    implicitHeight: barStyle ? 32 : Math.max(30, Math.ceil(caption.implicitHeight) + 12)
    radius: barStyle ? 11 : height / 2
    color: externalPower ? (barStyle ? Qt.tint(surface, Qt.alpha(accent, 0.14)) : accent) : surface
    border.width: activeFocus ? 2 : barStyle ? 1 : 0
    border.color: activeFocus ? labelColor : externalPower ? Qt.alpha(accent, 0.50) : Qt.alpha(textColor, 0.27)
    activeFocusOnTab: interactive
    Accessible.role: interactive ? Accessible.Button : Accessible.StaticText
    Accessible.name: stateLabel + " " + Math.round(percentage) + "%"
    Accessible.onPressAction: if (interactive) clicked()
    Keys.onReturnPressed: if (interactive) clicked()
    Keys.onSpacePressed: if (interactive) clicked()
    TapHandler { enabled: indicator.interactive; onTapped: indicator.clicked() }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: indicator.horizontalInset
        anchors.rightMargin: indicator.horizontalInset
        spacing: 6
        Item {
            visible: indicator.showIcon && indicator.barStyle && !indicator.externalPower
            Layout.preferredWidth: 14
            Layout.preferredHeight: 10
            Rectangle {
                width: 12
                height: parent.height
                radius: 2
                color: "transparent"
                border.color: indicator.textColor
                Rectangle {
                    x: 2
                    y: 2
                    width: Math.round(Math.max(0, Math.min(1, indicator.percentage / 100)) * 8)
                    height: 6
                    radius: 1
                    color: indicator.accent
                }
            }
            Rectangle {
                x: 12
                y: 3
                width: 2
                height: 4
                radius: 1
                color: indicator.textColor
            }
        }
        Shape {
            objectName: "battery-power-icon"
            visible: indicator.showIcon && indicator.externalPower
            Layout.preferredWidth: 14
            Layout.preferredHeight: 18
            ShapePath {
                fillColor: indicator.barStyle ? indicator.accent : indicator.labelColor
                strokeWidth: -1
                startX: 8; startY: 0
                PathLine { x: 1; y: 10 }
                PathLine { x: 6; y: 10 }
                PathLine { x: 5; y: 18 }
                PathLine { x: 13; y: 7 }
                PathLine { x: 8; y: 7 }
                PathLine { x: 8; y: 0 }
            }
        }
        Text {
            id: caption
            objectName: "battery-label"
            Layout.fillWidth: true
            text: indicator.label
            textFormat: Text.PlainText
            color: indicator.labelColor
            font.family: indicator.uiFont
            font.pixelSize: indicator.fontSize
            font.weight: indicator.barStyle || indicator.externalPower ? Font.DemiBold : Font.Normal
            elide: Text.ElideRight
        }
    }
}
