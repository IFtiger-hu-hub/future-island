import QtQuick

Rectangle {
    id: root

    property int padding: 12
    property bool hoverHighlight: true
    default property alias content: bodyContainer.data

    readonly property bool hovered: hoverHighlight && hoverHandler.hovered

    radius: Theme.radiusCard
    color: hovered ? Theme.cardSurfaceHover : Theme.cardSurface
    border.width: 1
    border.color: hovered ? Qt.rgba(1, 1, 1, 0.20) : Theme.borderSubtle
    clip: true

    Behavior on color {
        ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
    }
    Behavior on border.color {
        ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
    }

    HoverHandler {
        id: hoverHandler
        enabled: root.hoverHighlight
    }

    // 1px top specular glass highlight
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.16) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Item {
        id: bodyContainer
        anchors.fill: parent
        anchors.margins: root.padding
    }
}
