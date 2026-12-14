// A profile's picture: the photo they chose, else an icon on their colour.
import QtQuick
import Quickshell.Widgets

ClippingRectangle {
    id: root
    property var profile: null       // {icon, colour, picture}
    property real size: 40
    readonly property bool themed: !profile || profile.colour === "theme"
    readonly property string picture: profile?.picture ?? ""
    width: size; height: size; radius: size / 2
    color: themed ? Theme.accent : profile.colour
    Icon {
        visible: photo.status !== Image.Ready
        anchors.centerIn: parent
        name: root.profile?.icon ?? "people"
        size: root.size * 0.54
        color: root.themed ? Theme.accentText : "white"
    }
    Image {
        id: photo
        anchors.fill: parent
        source: root.picture ? "file://" + root.picture.split("/").map(encodeURIComponent).join("/") : ""
        fillMode: Image.PreserveAspectCrop
        mipmap: true
    }
}
