import QtQuick
import qs.services

Item {
    id: root

    required property SceneTheme theme
    property string label: "Después"
    property int maxRows: 4
    property int rowHeight: 44
    property int size: 25
    property int timeWidth: 90
    property bool upper: false

    readonly property var rows: {
        const nextId = DesktopData.next?.id;
        return DesktopData.events.filter(e => e.end > DesktopData.now && e.id !== nextId).slice(0, root.maxRows);
    }
    readonly property bool shown: rows.length > 0

    visible: shown
    implicitHeight: shown ? col.implicitHeight : 0

    Column {
        id: col

        width: root.width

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

                width: root.width
                height: root.rowHeight

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatTime(row.modelData.start, "HH:mm")
                    color: root.theme.dim
                    font.family: root.theme.mono
                    font.pixelSize: root.size - 2
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: root.timeWidth
                    width: root.width - root.timeWidth
                    elide: Text.ElideRight
                    text: root.upper ? row.modelData.title.toUpperCase() : row.modelData.title
                    color: link.containsMouse ? root.theme.accent : root.theme.ink
                    font.family: root.theme.sans
                    font.pixelSize: root.size
                    font.weight: Font.Medium
                }

                SceneLink {
                    id: link

                    anchors.fill: parent
                    onClicked: DesktopData.openAgenda()
                }
            }
        }
    }
}
