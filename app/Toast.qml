// The popup: a disc pops up at the bottom of the screen, opens into a pill, and folds away again.
// Clicks go through it. Several unlocks wait their turn. The last of all has its own: Finale.qml.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: win
    property var queue: []
    property var now: null           // {title, name, score, rare, all}
    readonly property bool busy: now !== null
    signal started()
    signal opened()                  // the words can be read

    function add(entry) { queue = queue.concat([entry]); if (!busy) next(); }
    function next() {
        if (!queue.length) { now = null; return; }
        now = queue[0];
        queue = queue.slice(1);
        started();
        if (now.all) finale.item.play(); else show.restart();
    }

    visible: busy
    screen: Prefs.screen ?? Quickshell.screens[0] ?? null
    anchors.bottom: true
    margins.bottom: 70
    implicitWidth: 720
    implicitHeight: 130
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "gta-achievements-popup"

    Loader {
        id: finale
        anchors.centerIn: parent
        active: win.now?.all ?? false
        sourceComponent: Finale {
            title: win.now?.title ?? ""; name: win.now?.name ?? ""; score: win.now?.score ?? 0
            room: win.width - 60
            onOpened: win.opened()
            onFinished: Qt.callLater(win.next)
        }
    }

    RectangularShadow {
        visible: !finale.active
        anchors.fill: pill
        radius: pill.radius
        blur: 30
        color: "#000000"
        opacity: 0.5 * pill.opacity
        scale: pill.scale
    }
    Rectangle {
        id: pill
        visible: !finale.active
        property real open: 0        // 0 = the disc, 1 = the whole pill
        readonly property int full: Math.min(win.width - 60, height + words.implicitWidth + 44)
        anchors.centerIn: parent
        width: height + (full - height) * open
        height: 76
        radius: height / 2
        color: Theme.panel
        scale: 0
        opacity: 0

        Rectangle {
            id: disc
            x: 6; y: 6
            width: parent.height - 12; height: width; radius: width / 2
            color: Theme.accent
            Icon {
                anchors.centerIn: parent
                name: win.now?.rare ? "gem" : "trophy"
                size: 36
                color: Theme.accentText
            }
            Rectangle {              // a ring that runs outwards as the disc lands
                id: ring
                anchors.centerIn: parent
                width: parent.width; height: width; radius: width / 2
                color: "transparent"
                border { width: 3; color: Theme.bright }
                opacity: 0
            }
        }
        Item {                       // the words, uncovered from the left as the pill opens
            x: pill.height + 6
            width: Math.max(0, pill.width - x - 20)
            height: parent.height
            clip: true
            Column {
                id: words
                opacity: Math.max(0, pill.open * 2 - 1)
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Text {
                    text: win.now?.title ?? ""
                    color: Theme.text
                    font { pixelSize: Theme.large; weight: Font.DemiBold }
                }
                Row {
                    spacing: 10
                    Score {
                        visible: (win.now?.score ?? -1) >= 0
                        value: win.now?.score ?? ""
                        color: Theme.dim
                        size: 15
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: win.now?.name ?? ""
                        width: Math.min(implicitWidth, 480)
                        elide: Text.ElideRight
                        color: Theme.dim
                        font.pixelSize: 16
                    }
                }
            }
        }
    }

    SequentialAnimation {
        id: show
        PropertyAction { target: pill; property: "open"; value: 0 }
        ParallelAnimation {
            NumberAnimation { target: pill; property: "scale"; from: 0.2; to: 1; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
            NumberAnimation { target: pill; property: "opacity"; from: 0; to: 1; duration: 160 }
            NumberAnimation { target: ring; property: "scale"; from: 1; to: 1.5; duration: 600; easing.type: Easing.OutCubic }
            NumberAnimation { target: ring; property: "opacity"; from: 0.9; to: 0; duration: 600 }
        }
        NumberAnimation { target: pill; property: "open"; to: 1; duration: 480; easing.type: Easing.InOutCubic }
        PauseAnimation { duration: 250 }
        ScriptAction { script: win.opened() }
        PauseAnimation { duration: 4950 }
        NumberAnimation { target: pill; property: "open"; to: 0; duration: 380; easing.type: Easing.InOutCubic }
        ParallelAnimation {
            NumberAnimation { target: pill; property: "scale"; to: 0.2; duration: 220; easing.type: Easing.InBack }
            NumberAnimation { target: pill; property: "opacity"; to: 0; duration: 220 }
        }
        PauseAnimation { duration: 250 }
        ScriptAction { script: win.next() }
    }
}
