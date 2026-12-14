// A small square with an achievement's icon: filled once it's unlocked. With `button` it can be
// clicked and reached with Tab.
import QtQuick

Rectangle {
    id: root
    required property var a
    property real size: 46
    property bool picked: false
    property bool button: false
    signal clicked()

    width: size; height: size; radius: size * 0.22
    color: a.unlocked ? Theme.accent : area.containsMouse ? Theme.hover : Theme.raised
    Behavior on color { ColorAnimation { duration: 120 } }
    activeFocusOnTab: button
    onActiveFocusChanged: if (activeFocus) clicked()
    Accessible.role: button ? Accessible.Button : Accessible.Graphic
    Accessible.name: a.hidden ? "Secret achievement" : a.name + (a.unlocked ? ", unlocked" : "")
    Accessible.onPressAction: clicked()

    Icon {
        anchors.centerIn: parent
        size: root.size * 0.54
        name: root.a.hidden ? "hidden" : root.a.kind
        color: root.a.unlocked ? Theme.accentText : Theme.dim
        opacity: root.a.unlocked ? 1 : root.a.hidden ? 0.5 : 0.8
    }
    Rectangle {      // how far along
        visible: root.a.progress > 0 && !root.a.hidden
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: root.size * 0.12 }
        height: 3; radius: 1.5
        color: Theme.hover
        Rectangle { width: parent.width * root.a.progress / 100; height: 3; radius: 1.5; color: Theme.bright }
    }
    Rectangle {
        visible: root.picked
        anchors { fill: parent; margins: -4 }
        radius: root.radius + 4
        color: "transparent"
        border { width: 2; color: Theme.text }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.button
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
