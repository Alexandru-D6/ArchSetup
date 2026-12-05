pragma ComponentBehavior: Bound
import QtQuick

Rectangle {
    id: background
    required property color surface
    required property color ink
    required property color accent
    required property bool light

    radius: 22
    border.width: 1
    border.color: Qt.alpha(light ? ink : accent, 0.28)
    gradient: Gradient {
        GradientStop { position: 0; color: Qt.alpha(Qt.tint(background.surface, Qt.alpha(background.accent, 0.08)), 0.76) }
        GradientStop { position: 1; color: Qt.alpha(background.surface, 0.64) }
    }
}
