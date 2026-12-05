pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

TextField {
    id: field
    required property var theme
    implicitHeight: 40
    padding: 12
    color: theme.textColor
    placeholderTextColor: theme.muted || Qt.tint(theme.textColor, Qt.alpha(theme.surface, 0.24))
    selectionColor: theme.accent
    selectedTextColor: theme.accentText
    font.family: theme.uiFont
    font.pixelSize: 13
    selectByMouse: true
    background: Rectangle {
        radius: 10
        color: field.theme.surface
        border.width: field.activeFocus ? 2 : 1
        border.color: field.activeFocus ? field.theme.accent : Qt.alpha(field.theme.textColor, 0.16)
    }
}
