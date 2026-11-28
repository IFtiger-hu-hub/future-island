import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    property var toastData: ({})

    signal clicked()
    signal dismissed()

    readonly property string titleText: toastData.title || "Future Island"
    readonly property string bodyText: toastData.body || ""
    readonly property string iconText: toastData.icon || "✦"
    readonly property real progressVal: (toastData.progress !== undefined && toastData.progress !== null)
                                       ? Number(toastData.progress) : -1

    implicitWidth: Math.min(440, Math.max(240, contentRow.implicitWidth + 32))
    implicitHeight: progressVal >= 0 ? 52 : 42
    radius: height / 2
    color: Theme.pillBase
    border.width: 1
    border.color: Theme.borderLight

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 7
        anchors.bottomMargin: 7
        spacing: 4

        RowLayout {
            id: contentRow
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                width: 24; height: 24; radius: 12
                color: Qt.rgba(0.38, 0.65, 0.98, 0.25)
                Layout.alignment: Qt.AlignVCenter
                Text {
                    anchors.centerIn: parent
                    text: root.iconText
                    color: Theme.accentBlue
                    font.pixelSize: 12
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: root.titleText
                    color: Theme.textPrimary
                    font.family: Theme.fontUi
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    visible: root.bodyText !== ""
                    Layout.fillWidth: true
                    text: root.bodyText
                    color: Theme.textSecondary
                    font.family: Theme.fontUi
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }

            Text {
                visible: root.progressVal >= 0
                text: Math.round(Math.max(0, Math.min(1, root.progressVal)) * 100) + "%"
                color: Theme.accentGreen
                font.family: Theme.fontMono
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }
        }

        Rectangle {
            visible: root.progressVal >= 0
            Layout.fillWidth: true
            height: 3
            radius: 1.5
            color: Qt.rgba(1, 1, 1, 0.14)

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, root.progressVal))
                height: parent.height
                radius: 1.5
                color: Theme.accentGreen

                Behavior on width {
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) {
                root.dismissed()
            } else {
                root.clicked()
            }
        }
    }
}
