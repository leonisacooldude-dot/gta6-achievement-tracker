// A line of text with a switch at its end.
import QtQuick

Item {
    id: root
    property string title
    property string note
    property bool on: false
    signal toggled()
    implicitHeight: words.implicitHeight
    activeFocusOnTab: true
    Keys.onSpacePressed: toggled()
    Keys.onReturnPressed: toggled()
    Accessible.role: Accessible.CheckBox
    Accessible.name: title
    Accessible.checked: on
    Column {
        id: words
        anchors { left: parent.left; right: track.left; rightMargin: 16 }
        spacing: 3
        Text { text: root.title; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
        Text { width: parent.width; text: root.note; color: Theme.dim; wrapMode: Text.WordWrap; font.pixelSize: 13 }
    }
    Rectangle {
        id: track
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: 44; height: 24; radius: 12
        color: root.on ? Theme.accent : Theme.hover
        border { width: root.activeFocus ? 2 : 0; color: Theme.text }
        Behavior on color { ColorAnimation { duration: 120 } }
        Rectangle {
            x: root.on ? 23 : 3; y: 3
            width: 18; height: 18; radius: 9
            color: root.on ? Theme.accentText : Theme.dim
            Behavior on x { NumberAnimation { duration: 120 } }
        }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled() }
}
