import QtQuick
import QtQuick.Layouts
import IslandKit 1.0

Item {
    id: root

    property string dateStr: ""
    property string fullDateStr: ""
    property string timeStr: ""
    property string secStr: ""

    function updateClock() {
        const now = new Date()
        const weekdays = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        const year = now.getFullYear()
        const month = now.getMonth() + 1
        const day = now.getDate()
        const w = weekdays[now.getDay()]
        dateStr = month + "月" + day + "日 " + w
        fullDateStr = year + "年" + month + "月" + day + "日"

        const hh = now.getHours()
        const mm = now.getMinutes()
        const ss = now.getSeconds()
        timeStr = (hh < 10 ? "0" : "") + hh + ":" + (mm < 10 ? "0" : "") + mm
        secStr = ":" + (ss < 10 ? "0" : "") + ss
    }

    HoverHandler { id: clockHover }

    Component.onCompleted: updateClock()

    Timer {
        interval: 1000
        repeat: true
        running: root.visible && shell.expanded
        onTriggered: root.updateClock()
        onRunningChanged: {
            if (running) {
                root.updateClock()
            }
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 3

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: clockHover.hovered ? root.fullDateStr : root.dateStr
            color: clockHover.hovered ? Theme.textPrimary : Theme.textSecondary
            font.family: Theme.fontUi
            font.pixelSize: 13
            font.weight: Font.Medium
            Behavior on color { ColorAnimation { duration: 150 } }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 3

            Text {
                Layout.alignment: Qt.AlignBaseline
                text: root.timeStr
                color: Theme.textPrimary
                font.family: Theme.fontMono
                font.pixelSize: 44
                font.weight: Font.Bold
                font.letterSpacing: -1
            }

            Text {
                Layout.alignment: Qt.AlignBaseline
                text: root.secStr
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: 16
                font.weight: Font.Medium
            }
        }
    }
}
