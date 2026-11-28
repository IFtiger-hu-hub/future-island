import QtQuick
import QtQuick.Layouts
import IslandKit 1.0

IslandCard {
    id: root
    padding: 12

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                width: 14; height: 14; radius: 7
                color: "transparent"
                border.width: 1.5
                border.color: Theme.accentGreen
                Text {
                    anchors.centerIn: parent
                    text: "✓"
                    color: Theme.accentGreen
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }
            }

            Text {
                text: "待办"
                color: Theme.textPrimary
                font.family: Theme.fontUi
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }

            Text {
                text: store.pendingTodoCount
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: 11
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                width: 20; height: 20; radius: 10
                color: addToggleMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                Text {
                    anchors.centerIn: parent
                    text: "+"
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }
                MouseArea {
                    id: addToggleMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: todoInput.forceActiveFocus()
                }
            }
        }

        // Todo List
        ListView {
            id: todoList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 5
            model: store.todos

            delegate: Item {
                required property var modelData
                width: todoList.width
                height: 24

                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: -4
                    anchors.rightMargin: -4
                    radius: 6
                    color: rowHover.hovered ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }
                }

                RowLayout {
                    anchors.fill: parent
                    spacing: 7

                    Rectangle {
                        width: 14; height: 14; radius: 7
                        color: modelData.done ? Theme.accentGreen : "transparent"
                        border.width: 1.4
                        border.color: modelData.done ? Theme.accentGreen : Qt.rgba(1, 1, 1, 0.40)
                        scale: modelData.done ? 1.0 : 0.94

                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack; easing.overshoot: 2.0 } }

                        Text {
                            visible: modelData.done
                            anchors.centerIn: parent
                            text: "✓"
                            color: "#111618"
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -3
                            cursorShape: Qt.PointingHandCursor
                            onClicked: store.toggleTodo(modelData.id)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: modelData.text || ""
                        color: modelData.done ? Theme.textMuted : Theme.textPrimary
                        font.family: Theme.fontUi
                        font.pixelSize: 12
                        font.strikeout: modelData.done === true
                        elide: Text.ElideRight

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: store.toggleTodo(modelData.id)
                        }
                    }

                    Text {
                        visible: rowHover.hovered
                        text: "×"
                        color: Theme.textMuted
                        font.pixelSize: 13
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: store.removeTodo(modelData.id)
                        }
                    }
                }

                HoverHandler { id: rowHover }
            }
        }

        // Quick Add Input
        Rectangle {
            Layout.fillWidth: true
            height: 26
            radius: 8
            color: Qt.rgba(1, 1, 1, todoInput.activeFocus ? 0.12 : 0.06)
            border.width: 1
            border.color: todoInput.activeFocus ? Theme.accentBlue : Theme.borderSubtle

            TextInput {
                id: todoInput
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.textPrimary
                font.family: Theme.fontUi
                font.pixelSize: 11
                clip: true

                onActiveFocusChanged: shell.setKeyboardFocusNeeded(activeFocus)

                Keys.onReturnPressed: {
                    if (text.trim() !== "") {
                        store.addTodo(text)
                        text = ""
                    }
                }
                Keys.onEscapePressed: {
                    focus = false
                    shell.setKeyboardFocusNeeded(false)
                }

                Text {
                    visible: todoInput.text === "" && !todoInput.activeFocus
                    anchors.verticalCenter: parent.verticalCenter
                    text: "+ 添加待办..."
                    color: Theme.textMuted
                    font.family: Theme.fontUi
                    font.pixelSize: 11
                }
            }
        }
    }
}
