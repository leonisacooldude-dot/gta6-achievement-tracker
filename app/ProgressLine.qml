import QtQuick

Rectangle {
    id: root
    property real value: 0       // 0-1
    height: 6
    radius: 3
    color: Theme.hover
    Rectangle {
        width: root.value > 0 ? Math.max(height, parent.width * Math.min(1, root.value)) : 0
        height: parent.height
        radius: parent.radius
        color: Theme.bright
        Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
    }
}
