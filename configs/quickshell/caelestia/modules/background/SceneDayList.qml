import QtQuick
import qs.services

Column {
    id: root

    required property SceneTheme theme
    property string label: "Hoy"
    property int maxRows: 5
    property int rowHeight: 44
    property int size: 25
    property int timeWidth: 90
    property bool upper: false

    readonly property var rows: {
        const evs = DesktopData.events;
        if (evs.length <= root.maxRows)
            return evs;
        const i = DesktopData.next ? evs.findIndex(e => e.id === DesktopData.next.id) : evs.length;
        const start = Math.min(Math.max(0, i - 1), evs.length - root.maxRows);
        return evs.slice(start, start + root.maxRows);
    }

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
        model: root.rows

        Item {
            id: row

            required property var modelData
            readonly property bool done: modelData.end <= DesktopData.now
            readonly property bool isNext: DesktopData.next !== null && DesktopData.next.id === modelData.id

            width: root.width
            height: root.rowHeight

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatTime(row.modelData.start, "HH:mm")
                color: row.done ? root.theme.faint : root.theme.dim
                font.family: root.theme.mono
                font.pixelSize: root.size - 2
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                x: root.timeWidth
                width: root.width - root.timeWidth - 40
                elide: Text.ElideRight
                text: root.upper ? row.modelData.title.toUpperCase() : row.modelData.title
                color: link.containsMouse ? root.theme.accent : row.done ? root.theme.faint : root.theme.ink
                font.family: root.theme.sans
                font.pixelSize: root.size
                font.weight: Font.Medium
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: row.done ? "✓" : row.isNext ? "●" : ""
                color: row.isNext ? root.theme.accent : root.theme.faint
                font.family: root.theme.mono
                font.pixelSize: 18
            }

            SceneLink {
                id: link

                anchors.fill: parent
                onClicked: DesktopData.openAgenda()
            }
        }
    }

    Text {
        visible: DesktopData.events.length === 0
        topPadding: 8
        text: "Nada en la agenda"
        color: root.theme.faint
        font.family: root.theme.sans
        font.pixelSize: root.size
    }
}
