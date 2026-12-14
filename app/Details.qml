// The window's right side: the picked achievement.
import QtQuick
import Quickshell

Rectangle {
    id: root
    property var a: null
    color: Theme.panel

    Column {
        visible: root.a !== null
        x: 28; y: 34
        width: parent.width - 56
        spacing: 14
        Loader { active: root.a !== null; sourceComponent: Badge { a: root.a; size: 92 } }
        Text {
            width: parent.width
            text: !root.a ? "" : root.a.hidden ? "Secret achievement" : root.a.name
            color: Theme.text
            wrapMode: Text.WordWrap
            font { pixelSize: 22; weight: Font.DemiBold }
        }
        Text {
            width: parent.width
            text: !root.a ? "" : root.a.hidden ? "Keep playing to unlock it. Revealing it may spoil the story." : root.a.how
            color: Theme.dim
            wrapMode: Text.WordWrap
            lineHeight: 1.15
            font.pixelSize: 15
        }
        Row {
            visible: (root.a?.progress ?? 0) > 0 && !root.a?.hidden
            width: parent.width
            spacing: 10
            ProgressLine { width: parent.width - 50; height: 5; value: (root.a?.progress ?? 0) / 100; anchors.verticalCenter: parent.verticalCenter }
            Text { text: (root.a?.progress ?? 0) + "%"; color: Theme.text; font.pixelSize: Theme.normal }
        }
        Score { value: root.a?.score ?? ""; size: 17 }
        Text {
            visible: root.a?.unlocked ?? false
            text: "Unlocked " + Tracker.when(root.a?.time ?? 0) + (root.a?.by === "hand" ? ", by hand" : "")
            color: Theme.dim
            font.pixelSize: 13
        }
        Rectangle {  // the picture taken as it unlocked
            visible: (root.a?.shot ?? "") !== "" && picture.status === Image.Ready
            width: parent.width
            height: width * 9 / 16
            radius: 8
            color: Theme.raised
            clip: true
            Image {
                id: picture
                anchors { fill: parent; margins: 3 }
                source: root.a?.shot ? "file://" + root.a.shot.split("/").map(encodeURIComponent).join("/") : ""
                sourceSize.width: 640
                asynchronous: true
                fillMode: Image.PreserveAspectFit
            }
            Accessible.role: Accessible.Button
            Accessible.name: "Open the screenshot"
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Quickshell.execDetached(["xdg-open", root.a.shot]) }
        }
        Item { width: 1; height: 2 }
        Button { visible: root.a?.hidden ?? false; icon: "hidden"; text: "Reveal it"; onClicked: Tracker.reveal(root.a.slug) }
        Button { visible: root.a !== null && !root.a.hidden && !root.a.unlocked; icon: "tick"; text: "I have this"; onClicked: Tracker.mark(root.a.slug, true) }
        Button { visible: (root.a?.unlocked ?? false) && root.a.assigned; icon: "question"; text: "Wrong name"; onClicked: Tracker.unassign(root.a.slug) }
        Button { visible: (root.a?.unlocked ?? false) && root.a.by === "hand"; icon: "close"; text: "Take it off"; onClicked: Tracker.mark(root.a.slug, false) }
    }
    Text {
        visible: root.a === null
        anchors.centerIn: parent
        text: "Pick an achievement"
        color: Theme.dim
        font.pixelSize: Theme.normal
    }
}
