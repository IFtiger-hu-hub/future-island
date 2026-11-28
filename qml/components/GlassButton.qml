import QtQuick

Rectangle {
    id: root

    property string text: ""
    property bool active: false
    property color activeColor: Qt.rgba(1, 1, 1, 0.22)
    property int buttonSize: 28
    property int fontSize: 13
    property string toolTipText: ""

    signal clicked()

    implicitWidth: Math.max(buttonSize, labelText.implicitWidth + (text !== "" ? 16 : 0))
    implicitHeight: buttonSize
    radius: height / 2

    color: active ? activeColor
                  : (mouseArea.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent")

    scale: mouseArea.pressed ? 0.91 : (mouseArea.containsMouse ? 1.04 : 1.0)

    Behavior on scale {
        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
    }
    Behavior on color {
        ColorAnimation { duration: 130 }
    }

    Text {
        id: labelText
        anchors.centerIn: parent
        text: root.text
        color: root.active ? Theme.textPrimary : Theme.textSecondary
        font.family: Theme.fontUi
        font.pixelSize: root.fontSize
        font.weight: root.active ? Font.DemiBold : Font.Normal
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
