pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Button {
    id: tile
    required property var theme
    required property string symbol
    property string subtitle: ""
    property bool selected: false
    property bool available: true
    property bool hasDetails: false
    signal detailsRequested()
    implicitHeight: 60
    padding: 9
    rightPadding: hasDetails ? 36 : 9
    hoverEnabled: true
    opacity: enabled ? 1 : 0.62
    Accessible.name: text
    Accessible.description: subtitle
    background: Rectangle {
        radius: 13
        color: tile.selected ? Qt.tint(tile.theme.raised, Qt.alpha(tile.theme.accent, tile.hovered || tile.down ? 0.25 : 0.14))
            : tile.hovered || tile.down ? tile.theme.raised : tile.theme.insetColor
        border.width: tile.visualFocus ? 2 : 1
        border.color: tile.visualFocus ? tile.theme.accent
            : tile.selected ? Qt.alpha(tile.theme.accent, 0.44) : tile.theme.lineColor
        Behavior on color {
            enabled: tile.visible && !tile.theme.reducedMotion
            ColorAnimation { duration: 110 }
        }
    }
    contentItem: RowLayout {
        spacing: 8
        Rectangle {
            Layout.preferredWidth: 30
            Layout.preferredHeight: 30
            radius: 9
            color: tile.selected ? tile.theme.accent : tile.theme.raised
            SessionIcon {
                anchors.centerIn: parent
                width: 20
                height: 20
                name: tile.symbol
                color: tile.selected ? tile.theme.accentText : tile.available ? tile.theme.textColor : tile.theme.muted
            }
        }
        ColumnLayout {
            spacing: 2
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: tile.text
                textFormat: Text.PlainText
                font.family: tile.theme.uiFont
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: tile.theme.textColor
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: tile.subtitle
                textFormat: Text.PlainText
                font.family: tile.theme.uiFont
                font.pixelSize: 11
                color: tile.theme.muted
                elide: Text.ElideRight
            }
        }
    }
    Button {
        id: details
        visible: tile.hasDetails
        anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 4 }
        width: 28
        height: 36
        padding: 5
        hoverEnabled: true
        Accessible.name: tile.text + " options"
        ToolTip.visible: hovered
        ToolTip.text: Accessible.name
        ToolTip.delay: 500
        onClicked: tile.detailsRequested()
        background: Rectangle {
            radius: 9
            color: details.hovered || details.down ? Qt.alpha(tile.theme.accent, 0.16) : "transparent"
            border.width: details.visualFocus ? 2 : 0
            border.color: tile.theme.accent
        }
        contentItem: SessionIcon { name: "chevron"; color: tile.theme.textColor; implicitWidth: 16; implicitHeight: 16 }
    }
}
