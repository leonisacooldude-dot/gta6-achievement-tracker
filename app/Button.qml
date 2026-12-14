import QtQuick

Rectangle {
    id: root
    property string text
    property string icon
    property bool on: false        // picked (filters)
    signal clicked()
    implicitWidth: row.implicitWidth + 28
    implicitHeight: 34
    radius: 4
    color: on ? Theme.accent : area.containsMouse ? Theme.hover : Theme.raised
    border { width: activeFocus ? 2 : 0; color: Theme.text }
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    readonly property color ink: on ? Theme.accentText : Theme.text
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Icon { visible: root.icon !== ""; name: root.icon; size: 16; color: root.ink; anchors.verticalCenter: parent.verticalCenter }
        Text { visible: root.text !== ""; text: root.text; color: root.ink; font.pixelSize: Theme.normal; anchors.verticalCenter: parent.verticalCenter }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
