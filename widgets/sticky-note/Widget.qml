import QtQuick
import QtQuick.Layouts
import IslandKit 1.0

Rectangle {
    id: root

    radius: Theme.radiusCard
    color: Theme.noteBg
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.25)
    clip: true

    property bool dirty: false

    Timer {
        id: saveDebounce
        interval: 400
        repeat: false
        onTriggered: {
            store.setNoteText(noteEdit.text)
            root.dirty = false
        }
    }

    Connections {
        target: store
        function onNoteTextChanged() {
            if (!noteEdit.activeFocus && noteEdit.text !== store.noteText) {
                noteEdit.text = store.noteText
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Olive-sage header bar
        Rectangle {
            Layout.fillWidth: true
            height: 30
            color: Theme.noteHeaderBg

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 6

                Rectangle {
                    width: 14; height: 14; radius: 4
                    color: "#F3C94C"
                    Text {
                        anchors.centerIn: parent
                        text: "✎"
                        color: "#332C14"
                        font.pixelSize: 9
                        font.weight: Font.Bold
                    }
                }

                Text {
                    text: "短记"
                    color: "#FFFFFF"
                    font.family: Theme.fontUi
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    visible: root.dirty
                    width: 6; height: 6; radius: 3
                    color: "#FDE047"
                }

                Text {
                    text: "•••"
                    color: Qt.rgba(1, 1, 1, 0.78)
                    font.pixelSize: 10
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: Qt.rgba(0, 0, 0, 0.14)
            }
        }

        // Editable note body
        Flickable {
            id: flick
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 10
            contentWidth: width
            contentHeight: noteEdit.paintedHeight
            clip: true

            TextEdit {
                id: noteEdit
                width: flick.width
                height: Math.max(flick.height, paintedHeight)
                text: store.noteText
                color: Theme.noteText
                selectionColor: "#8B9673"
                selectedTextColor: "#FFFFFF"
                font.family: Theme.fontUi
                font.pixelSize: 13
                font.weight: Font.Medium
                wrapMode: TextEdit.Wrap

                Text {
                    visible: noteEdit.text === "" && !noteEdit.activeFocus
                    text: "随手记点什么..."
                    color: Qt.rgba(0.12, 0.14, 0.10, 0.45)
                    font.family: Theme.fontUi
                    font.pixelSize: 13
                }

                onActiveFocusChanged: {
                    shell.setKeyboardFocusNeeded(activeFocus)
                    if (!activeFocus && root.dirty) {
                        saveDebounce.stop()
                        store.setNoteText(text)
                        root.dirty = false
                    }
                }

                onTextChanged: {
                    if (activeFocus) {
                        root.dirty = true
                        saveDebounce.restart()
                    }
                }

                Keys.onEscapePressed: {
                    focus = false
                    shell.setKeyboardFocusNeeded(false)
                }
            }
        }
    }
}
