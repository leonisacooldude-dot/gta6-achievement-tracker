// A picture being fitted into a round frame: drag moves it, the wheel zooms.
import QtQuick
import Quickshell.Widgets

ClippingRectangle {
    id: root
    property url source
    property real size: 168
    property real zoom: 1
    readonly property bool ready: photo.status === Image.Ready
    readonly property bool failed: photo.status === Image.Error
    width: size; height: size; radius: size / 2
    color: Theme.raised
    onSourceChanged: { zoom = 1; centre(); }
    function centre() { photo.x = (size - photo.width) / 2; photo.y = (size - photo.height) / 2; }
    // Never a gap at the edge.
    function settle(x, y) {
        photo.x = Math.min(0, Math.max(size - photo.width, x));
        photo.y = Math.min(0, Math.max(size - photo.height, y));
    }
    function zoomTo(z, atX, atY) {
        const was = zoom;
        zoom = Math.max(1, Math.min(6, z));
        settle(atX - (atX - photo.x) * zoom / was, atY - (atY - photo.y) * zoom / was);
    }
    // Writes what's in the frame as a 256 x 256 PNG: a new picture, so nothing else that was in the
    // photo's file (place, camera, date) comes along. Calls then(true or false).
    function save(path, then) {
        if (!ready || !square.grabToImage(shot => then(shot.saveToFile(path)), Qt.size(256, 256))) then(false);
    }

    Item {
        id: square
        width: root.size; height: root.size
        clip: true
        Rectangle { anchors.fill: parent; color: Theme.raised }
        Image {
            id: photo
            readonly property real cover: root.size * root.zoom / Math.max(1, Math.min(implicitWidth, implicitHeight))
            width: implicitWidth * cover
            height: implicitHeight * cover
            source: root.source
            sourceSize: Qt.size(1600, 1600)      // a huge photo is read smaller
            autoTransform: true                  // the way the camera was held
            asynchronous: true
            mipmap: true
            onStatusChanged: if (status === Image.Ready) root.centre()
        }
    }
    MouseArea {
        property point from
        anchors.fill: parent
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        preventStealing: true
        onPressed: e => from = Qt.point(e.x - photo.x, e.y - photo.y)
        onPositionChanged: e => root.settle(e.x - from.x, e.y - from.y)
        onWheel: e => root.zoomTo(root.zoom * (e.angleDelta.y > 0 ? 1.12 : 1 / 1.12), e.x, e.y)
    }
}
