// A profile's picture: an icon on its colour.
import QtQuick

Rectangle {
    id: root
    property var profile: null       // {icon, colour}
    property real size: 40
    readonly property bool themed: !profile || profile.colour === "theme"
    width: size; height: size; radius: size / 2
    color: themed ? Theme.accent : profile.colour
    Icon { anchors.centerIn: parent; name: root.profile?.icon ?? "people"; size: root.size * 0.54; color: root.themed ? Theme.accentText : "white" }
}
