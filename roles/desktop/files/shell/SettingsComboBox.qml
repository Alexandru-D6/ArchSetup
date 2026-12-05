pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

ComboBox {
    id: control
    required property var theme
    implicitHeight: 40
    rightPadding: indicator.width + 16
    hoverEnabled: true
    textRole: "name"
    valueRole: "id"
    font.family: theme.uiFont
    font.pixelSize: 13
    palette.buttonText: theme.textColor
    palette.text: theme.textColor
    palette.windowText: theme.textColor
    palette.window: theme.surface
    palette.base: theme.surface
    palette.button: theme.raised
    palette.highlight: theme.accent
    palette.highlightedText: theme.accentText
    indicator: SessionIcon {
        x: control.width - width - 9
        y: (control.height - height) / 2
        width: 18
        height: 18
        name: "chevron"
        rotation: 90
        color: control.activeFocus ? control.theme.accent : control.theme.muted || control.theme.textColor
    }
    background: Rectangle {
        radius: 10
        color: control.theme.surface
        border.width: control.activeFocus ? 2 : 1
        border.color: control.activeFocus ? control.theme.accent
            : Qt.alpha(control.theme.textColor, control.hovered ? 0.32 : 0.16)
    }
}
