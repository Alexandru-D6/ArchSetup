pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: row
    default property alias content: body.data
    required property var metadata
    required property var theme
    property bool highlighted: false
    property bool showLabel: true
    property bool inlineControl: false
    property string error: ""
    readonly property int inset: width < 360 ? 10 : 14
    readonly property bool horizontal: inlineControl && width >= 480
    readonly property int controlWidth: Math.min(280, Math.round(width * 0.42))
    implicitHeight: grid.implicitHeight + 2 * inset
    radius: 13
    color: highlighted ? theme.selectionColor : theme.insetColor
    border.width: highlighted ? 2 : 1
    border.color: highlighted ? theme.accent : theme.lineColor

    GridLayout {
        id: grid
        anchors.fill: parent
        anchors.margins: row.inset
        columns: row.horizontal ? 2 : 1
        rowSpacing: 8
        columnSpacing: 18
        ColumnLayout {
            Layout.row: 0
            Layout.column: 0
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 4
            Text {
                visible: row.showLabel
                text: row.metadata.label
                color: row.theme.textColor
                font.family: row.theme.uiFont
                font.pixelSize: 14
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Text {
                text: row.metadata.description
                color: row.theme.muted
                font.family: row.theme.uiFont
                font.pixelSize: 12
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }
        ColumnLayout {
            id: body
            Layout.row: row.horizontal ? 0 : 1
            Layout.column: row.horizontal ? 1 : 0
            Layout.fillWidth: true
            Layout.minimumWidth: row.horizontal ? row.controlWidth : 0
            Layout.preferredWidth: row.horizontal ? row.controlWidth : -1
            Layout.maximumWidth: row.horizontal ? row.controlWidth : Infinity
            spacing: 8
        }
        Text {
            visible: text.length > 0
            text: row.error
            textFormat: Text.PlainText
            color: row.theme.accent
            font.family: row.theme.uiFont
            font.pixelSize: 12
            wrapMode: Text.Wrap
            Layout.row: row.horizontal ? 1 : 2
            Layout.column: 0
            Layout.columnSpan: grid.columns
            Layout.fillWidth: true
        }
    }
}
