import QtQuick
import qs.services

Item {
    id: root

    required property SceneTheme theme
    property string label: "Espera tu respuesta"
    property int maxRows: 3
    property int rowHeight: 46
    property int size: 27

    readonly property var rows: DesktopData.waiting.slice(0, root.maxRows)
    readonly property bool shown: rows.length > 0

    visible: shown
    implicitHeight: shown ? col.implicitHeight : 0

    Column {
        id: col

        width: root.width

        SceneLabel {
            width: root.width
            theme: root.theme
            color: root.theme.hot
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
                    text: "reply"
                    color: root.theme.hot
                    font.family: root.theme.icons
                    font.pixelSize: root.size
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 44
                    width: root.width - 44
                    elide: Text.ElideRight
                    text: row.modelData.title
                    color: link.containsMouse ? root.theme.accent : root.theme.ink
                    font.family: root.theme.sans
                    font.pixelSize: root.size
                    font.weight: Font.Medium
                }

                SceneLink {
                    id: link

                    anchors.fill: parent
                    onClicked: DesktopData.openTask(row.modelData.id)
                }
            }
        }
    }
}
