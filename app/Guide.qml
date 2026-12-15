// The panel that slides in from the left, over the game. Esc or a click beside it closes it;
// up and down move, Enter reveals a secret one. On a controller: A and B.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: win
    signal gone()
    signal openWindow()
    property bool leaving: false
    property bool padUsed: false     // show what its buttons do
    property real now: Date.now()    // for the playtime, which goes on while the panel is open
    Timer { running: Tracker.session >= 0; interval: 1000; repeat: true; onTriggered: win.now = Date.now() }
    function pad(word) {
        if (word === "up") step(-1);
        else if (word === "down") step(1);
        else if (word === "act") list.currentItem?.act?.();
        else if (word === "back") close();
    }
    function step(by) {              // past the headings, round at the ends
        const n = list.rows.length;
        for (let i = list.currentIndex, k = 0; k < n; k++) {
            i = i < 0 && by < 0 ? n - 1 : (i + by + n) % n;
            if (typeof list.rows[i] !== "string") {
                list.currentIndex = i;
                if (i === 1) list.positionViewAtBeginning();
                return;
            }
        }
    }
    function close() { if (!leaving) { leaving = true; slideOut.start(); } }

    screen: Prefs.screen ?? Quickshell.screens[0] ?? null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "gta-achievements-guide"

    Rectangle { id: shade; anchors.fill: parent; color: "#000000"; opacity: 0 }
    MouseArea { anchors.fill: parent; onClicked: win.close() }

    Rectangle {
        id: panel
        width: 440
        height: parent.height
        x: -width
        color: Theme.panel
        focus: true
        Keys.onEscapePressed: win.close()
        Keys.onUpPressed: win.step(-1)
        Keys.onDownPressed: win.step(1)
        Keys.onReturnPressed: list.currentItem?.act?.()
        MouseArea { anchors.fill: parent }

        Row {
            id: head
            x: 26; y: 30
            spacing: 20
            Ring {
                size: 92; line: 7
                value: Tracker.score / Math.max(1, Tracker.total)
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: Tracker.score; color: Theme.text; font { pixelSize: 24; weight: Font.DemiBold } }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Row {
                    spacing: 10
                    Avatar { visible: Tracker.profile !== null; profile: Tracker.profile; size: 28; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        width: Math.min(implicitWidth, panel.width - 176 - playtime.width - 20)
                        text: Tracker.profile?.name ?? "Achievements"
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: Theme.text
                        font { pixelSize: 22; weight: Font.DemiBold }
                    }
                }
                Text { text: Tracker.count + " of " + Tracker.list.length + " unlocked"; color: Theme.dim; font.pixelSize: Theme.normal }
                Score { value: Tracker.score + " / " + Tracker.total; color: Theme.dim; size: Theme.normal }
            }
        }

        // Top right: how long this game has been running, and in all (for the profile in use)
        Column {
            id: playtime
            readonly property bool playing: Tracker.session >= 0
            visible: playing || Tracker.profile !== null
            anchors { top: parent.top; topMargin: 40; right: parent.right; rightMargin: 26 }
            spacing: 3
            Row {
                anchors.right: parent.right
                spacing: 7
                Icon { name: "clock"; size: 17; color: Theme.dim; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: Tracker.span(playtime.playing ? Tracker.sessionAt(win.now) : Tracker.playedAt(win.now))
                    color: Theme.text
                    font { pixelSize: Theme.large; weight: Font.DemiBold }
                }
            }
            Text { anchors.right: parent.right; text: playtime.playing ? "this session" : "played in all"; color: Theme.dim; font.pixelSize: Theme.small }
            Text {
                visible: playtime.playing && Tracker.profile !== null
                anchors.right: parent.right
                text: Tracker.span(Tracker.playedAt(win.now)) + " in all"
                color: Theme.dim
                font.pixelSize: Theme.small
            }
        }

        ListView {
            id: list
            anchors { top: head.bottom; topMargin: 18; bottom: foot.top; bottomMargin: 12; left: parent.left; right: parent.right }
            leftMargin: 16; rightMargin: 16
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationWraps: true
            highlightMoveDuration: 120
            currentIndex: -1
            // Rows and headings. Kept in place when only a detail changes, so it doesn't jump to the top.
            readonly property var rows: [].concat(
                Tracker.got.length ? ["Unlocked"] : [], Tracker.got, Tracker.locked.length ? ["Locked"] : [], Tracker.locked)
            model: ScriptModel { values: list.rows.map(r => typeof r === "string" ? r : r.slug) }
            delegate: Item {
                id: row
                required property string modelData
                required property int index
                readonly property var a: Tracker.find(modelData)
                function act() { if (a?.hidden) Tracker.reveal(a.slug); }
                width: list.width - 32
                height: a ? entry.height : 30
                Text {
                    visible: !row.a
                    text: row.modelData
                    color: Theme.dim
                    anchors { bottom: parent.bottom; bottomMargin: 4; left: parent.left; leftMargin: 10 }
                    font { pixelSize: Theme.normal; weight: Font.DemiBold }
                }
                Loader {
                    id: entry
                    active: row.a !== null
                    width: parent.width
                    sourceComponent: Entry { a: row.a; secret: win.padUsed ? "Press A to reveal it" : "Click to reveal it"; current: row.ListView.isCurrentItem; onClicked: { list.currentIndex = row.index; row.act(); } }
                }
            }
        }
        Row {
            id: foot
            anchors { bottom: parent.bottom; bottomMargin: 24; left: parent.left; leftMargin: 24 }
            spacing: 10
            Button {
                icon: "grid"
                text: Tracker.profile === null ? "Make your profile" : Tracker.unknown.length ? "All achievements (" + Tracker.unknown.length + " to name)" : "All achievements"
                onClicked: { win.close(); win.openWindow(); }
            }
            Text { visible: win.padUsed; anchors.verticalCenter: parent.verticalCenter; leftPadding: 10; text: "B to close"; color: Theme.dim; font.pixelSize: Theme.normal }
        }
    }

    ParallelAnimation {
        running: true
        NumberAnimation { target: panel; property: "x"; to: 0; duration: 260; easing.type: Easing.OutCubic }
        NumberAnimation { target: shade; property: "opacity"; to: 0.45; duration: 260 }
    }
    ParallelAnimation {
        id: slideOut
        NumberAnimation { target: panel; property: "x"; to: -panel.width; duration: 200; easing.type: Easing.InCubic }
        NumberAnimation { target: shade; property: "opacity"; to: 0; duration: 200 }
        onFinished: win.gone()
    }
}
