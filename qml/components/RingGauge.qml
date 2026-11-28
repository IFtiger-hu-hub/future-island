import QtQuick
import QtQuick.Shapes

Item {
    id: root

    property real value: 0
    property string label: ""
    property color accentColor: Theme.accentBlue
    property int ringSize: 50
    property int lineWidth: 5
    property real displayValue: Math.max(0, Math.min(100, value))

    implicitWidth: ringSize + 8
    implicitHeight: ringSize + (label !== "" ? 20 : 0)

    Behavior on displayValue {
        NumberAnimation { duration: 360; easing.type: Easing.OutCubic }
    }

    Text {
        id: labelText
        visible: root.label !== ""
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.label
        color: Theme.textSecondary
        font.family: Theme.fontUi
        font.pixelSize: 10
        font.weight: Font.Medium
        font.letterSpacing: 0.4
    }

    Item {
        width: root.ringSize
        height: root.ringSize
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: labelText.visible ? labelText.bottom : parent.top
        anchors.topMargin: labelText.visible ? 4 : 0

        Shape {
            id: shape
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true

            readonly property real cx: width / 2
            readonly property real cy: height / 2
            readonly property real r: Math.max(4, (Math.min(width, height) - root.lineWidth) / 2)

            ShapePath {
                fillColor: "transparent"
                strokeColor: Qt.rgba(1, 1, 1, 0.14)
                strokeWidth: root.lineWidth
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: shape.cx
                    centerY: shape.cy
                    radiusX: shape.r
                    radiusY: shape.r
                    startAngle: -90
                    sweepAngle: 360
                }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: root.accentColor
                strokeWidth: root.lineWidth
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: shape.cx
                    centerY: shape.cy
                    radiusX: shape.r
                    radiusY: shape.r
                    startAngle: -90
                    sweepAngle: Math.max(1.0, Math.min(100, root.displayValue) * 3.6)
                }
            }
        }

        Text {
            anchors.centerIn: parent
            text: Math.round(root.displayValue) + "%"
            color: Theme.textPrimary
            font.family: Theme.fontMono
            font.pixelSize: Math.max(10, Math.round(root.ringSize * 0.24))
            font.weight: Font.DemiBold
        }
    }
}
