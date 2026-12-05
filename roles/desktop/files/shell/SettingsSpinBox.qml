pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

SpinBox {
    id: control
    required property var theme

    implicitHeight: 36
    padding: 4
    hoverEnabled: true
    font.family: theme.uiFont
    font.pixelSize: 13
    palette.text: theme.textColor
    palette.highlight: theme.accent
    palette.highlightedText: theme.accentText

    component StepIndicator: Rectangle {
        id: step
        required property string label
        required property bool pressed
        required property bool hovered

        implicitWidth: 28
        implicitHeight: 28
        y: control.topPadding
        height: control.availableHeight
        radius: 7
        color: step.pressed || step.hovered ? control.theme.raised : "transparent"
        Text {
            anchors.centerIn: parent
            text: step.label
            font.family: control.theme.uiFont
            font.pixelSize: 16
            color: step.enabled ? control.theme.textColor : control.theme.muted
        }
    }

    down.indicator: StepIndicator {
        x: control.mirrored ? control.width - width - control.padding : control.padding
        label: "−"
        hovered: control.down.hovered
        pressed: control.down.pressed
    }
    up.indicator: StepIndicator {
        x: control.mirrored ? control.padding : control.width - width - control.padding
        label: "+"
        hovered: control.up.hovered
        pressed: control.up.pressed
    }
    background: Rectangle {
        implicitWidth: 112
        radius: 10
        color: control.theme.surface
        border.width: control.visualFocus ? 2 : 1
        border.color: control.visualFocus ? control.theme.accent : control.theme.lineColor
    }
}
