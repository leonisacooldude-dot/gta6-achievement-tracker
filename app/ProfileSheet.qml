// Profiles, over the window. `mode`: "" closed, "list" (switch), "new", "edit", "delete".
// Without any profile it shows "new" by itself and can't be closed.
import QtQuick
import QtQuick.Dialogs
import QtCore

Rectangle {
    id: sheet
    property string mode: ""
    property string id_: ""          // the profile being edited or deleted
    property string icon: "gold"
    property string colour: "theme"
    property string picture: ""      // the photo it has already
    property url photo               // one just chosen, still being fitted
    readonly property bool fitting: photo.toString() !== ""
    property string trouble: ""
    readonly property bool first: Tracker.ready && Tracker.profiles.length === 0
    readonly property string shown: first ? "new" : mode
    readonly property var of: Tracker.profiles.find(p => p.id === id_) ?? null
    readonly property bool fine: name.text.trim() !== "" && (!fitting || crop.ready)

    visible: shown !== ""
    color: first ? Theme.base : "#b0000000"
    onShownChanged: {
        if (shown !== "new" && shown !== "edit") return;
        const p = shown === "edit" ? of : null;
        name.text = p?.name ?? "";
        icon = p?.icon ?? "gold";
        colour = p?.colour ?? "theme";
        picture = p?.picture ?? "";
        photo = "";
        trouble = "";
        name.forceActiveFocus();
    }
    function edit(id) { id_ = id; mode = "edit"; }
    function close() { mode = ""; }
    function done() {
        if (!fine) return;
        const cmd = { cmd: shown === "edit" ? "profile-edit" : "profile-new", id: id_, name: name.text, icon: icon, colour: colour,
                      picture: fitting ? "new" : picture ? "keep" : "none" };
        if (!fitting) { Tracker.send(cmd); mode = ""; return; }
        crop.save(Tracker.folder + "/draft.png", saved => {
            if (saved) { Tracker.send(cmd); mode = ""; }
            else trouble = "That picture couldn't be saved.";
        });
    }
    function unreadable() {
        if (!crop.failed) return;
        photo = "";
        trouble = "That file isn't a picture this computer can read.";
    }
    function choose(url) { trouble = ""; photo = url; }
    FileDialog {
        id: files
        title: "Choose a picture"
        currentFolder: StandardPaths.writableLocation(StandardPaths.PicturesLocation)
        nameFilters: ["Pictures (*.png *.jpg *.jpeg *.webp *.gif *.bmp *.avif *.heic *.jxl)", "All files (*)"]
        onAccepted: sheet.choose(selectedFile)
    }
    MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: sheet.close(); onWheel: {} }

    Rectangle {
        anchors.centerIn: parent
        width: 460
        height: body.implicitHeight + 56
        radius: 14
        color: Theme.panel
        MouseArea { anchors.fill: parent }
        DropArea {   // or a picture dragged in from the file manager
            anchors.fill: parent
            enabled: sheet.shown === "new" || sheet.shown === "edit"
            keys: ["text/uri-list"]
            onDropped: drop => { if (drop.hasUrls && drop.urls[0].toString().startsWith("file:")) sheet.choose(drop.urls[0]); }
        }

        Column {
            id: body
            x: 28; y: 28
            width: parent.width - 56
            spacing: 18

            // ── Switch ──
            Text { visible: sheet.shown === "list"; text: "Profiles"; color: Theme.text; font { pixelSize: 22; weight: Font.DemiBold } }
            ListView {
                visible: sheet.shown === "list"
                width: parent.width
                height: Math.min(contentHeight, 320)
                clip: true
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds
                model: Tracker.profiles
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool on: modelData.id === Tracker.profile?.id
                    width: ListView.view.width
                    height: 62
                    radius: 8
                    color: on || area.containsMouse ? Theme.raised : "transparent"
                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { Tracker.send({ cmd: "profile-use", id: row.modelData.id }); sheet.close(); }
                    }
                    Avatar { id: face; x: 12; anchors.verticalCenter: parent.verticalCenter; profile: row.modelData; size: 40 }
                    Column {
                        anchors { left: face.right; leftMargin: 14; verticalCenter: parent.verticalCenter }
                        spacing: 3
                        Text { text: row.modelData.name; textFormat: Text.PlainText; color: Theme.text; font { pixelSize: 15; weight: Font.DemiBold } }
                        Text { text: row.modelData.count + " unlocked" + (row.on ? "  ·  in use" : ""); color: Theme.dim; font.pixelSize: Theme.small }
                    }
                    Row {
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        Button { text: "Edit"; color: "transparent"; onClicked: sheet.edit(row.modelData.id) }
                        Button { icon: "close"; color: "transparent"; Accessible.name: "Delete"; onClicked: { sheet.id_ = row.modelData.id; sheet.mode = "delete"; } }
                    }
                }
            }

            // ── New, edit ──
            Column {
                visible: sheet.shown === "new" || sheet.shown === "edit"
                width: parent.width
                spacing: 18
                Row {
                    spacing: 18
                    Avatar { visible: !sheet.fitting; profile: ({ icon: sheet.icon, colour: sheet.colour, picture: sheet.picture }); size: 68 }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: body.width - (sheet.fitting ? 0 : 86)
                        spacing: 5
                        Text { text: sheet.shown === "edit" ? "Edit profile" : sheet.first ? "Make your profile" : "New profile"; color: Theme.text; font { pixelSize: 22; weight: Font.DemiBold } }
                        Text {
                            width: parent.width
                            text: "It stays on this computer. No email, no password."
                            color: Theme.dim; wrapMode: Text.WordWrap; font.pixelSize: 13
                        }
                    }
                }
                Rectangle {
                    width: parent.width; height: 42; radius: 8
                    color: Theme.raised
                    border { width: name.activeFocus ? 1.5 : 0; color: Theme.bright }
                    TextInput {
                        id: name
                        anchors { left: parent.left; right: parent.right; margins: 14; verticalCenter: parent.verticalCenter }
                        color: Theme.text
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.accentText
                        clip: true
                        maximumLength: 24
                        activeFocusOnTab: true
                        font.pixelSize: 15
                        Accessible.name: "Name"
                        onAccepted: sheet.done()
                        Text { visible: name.text === ""; text: "Any name you like"; color: Theme.dim; font: name.font }
                    }
                }
                Column {     // fitting a photo
                    visible: sheet.fitting
                    width: parent.width
                    spacing: 10
                    PhotoCrop {
                        id: crop
                        anchors.horizontalCenter: parent.horizontalCenter
                        source: sheet.photo
                        onFailedChanged: if (failed) Qt.callLater(sheet.unreadable)
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Drag to move it, scroll to zoom"; color: Theme.dim; font.pixelSize: Theme.small }
                }
                Row {
                    spacing: 10
                    Button { icon: "camera"; text: sheet.fitting || sheet.picture ? "Another photo" : "Upload a photo"; onClicked: files.open() }
                    Button { visible: sheet.fitting || sheet.picture !== ""; text: "Use an icon"; onClicked: { sheet.photo = ""; sheet.picture = ""; } }
                }
                Text { visible: sheet.trouble !== ""; width: parent.width; text: sheet.trouble; color: Theme.text; wrapMode: Text.WordWrap; font.pixelSize: 13 }
                Flow {
                    visible: !sheet.fitting && sheet.picture === ""
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: Tracker.icons
                        Rectangle {
                            id: pick
                            required property string modelData
                            width: 43; height: 43; radius: 10
                            color: sheet.icon === modelData || pickArea.containsMouse ? Theme.hover : Theme.raised
                            border { width: sheet.icon === modelData || activeFocus ? 2 : 0; color: Theme.text }
                            activeFocusOnTab: true
                            Keys.onSpacePressed: sheet.icon = modelData
                            Keys.onReturnPressed: sheet.icon = modelData
                            Accessible.role: Accessible.RadioButton
                            Accessible.name: modelData
                            Icon { anchors.centerIn: parent; name: pick.modelData; size: 22; color: Theme.text }
                            MouseArea { id: pickArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sheet.icon = pick.modelData }
                        }
                    }
                }
                Row {
                    visible: !sheet.fitting && sheet.picture === ""
                    spacing: 12
                    Repeater {
                        model: Tracker.colours
                        Rectangle {
                            id: dot
                            required property string modelData
                            width: 32; height: 32; radius: 16
                            color: modelData === "theme" ? Theme.accent : modelData
                            border { width: sheet.colour === modelData || activeFocus ? 3 : 0; color: Theme.text }
                            activeFocusOnTab: true
                            Keys.onSpacePressed: sheet.colour = modelData
                            Keys.onReturnPressed: sheet.colour = modelData
                            Accessible.role: Accessible.RadioButton
                            Accessible.name: "Colour " + modelData
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sheet.colour = dot.modelData }
                        }
                    }
                }
            }

            // ── Delete ──
            Text {
                visible: sheet.shown === "delete"
                width: parent.width
                text: "Delete " + (sheet.of?.name ?? "") + " and its " + (sheet.of?.count ?? 0) + " achievements? This can't be undone."
                textFormat: Text.PlainText
                color: Theme.text; wrapMode: Text.WordWrap; font.pixelSize: 17
            }

            Row {
                anchors.right: parent.right
                spacing: 10
                Button { visible: !sheet.first; text: sheet.shown === "list" ? "Close" : "Cancel"; onClicked: sheet.mode = sheet.shown === "list" ? "" : "list" }
                Button { visible: sheet.shown === "list"; on: true; text: "New profile"; onClicked: sheet.mode = "new" }
                Button {
                    visible: sheet.shown === "new" || sheet.shown === "edit"
                    on: true
                    opacity: sheet.fine ? 1 : 0.4
                    text: sheet.shown === "edit" ? "Save" : "Create"
                    onClicked: sheet.done()
                }
                Button { visible: sheet.shown === "delete"; on: true; text: "Delete"; onClicked: { Tracker.send({ cmd: "profile-delete", id: sheet.id_ }); sheet.mode = "list"; } }
            }
        }
    }
}
