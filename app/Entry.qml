// One achievement as a row: in the guide, and in the window's lists.
import QtQuick

Rectangle {
    id: root
    required property var a
    property bool current: false
    property bool dates: true        // show when it was unlocked
    property string secret: "Keep playing to unlock it"     // said about a secret one
    signal clicked()
    implicitHeight: Math.max(60, col.implicitHeight + 20)
    radius: 8
    color: current ? Theme.raised : area.containsMouse ? Qt.alpha(Theme.raised, 0.6) : "transparent"
    Accessible.role: Accessible.ListItem
    Accessible.name: a.hidden ? "Secret achievement" : a.name

    Badge { id: badge; x: 10; anchors.verticalCenter: parent.verticalCenter; a: root.a; size: 40 }
    Column {
        id: col
        anchors { left: badge.right; leftMargin: 14; right: side.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
        spacing: 3
        Text {
            width: parent.width
            text: root.a.hidden ? "Secret achievement" : root.a.name
            color: root.a.unlocked ? Theme.text : Qt.alpha(Theme.text, 0.8)
            elide: Text.ElideRight
            font { pixelSize: Theme.normal; weight: Font.DemiBold }
        }
        Text {
            width: parent.width
            text: root.a.hidden ? root.secret : root.a.how
            color: Theme.dim
            wrapMode: Text.WordWrap
            font.pixelSize: Theme.small
        }
    }
    Column {
        id: side
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        spacing: 3
        Score { anchors.right: parent.right; value: root.a.score; color: root.a.unlocked ? Theme.text : Theme.dim; size: 13 }
        Text {
            anchors.right: parent.right
            visible: text !== ""
            text: root.a.unlocked ? (root.dates ? Tracker.when(root.a.time) : "") : root.a.progress > 0 && !root.a.hidden ? root.a.progress + "%" : ""
            color: Theme.dim
            font.pixelSize: 11
        }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
