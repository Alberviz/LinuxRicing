import QtQuick
import qs.services

Column {
    id: root

    required property SceneTheme theme
    property string label: "Foco"
    property int rowHeight: 46
    property int size: 27
    property int indexWidth: 44

    SceneLabel {
        width: root.width
        theme: root.theme
        text: root.label
    }

    Item {
        width: 1
        height: 8
    }

    Repeater {
        model: DesktopData.tasks

        Item {
            id: row

            required property var modelData
            required property int index

            width: root.width
            height: root.rowHeight

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: String(row.index + 1).padStart(2, "0")
                color: root.theme.accent
                font.family: root.theme.mono
                font.pixelSize: root.size - 4
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                x: root.indexWidth
                width: root.width - root.indexWidth - (late.visible ? late.implicitWidth + 16 : 0)
                elide: Text.ElideRight
                text: row.modelData.title
                color: link.containsMouse ? root.theme.accent : root.theme.ink
                font.family: root.theme.sans
                font.pixelSize: root.size
                font.weight: Font.Medium
                font.underline: link.containsMouse
            }

            Text {
                id: late

                visible: row.modelData.late > 0
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.late + " d"
                color: root.theme.hot
                font.family: root.theme.sans
                font.pixelSize: root.size - 6
                font.weight: Font.Bold
            }

            SceneLink {
                id: link

                anchors.fill: parent
                onClicked: DesktopData.openTask(row.modelData.id)
            }
        }
    }

    Text {
        visible: DesktopData.tasks.length === 0
        topPadding: 8
        text: "Foco libre"
        color: root.theme.faint
        font.family: root.theme.sans
        font.pixelSize: root.size
    }
}
