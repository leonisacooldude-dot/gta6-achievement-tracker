// The popup of the last achievement, for having all the others. Ten and a half seconds:
// a disc lands, slides left as the bar opens out of it, the words come up from below, a diamond
// turns in the disc, and it all goes back the way it came.
import QtQuick
import QtQuick.Effects

Item {
    id: root
    property string title
    property string name
    property int score
    property real room: 660          // the widest it may get
    signal opened()                  // the words can be read
    signal finished()
    readonly property real side: 76
    readonly property real full: Math.max(355, Math.min(room, side + words.width + 50))
    property real open: 0            // 0 = the disc, 1 = the whole bar
    property int turn: 0             // which picture of the diamond
    width: full; height: side

    component Wave: Rectangle {      // a paler or darker disc that fills the disc
        property color tint
        anchors.centerIn: parent
        width: parent.width; height: width; radius: width / 2
        color: tint
        scale: 0; opacity: 0
    }
    component Fill: SequentialAnimation {
        id: fill
        property Item wave
        ParallelAnimation {
            NumberAnimation { target: fill.wave; property: "scale"; from: 0; to: 1; duration: 480; easing.type: Easing.OutCubic }
            NumberAnimation { target: fill.wave; property: "opacity"; from: 1; to: 0.8; duration: 480 }
        }
        NumberAnimation { target: fill.wave; property: "opacity"; to: 0; duration: 160 }
    }
    component Glint: Item {          // a star of light on the stone
        id: glint
        property real delay
        width: 20; height: 20
        scale: 0
        Repeater {
            model: 2
            Rectangle {
                required property int index
                anchors.centerIn: parent
                width: 20; height: 2; radius: 1
                rotation: index * 90
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#00ffffff" }
                    GradientStop { position: 0.5; color: "#ffffff" }
                    GradientStop { position: 1; color: "#00ffffff" }
                }
            }
        }
        Rectangle { anchors.centerIn: parent; width: 5; height: 5; radius: 2.5; color: "white" }
        SequentialAnimation {
            running: gem.visible
            PauseAnimation { duration: glint.delay }
            SequentialAnimation {
                loops: 4
                ParallelAnimation {
                    NumberAnimation { target: glint; property: "scale"; from: 0; to: 1; duration: 240; easing.type: Easing.OutQuad }
                    NumberAnimation { target: glint; property: "rotation"; from: 0; to: 45; duration: 520 }
                }
                NumberAnimation { target: glint; property: "scale"; to: 0; duration: 280; easing.type: Easing.InQuad }
                PauseAnimation { duration: 750 }
            }
        }
    }

    RectangularShadow { anchors.fill: bar; radius: bar.radius; blur: 30; color: "#000000"; opacity: 0.5 * disc.opacity; scale: disc.scale }
    Rectangle {
        id: bar
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.side + (root.full - root.side) * root.open
        height: root.side; radius: height / 2
        color: Theme.accent
        visible: root.open > 0
        Item {
            x: root.side
            width: Math.max(0, bar.width - x - 18); height: parent.height
            clip: true
            Column {
                id: words
                property real from: 1        // 1 = below the bar, 0 = in place, -1 = gone above it
                x: 12
                y: (parent.height - height) / 2 + from * 85
                opacity: 1 - Math.abs(from)
                spacing: 3
                Text { text: root.title; color: Theme.accentText; font.pixelSize: Theme.large }
                Row {
                    spacing: 7
                    Score { value: root.score; color: Theme.accentText; starColor: color; size: 16; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "-"; color: Theme.accentText; font.pixelSize: 17 }
                    Text { text: root.name; color: Theme.accentText; font { pixelSize: 17; weight: Font.DemiBold } }
                }
            }
        }
    }
    Rectangle {
        id: disc
        x: (root.full - root.side) / 2 * (1 - root.open)
        width: root.side; height: width; radius: width / 2
        // The stone is white: behind it a pale accent goes dark, a dark one a little paler.
        readonly property color behind: Theme.accent.hslLightness > 0.4 ? Qt.hsla(Theme.accent.hslHue, Theme.accent.hslSaturation * 0.8, 0.24, 1) : Qt.lighter(Theme.accent, 1.14)
        color: Qt.tint(Theme.accent, Qt.rgba(behind.r, behind.g, behind.b, Math.min(1, gem.opacity * 1.2)))
        scale: 0.1; opacity: 0
        Wave { id: pale; tint: Qt.lighter(Theme.accent, 1.3) }
        Wave { id: dark; tint: Qt.darker(Theme.accent, 1.25) }
        Icon { id: cup; anchors.centerIn: parent; name: "trophy"; size: 38; color: Theme.accentText }
        Item {
            id: gem
            anchors.centerIn: parent
            width: 64; height: 64
            opacity: 0
            visible: opacity > 0
            Item {
                anchors.fill: parent
                clip: true
                Image {              // 8 x 5 pictures, an eighth of a turn
                    width: 8 * gem.width; height: 5 * gem.height
                    x: -(root.turn % 8) * gem.width
                    y: -Math.floor(root.turn / 8) % 5 * gem.height
                    source: "gem.png"
                    mipmap: true
                }
            }
            Glint { x: 2; y: 8; delay: 500 }
            Glint { x: 43; y: 17; delay: 1050; }
            Glint { x: 24; y: 33; delay: 1500 }
        }
    }

    function play() { show.restart(); }
    ParallelAnimation {
        id: show
        // The disc lands...
        SequentialAnimation {
            NumberAnimation { target: disc; property: "scale"; from: 0.1; to: 1.1; duration: 420; easing.type: Easing.OutCubic }
            NumberAnimation { target: disc; property: "scale"; to: 1; duration: 105 }
        }
        NumberAnimation { target: disc; property: "opacity"; from: 0; to: 1; duration: 260 }
        Fill { wave: pale }
        SequentialAnimation { PauseAnimation { duration: 100 } Fill { wave: dark } }
        // ...slides left as the bar opens, and back...
        SequentialAnimation {
            PropertyAction { target: root; property: "open"; value: 0 }
            PauseAnimation { duration: 1155 }
            NumberAnimation { target: root; property: "open"; to: 1; duration: 1365; easing.type: Easing.InOutCubic }
            PauseAnimation { duration: 6405 }
            NumberAnimation { target: root; property: "open"; to: 0; duration: 420; easing.type: Easing.InOutCubic }
        }
        // ...the cup gives way to the diamond, which turns twice...
        SequentialAnimation {
            PropertyAction { target: cup; property: "opacity"; value: 1 }
            PauseAnimation { duration: 1995 }
            NumberAnimation { target: cup; property: "opacity"; to: 0; duration: 300 }
            PauseAnimation { duration: 7155 }
            NumberAnimation { target: cup; property: "opacity"; to: 1; duration: 400 }
        }
        SequentialAnimation {
            PauseAnimation { duration: 2100 }
            ParallelAnimation {
                NumberAnimation { target: gem; property: "opacity"; from: 0; to: 1; duration: 320 }
                NumberAnimation { target: gem; property: "scale"; from: 0.5; to: 1; duration: 520; easing.type: Easing.OutBack }
                NumberAnimation { target: root; property: "turn"; from: 0; to: 16 * 40; duration: 7400; easing.type: Easing.OutSine }
                SequentialAnimation { PauseAnimation { duration: 7000 } NumberAnimation { target: gem; property: "opacity"; to: 0; duration: 400 } }
            }
        }
        // ...and the words come and go.
        SequentialAnimation {
            PropertyAction { target: words; property: "from"; value: 1 }
            PauseAnimation { duration: 2100 }
            NumberAnimation { target: words; property: "from"; to: 0; duration: 525; easing.type: Easing.OutCubic }
            PauseAnimation { duration: 900 }
            ScriptAction { script: root.opened() }
            PauseAnimation { duration: 4770 }
            NumberAnimation { target: words; property: "from"; to: -1; duration: 525; easing.type: Easing.InCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 9450 }
            ParallelAnimation { Fill { wave: pale } SequentialAnimation { PauseAnimation { duration: 100 } Fill { wave: dark } } }
        }
        SequentialAnimation {
            PauseAnimation { duration: 9870 }
            NumberAnimation { target: disc; property: "scale"; to: 1.1; duration: 210 }
            ParallelAnimation {
                NumberAnimation { target: disc; property: "scale"; to: 0.1; duration: 210 }
                NumberAnimation { target: disc; property: "opacity"; to: 0; duration: 210 }
            }
            PauseAnimation { duration: 250 }
            ScriptAction { script: root.finished() }
        }
    }
}
