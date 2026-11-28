import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property var dockApps: []
    property bool focusRunning: false
    property int focusRemainingSec: 25 * 60

    signal focusClicked()
    signal appLaunched(string execLine, bool inTerminal)
    signal popoverRequested(string name)

    implicitHeight: 52

    function formatTime(sec) {
        const m = Math.floor(sec / 60)
        const s = sec % 60
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
    }

    RowLayout {
        anchors.fill: parent
        spacing: 12

        // Left Focus / Pomodoro quick pill ("▶ 开始")
        Item {
            Layout.preferredHeight: 42
            Layout.preferredWidth: focusPill.width
            Layout.alignment: Qt.AlignVCenter

            Rectangle {
                id: focusPill
                anchors.verticalCenter: parent.verticalCenter
                height: 36
                width: focusRow.implicitWidth + 24
                radius: 18
                color: root.focusRunning
                       ? Qt.rgba(0.28, 0.78, 0.48, 0.24)
                       : (focusMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.09))
                border.width: 1
                border.color: root.focusRunning ? Qt.rgba(0.35, 0.85, 0.55, 0.45) : Theme.borderSubtle
                scale: focusMouse.pressed ? 0.94 : 1.0

                Behavior on scale { NumberAnimation { duration: 110 } }
                Behavior on color { ColorAnimation { duration: 150 } }

                Row {
                    id: focusRow
                    anchors.centerIn: parent
                    spacing: 7

                    Rectangle {
                        width: 8; height: 8; radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.focusRunning ? Theme.accentCoral : Theme.accentGreen
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.focusRunning ? ("专注 " + root.formatTime(root.focusRemainingSec)) : "开始"
                        color: Theme.textPrimary
                        font.family: root.focusRunning ? Theme.fontMono : Theme.fontUi
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }
                }

                MouseArea {
                    id: focusMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.focusClicked()
                }
            }

            // Subtle active glow dot beneath focus pill when running
            Rectangle {
                visible: root.focusRunning
                width: 16; height: 2.5; radius: 1.25
                anchors.horizontalCenter: focusPill.horizontalCenter
                anchors.top: focusPill.bottom
                anchors.topMargin: 2
                color: Theme.accentGreen
                opacity: 0.85
            }
        }

        // Center App Dock (scrollable & centered when narrow custom width is used)
        Flickable {
            id: dockFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: Math.max(width, dockRow.implicitWidth)
            contentHeight: height
            boundsBehavior: Flickable.StopAtBounds
            interactive: dockRow.implicitWidth > width

            WheelHandler {
                enabled: dockRow.implicitWidth > dockFlick.width
                onWheel: function(event) {
                    const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
                    const maxX = Math.max(0, dockRow.implicitWidth - dockFlick.width)
                    dockFlick.contentX = Math.max(0, Math.min(maxX, dockFlick.contentX - delta * 0.5))
                }
            }

            Row {
                id: dockRow
                x: dockRow.implicitWidth < dockFlick.width ? (dockFlick.width - dockRow.implicitWidth) / 2 : 0
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Repeater {
                    model: root.dockApps
                    delegate: Item {
                        required property var modelData
                        width: 40
                        height: 44

                        Rectangle {
                            id: iconTile
                            width: 36; height: 36
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: dockMouse.containsMouse ? -3 : 0
                            radius: 10
                            color: dockMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.06)
                            border.width: 1
                            border.color: dockMouse.containsMouse ? Theme.borderLight : Qt.rgba(1, 1, 1, 0.06)
                            scale: dockMouse.pressed ? 0.90 : (dockMouse.containsMouse ? 1.14 : 1.0)

                            Behavior on scale {
                                NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.5 }
                            }
                            Behavior on anchors.verticalCenterOffset {
                                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                            }
                            Behavior on color {
                                ColorAnimation { duration: 130 }
                            }

                            Image {
                                anchors.centerIn: parent
                                width: 26; height: 26
                                source: "image://theme/" + encodeURIComponent(modelData.icon || "application-x-executable")
                                sourceSize: Qt.size(48, 48)
                                asynchronous: false
                                smooth: true
                                mipmap: true
                            }
                        }

                        // Smooth animated tooltip pill on hover
                        Rectangle {
                            opacity: dockMouse.containsMouse ? 1.0 : 0.0
                            visible: opacity > 0.01
                            anchors.bottom: iconTile.top
                            anchors.bottomMargin: dockMouse.containsMouse ? 6 : 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: tipText.implicitWidth + 12
                            height: 20
                            radius: 6
                            color: Qt.rgba(0.08, 0.09, 0.11, 0.92)
                            border.width: 1
                            border.color: Theme.borderSubtle
                            z: 10

                            Behavior on opacity { NumberAnimation { duration: 110 } }
                            Behavior on anchors.bottomMargin { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                            Text {
                                id: tipText
                                anchors.centerIn: parent
                                text: modelData.name || ""
                                color: Theme.textPrimary
                                font.family: Theme.fontUi
                                font.pixelSize: 10
                            }
                        }

                        MouseArea {
                            id: dockMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.appLaunched(modelData.exec || "", modelData.terminal === true)
                        }
                    }
                }
            }
        }

        // Right quick buttons ("..." Launcher & Grid Widget Manager)
        Row {
            Layout.alignment: Qt.AlignVCenter
            spacing: 8

            Rectangle {
                width: 34; height: 34; radius: 11
                color: moreMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                border.width: 1
                border.color: Theme.borderSubtle
                scale: moreMouse.pressed ? 0.92 : 1.0
                Behavior on scale { NumberAnimation { duration: 100 } }

                Row {
                    anchors.centerIn: parent
                    spacing: 3
                    Repeater {
                        model: 3
                        Rectangle { width: 3.5; height: 3.5; radius: 1.75; color: Theme.textSecondary }
                    }
                }

                MouseArea {
                    id: moreMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.popoverRequested("search")
                }
            }

            Rectangle {
                width: 34; height: 34; radius: 11
                color: gridMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                border.width: 1
                border.color: Theme.borderSubtle
                scale: gridMouse.pressed ? 0.92 : 1.0
                Behavior on scale { NumberAnimation { duration: 100 } }

                Grid {
                    anchors.centerIn: parent
                    columns: 3
                    spacing: 2.5
                    Repeater {
                        model: 9
                        Rectangle { width: 3.5; height: 3.5; radius: 1; color: Theme.accentBlue }
                    }
                }

                MouseArea {
                    id: gridMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.popoverRequested("widgets")
                }
            }
        }
    }
}
