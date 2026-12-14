// The settings, over the window.
import QtQuick

Rectangle {
    id: sheet
    property bool open: false
    visible: open
    onVisibleChanged: Camera.said = ""
    color: "#b0000000"
    MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: sheet.open = false; onWheel: {} }
    Rectangle {
        anchors.centerIn: parent
        width: 480
        height: body.implicitHeight + 56
        radius: 14
        color: Theme.panel
        MouseArea { anchors.fill: parent }
        Column {
            id: body
            x: 28; y: 28
            width: parent.width - 56
            spacing: 22
            Text { text: "Settings"; color: Theme.text; font { pixelSize: 22; weight: Font.DemiBold } }
            Switch { width: parent.width; title: "Sound"; note: "A short chime with the popup."; on: Prefs.sound; onToggled: Prefs.set("sound", !Prefs.sound) }
            Switch {
                width: parent.width
                title: "Xbox button opens the panel"
                note: "The home button of any controller. While the panel is open, the game doesn't get the controller."
                on: Prefs.padButton
                onToggled: Prefs.set("padButton", !Prefs.padButton)
            }
            Switch {
                width: parent.width
                title: "Screenshot when something unlocks"
                note: Camera.tools.length ? "Saved in " + Camera.folder : "Needs Spectacle, grim, Flameshot or GNOME Screenshot. None is installed."
                on: Prefs.screenshots && Camera.tools.length > 0
                onToggled: if (Camera.tools.length) Prefs.set("screenshots", !Prefs.screenshots)
            }
            Column {
                visible: Prefs.screenshots && Camera.tools.length > 0
                width: parent.width
                spacing: 10
                Flow {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: Camera.tools
                        Button {
                            required property string modelData
                            required property int index
                            text: modelData
                            on: Camera.tool === modelData || Camera.tool === "auto" && index === 0
                            onClicked: Prefs.set("screenshotTool", modelData)
                        }
                    }
                    Button { text: "Try it"; icon: "camera"; color: "transparent"; onClicked: Camera.shoot("", "Test") }
                }
                Text { visible: Camera.said !== ""; width: parent.width; text: Camera.said; textFormat: Text.PlainText; color: Theme.dim; wrapMode: Text.Wrap; font.pixelSize: Theme.small }
            }
            Button { anchors.right: parent.right; text: "Close"; onClicked: sheet.open = false }
        }
    }
}
