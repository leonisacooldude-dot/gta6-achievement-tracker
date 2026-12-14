// The points so far as a ring.
import QtQuick
import QtQuick.Shapes

Item {
    id: root
    property real value: 0       // 0-1
    property real size: 150
    property real line: 9
    default property alias content: middle.data
    width: size; height: size
    Behavior on value { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }

    component Arc: ShapePath {
        property real sweep: 360
        fillColor: "transparent"
        strokeWidth: root.line
        capStyle: ShapePath.RoundCap
        PathAngleArc {
            centerX: root.size / 2; centerY: root.size / 2
            radiusX: (root.size - root.line) / 2; radiusY: radiusX
            startAngle: -90; sweepAngle: sweep
        }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        Arc { strokeColor: Theme.hover }
        Arc { strokeColor: root.value > 0 ? Theme.bright : "transparent"; sweep: 360 * Math.min(1, root.value) }
    }
    Column { id: middle; anchors.centerIn: parent; spacing: 1 }
}
