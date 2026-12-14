// A filled star and a number of points.
import QtQuick
import QtQuick.Shapes

Row {
    id: root
    property string value
    property color color: Theme.text
    property color starColor: Qt.colorEqual(color, Theme.text) ? Theme.bright : color
    property int size: Theme.normal
    spacing: size * 0.4
    Shape {
        id: star
        readonly property real s: root.size * 1.15
        width: s; height: s
        anchors.verticalCenter: parent.verticalCenter
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: root.starColor
            strokeColor: fillColor
            strokeWidth: star.s * 0.08
            joinStyle: ShapePath.RoundJoin
            PathPolyline {
                path: Array.from({ length: 11 }, (_, i) => {
                    const r = star.s * (i % 2 ? 0.215 : 0.47), t = -Math.PI / 2 + i * Math.PI / 5;
                    return Qt.point(star.s / 2 + r * Math.cos(t), star.s * 0.53 + r * Math.sin(t));
                })
            }
        }
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: root.value
        color: root.color
        font { pixelSize: root.size; weight: Font.DemiBold }
    }
}
