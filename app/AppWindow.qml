// The window: categories on the left, badges (or a list) in the middle, the picked one on the right.
// The overview shows everything as badges; a category, "Unlocked" and a search show rows.
import QtQuick
import Quickshell

FloatingWindow {
    id: win
    title: "GTA VI Achievements"
    implicitWidth: 1240
    implicitHeight: 820
    minimumSize: Qt.size(980, 560)
    color: Theme.base

    property string page: "all"      // "all", "got" or a kind
    property string slug: ""         // the picked one
    readonly property string query: search.text.trim().toLowerCase()
    readonly property bool rows: query !== "" || page !== "all"
    readonly property var shown: query !== "" ? Tracker.got.concat(Tracker.locked).filter(a => !a.hidden && (a.name + " " + a.how).toLowerCase().includes(query))
        : page === "got" ? Tracker.got : Tracker.ofKind(page)
    readonly property var near: Tracker.locked.filter(a => a.progress > 0 && !a.hidden).slice(0, 3)
    function go(to) { page = to; search.text = ""; }
    // Something to look at from the start: the latest unlock, else the first one that isn't secret.
    Component.onCompleted: slug = Qt.binding(() => (Tracker.got[0] ?? Tracker.locked[0])?.slug ?? "")

    Item {
        id: all
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: { if (profiles.visible) profiles.close(); else if (prefs.open) prefs.open = false; else if (sheet.visible) sheet.number = ""; else search.text = ""; }

        // ── Left: how far you are, and the categories ──
        Rectangle {
            id: left
            width: 250
            height: parent.height
            color: Theme.panel
            Ring {
                id: ring
                anchors.horizontalCenter: parent.horizontalCenter
                y: 32
                size: 148
                value: Tracker.score / Math.max(1, Tracker.total)
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: Tracker.score; color: Theme.text; font { pixelSize: 34; weight: Font.DemiBold } }
                Score { anchors.horizontalCenter: parent.horizontalCenter; value: "of " + Tracker.total; color: Theme.dim; size: 13 }
            }
            Text {
                id: count
                anchors { top: ring.bottom; topMargin: 14; horizontalCenter: parent.horizontalCenter }
                text: Tracker.count + " of " + Tracker.list.length + " unlocked"
                color: Theme.dim
                font.pixelSize: 13
            }
            Button {
                id: gear
                anchors { right: parent.right; rightMargin: 12; verticalCenter: who.verticalCenter }
                width: 44; height: 58
                radius: 8
                icon: "gear"
                Accessible.name: "Settings"
                onClicked: prefs.open = true
            }
            Rectangle {      // whose they are
                id: who
                anchors { left: parent.left; right: gear.left; rightMargin: 8; bottom: parent.bottom; bottomMargin: 12; leftMargin: 12 }
                height: 58
                radius: 8
                color: whoArea.containsMouse ? Theme.hover : Theme.raised
                border { width: activeFocus ? 2 : 0; color: Theme.text }
                activeFocusOnTab: true
                Keys.onReturnPressed: profiles.mode = "list"
                Keys.onSpacePressed: profiles.mode = "list"
                Accessible.role: Accessible.Button
                Accessible.name: "Profile: " + (Tracker.profile?.name ?? "none")
                Avatar { id: face; x: 10; anchors.verticalCenter: parent.verticalCenter; profile: Tracker.profile; size: 38 }
                Column {
                    anchors { left: face.right; leftMargin: 12; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Text { width: parent.width; text: Tracker.profile?.name ?? ""; textFormat: Text.PlainText; elide: Text.ElideRight; color: Theme.text; font { pixelSize: Theme.normal; weight: Font.DemiBold } }
                    Text { text: "Switch profile"; color: Theme.dim; font.pixelSize: 11 }
                }
                MouseArea { id: whoArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: profiles.mode = "list" }
            }
            Flickable {
                anchors { top: count.bottom; topMargin: 20; bottom: who.top; bottomMargin: 10; left: parent.left; right: parent.right; leftMargin: 18; rightMargin: 18 }
                contentHeight: nav.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: nav
                    width: parent.width
                    spacing: 2
                    Repeater {
                        model: [{ kind: "all", title: "Overview", icon: "grid" }, { kind: "got", title: "Unlocked", icon: "clock" }].concat(Tracker.kinds)
                        Rectangle {
                            id: item
                            required property var modelData
                            readonly property bool on: win.query === "" && win.page === modelData.kind
                            readonly property var of: Tracker.ofKind(modelData.kind)
                            width: nav.width
                            height: 38
                            radius: 6
                            color: on ? Theme.raised : area.containsMouse ? Qt.alpha(Theme.raised, 0.5) : "transparent"
                            border { width: activeFocus ? 2 : 0; color: Theme.text }
                            activeFocusOnTab: true
                            Keys.onReturnPressed: win.go(modelData.kind)
                            Keys.onSpacePressed: win.go(modelData.kind)
                            Accessible.role: Accessible.PageTab
                            Accessible.name: modelData.title
                            Icon { id: ic; x: 10; anchors.verticalCenter: parent.verticalCenter; name: item.modelData.icon ?? item.modelData.kind; size: 18; color: item.on ? Theme.text : Theme.dim }
                            Text { anchors { left: ic.right; leftMargin: 12; verticalCenter: parent.verticalCenter } text: item.modelData.title; color: item.on ? Theme.text : Theme.dim; font.pixelSize: Theme.normal }
                            Text {
                                visible: !item.modelData.icon
                                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                text: item.of.filter(a => a.unlocked).length + " / " + item.of.length
                                color: Theme.dim
                                font.pixelSize: Theme.small
                            }
                            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.go(item.modelData.kind) }
                        }
                    }
                }
            }
        }

        // ── Middle ──
        Item {
            id: middle
            anchors { left: left.right; leftMargin: 34; right: details.left; rightMargin: 24; top: parent.top; bottom: parent.bottom }
            Item {
                id: head
                y: 30
                width: parent.width - 10
                height: 36
                Text {
                    anchors { left: parent.left; right: box.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    text: win.query !== "" ? "Search" : win.page === "all" ? "Grand Theft Auto VI" : win.page === "got" ? "Unlocked"
                          : Tracker.kinds.find(k => k.kind === win.page)?.title ?? ""
                    color: Theme.text
                    elide: Text.ElideRight
                    font { pixelSize: 24; weight: Font.DemiBold }
                }
                Rectangle {
                    id: box
                    anchors.right: parent.right
                    width: 190; height: 36; radius: 8
                    color: Theme.raised
                    border { width: search.activeFocus ? 1.5 : 0; color: Theme.bright }
                    Icon { id: glass; x: 10; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 16; color: Theme.dim }
                    TextInput {
                        id: search
                        anchors { left: glass.right; leftMargin: 8; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        color: Theme.text
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.accentText
                        clip: true
                        activeFocusOnTab: true
                        font.pixelSize: 13
                        Accessible.name: "Search"
                        Text { visible: search.text === ""; text: "Search"; color: Theme.dim; font: search.font }
                    }
                }
            }
            Flow {       // unlocked numbers nobody has named yet
                id: unnamed
                anchors { top: head.bottom; topMargin: visible ? 14 : 0; left: parent.left; right: parent.right }
                height: visible ? implicitHeight : 0
                spacing: 8
                visible: Tracker.unknown.length > 0
                Text { text: "Unlocked, but which are they?"; color: Theme.dim; height: 34; verticalAlignment: Text.AlignVCenter; font.pixelSize: 13 }
                Repeater {
                    model: Tracker.unknown
                    Button { required property var modelData; icon: "question"; text: "Number " + modelData.id; onClicked: sheet.number = modelData.id }
                }
            }

            Flickable {  // the overview
                id: wall
                visible: !win.rows
                anchors { top: unnamed.bottom; topMargin: 18; bottom: parent.bottom; left: parent.left; leftMargin: -6; right: parent.right }
                leftMargin: 6
                contentHeight: groups.implicitHeight + 34
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: groups
                    y: 6
                    width: wall.width - 16
                    readonly property int badge: Math.max(36, Math.min(56, Math.floor((width - 11 * 9) / 12)))   // the longest row holds 12
                    spacing: 20
                    Column {
                        visible: win.near.length > 0
                        width: parent.width
                        spacing: 10
                        Text { text: "Closest to done"; color: Theme.text; font { pixelSize: 13; weight: Font.DemiBold } }
                        Row {
                            id: cards
                            width: parent.width
                            spacing: 10
                            Repeater {
                                model: win.near
                                Rectangle {
                                    id: card
                                    required property var modelData
                                    width: (cards.width - 20) / 3
                                    height: 66
                                    radius: 8
                                    color: cardArea.containsMouse ? Theme.hover : Theme.raised
                                    border { width: win.slug === modelData.slug ? 2 : 0; color: Theme.text }
                                    Text {
                                        anchors { left: parent.left; leftMargin: 14; right: pct.left; rightMargin: 6; top: parent.top; topMargin: 13 }
                                        text: card.modelData.name; color: Theme.text; elide: Text.ElideRight
                                        font { pixelSize: Theme.normal; weight: Font.DemiBold }
                                    }
                                    Text {
                                        id: pct
                                        anchors { right: parent.right; rightMargin: 14; top: parent.top; topMargin: 13 }
                                        text: card.modelData.progress + "%"; color: Theme.bright
                                        font { pixelSize: Theme.normal; weight: Font.DemiBold }
                                    }
                                    ProgressLine {
                                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 14 }
                                        height: 4
                                        color: Theme.panel
                                        value: card.modelData.progress / 100
                                    }
                                    MouseArea { id: cardArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.slug = card.modelData.slug }
                                }
                            }
                        }
                    }
                    Repeater {
                        model: Tracker.kinds
                        Column {
                            id: group
                            required property var modelData
                            readonly property var items: Tracker.ofKind(modelData.kind)
                            width: groups.width
                            spacing: 10
                            Row {
                                spacing: 8
                                Text { text: group.modelData.title; color: Theme.text; font { pixelSize: 13; weight: Font.DemiBold } }
                                Text { text: group.items.filter(a => a.unlocked).length + " / " + group.items.length; color: Theme.dim; font.pixelSize: 13 }
                            }
                            Flow {
                                width: parent.width
                                spacing: 9
                                Repeater {
                                    model: ScriptModel { values: group.items.map(a => a.slug) }
                                    Loader {
                                        id: cell
                                        required property string modelData
                                        readonly property var a: Tracker.find(modelData)
                                        active: a !== null
                                        sourceComponent: Badge { a: cell.a; size: groups.badge; button: true; picked: win.slug === cell.modelData; onClicked: win.slug = cell.modelData }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            ListView {   // a category, what's unlocked, or what the search found
                id: list
                visible: win.rows
                anchors { top: unnamed.bottom; topMargin: 18; bottom: parent.bottom; left: parent.left; leftMargin: -10; right: parent.right }
                bottomMargin: 20
                clip: true
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                model: ScriptModel { values: win.shown.map(a => a.slug) }
                delegate: Loader {
                    id: line
                    required property string modelData
                    readonly property var a: Tracker.find(modelData)
                    active: a !== null
                    width: list.width
                    sourceComponent: Entry { a: line.a; current: win.slug === line.modelData; onClicked: win.slug = line.modelData }
                }
                Text {
                    visible: list.count === 0 && Tracker.ready
                    anchors.centerIn: parent
                    text: win.query !== "" ? "Nothing found." : "Nothing unlocked yet."
                    color: Theme.dim
                    font.pixelSize: Theme.large
                }
            }
        }

        // ── Right ──
        Details { id: details; anchors.right: parent.right; width: 300; height: parent.height; a: Tracker.find(win.slug) }

        NameSheet { id: sheet; anchors.fill: parent }
        PrefsSheet { id: prefs; anchors.fill: parent }
        ProfileSheet { id: profiles; anchors.fill: parent }
    }
}
