// "Which achievement is number 12?" over the window. `number` empty = closed.
import QtQuick

Rectangle {
    id: sheet
    property string number: ""
    property bool secrets: false
    visible: number !== ""
    onVisibleChanged: secrets = false
    color: "#b0000000"
    MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: sheet.number = ""; onWheel: {} }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(560, parent.width - 40)
        height: Math.min(640, parent.height - 40)
        radius: 12
        color: Theme.panel
        MouseArea { anchors.fill: parent }
        Column {
            id: ask
            x: 22; y: 20
            width: parent.width - 44
            spacing: 10
            Text { text: "Which achievement is number " + sheet.number + "?"; color: Theme.text; font { pixelSize: 20; weight: Font.DemiBold } }
            Text {
                width: parent.width
                text: "Pick the one you unlocked on " + Tracker.when(Tracker.unknown.find(u => u.id === sheet.number)?.time ?? 0)
                      + ". It's remembered. If it turns out wrong, pick it in the window and click \"Wrong name\"."
                color: Theme.dim
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.normal
            }
            Button { icon: sheet.secrets ? "tick" : "hidden"; on: sheet.secrets; text: "Show secret ones (spoilers)"; onClicked: sheet.secrets = !sheet.secrets }
        }
        ListView {
            anchors { top: ask.bottom; topMargin: 12; bottom: cancel.top; bottomMargin: 12; left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12 }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: Tracker.locked.filter(a => !a.hidden || sheet.secrets)
            delegate: Entry {
                required property var modelData
                a: Object.assign({}, modelData, { hidden: false })
                width: ListView.view.width
                onClicked: { Tracker.assign(sheet.number, modelData.slug); sheet.number = ""; }
            }
        }
        Button { id: cancel; anchors { right: parent.right; bottom: parent.bottom; margins: 20 } text: "Cancel"; onClicked: sheet.number = "" }
    }
}
