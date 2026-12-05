pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: frame
    default property alias content: body.data
    property alias headerControls: tools.data
    property alias bodyItem: body
    property string title: ""
    property string closeObjectName: "window-close"
    property bool closeEnabled: true
    property bool inset: true
    property string uiFont: "DejaVu Sans"
    property color raised: "#ffe7eb"
    property color textColor: "#3d2c32"
    property color accent: "#bd0056"
    property color accentText: "#ffffff"
    readonly property int padding: width < 600 ? 16 : 24
    readonly property bool compactHeader: width < 560
    signal closeRequested()

    anchors.centerIn: parent
    width: inset ? Math.min(1360, parent.width - (parent.width < 600 ? 16 : 48)) : parent.width
    height: inset ? Math.min(840, parent.height - (parent.height < 400 ? 16 : 80)) : parent.height
    radius: 24
    color: "#fff8f9"
    border.width: 1
    border.color: Qt.alpha(textColor, 0.27)
    gradient: Gradient {
        GradientStop { position: 0; color: Qt.tint(frame.color, Qt.alpha(frame.accent, 0.055)) }
        GradientStop { position: 0.45; color: frame.color }
        GradientStop { position: 1; color: frame.color }
    }
    // Each consumer owns its own dismissal policy, including backdrop clicks.
    MouseArea { anchors.fill: parent }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: frame.padding
        spacing: frame.compactHeader ? 10 : 14
        GridLayout {
            Layout.fillWidth: true
            columnSpacing: 10
            rowSpacing: 7
            Text {
                Layout.row: 0
                Layout.column: 0
                Layout.fillWidth: true
                text: frame.title
                color: frame.textColor
                font.family: frame.uiFont
                font.pixelSize: frame.compactHeader ? 19 : 21
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            RowLayout {
                id: tools
                Layout.row: frame.compactHeader ? 1 : 0
                Layout.column: frame.compactHeader ? 0 : 1
                Layout.columnSpan: frame.compactHeader ? 3 : 1
                Layout.fillWidth: true
                Layout.preferredWidth: 320
                Layout.maximumWidth: frame.compactHeader ? Infinity : 360
                visible: children.length > 0
            }
            SettingsButton {
                Layout.row: 0
                Layout.column: 2
                Layout.alignment: Qt.AlignRight
                objectName: frame.closeObjectName
                theme: frame
                enabled: frame.closeEnabled
                implicitWidth: 34
                implicitHeight: 34
                padding: 8
                hoverEnabled: true
                Accessible.name: "Close " + frame.title.toLowerCase()
                ToolTip.visible: hovered
                ToolTip.text: Accessible.name
                ToolTip.delay: 500
                contentItem: SessionIcon {
                    name: "close"
                    implicitWidth: 18
                    implicitHeight: 18
                    color: frame.textColor
                }
                onClicked: frame.closeRequested()
            }
        }
        Item {
            id: body
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }
}
