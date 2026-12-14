import QtQuick
import qs.services

Item {
    id: root

    required property SceneTheme theme
    property string label: "Foco"
    property int maxRows: 3
    property int rowHeight: 46
    property int size: 27
    property int indexWidth: 44

    implicitHeight: col.implicitHeight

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
            model: DesktopData.tasks.slice(0, root.maxRows)

            Item {
                id: row

                required property var modelData
                required property int index

                readonly property int dueIn: modelData.dueIn ?? 99
                readonly property bool overdue: dueIn < 0
                readonly property bool recent: overdue && -dueIn <= 7
                readonly property string dueText: overdue ? -dueIn + " d" : dueIn === 0 ? "hoy" : dueIn === 1 ? "mañana" : ""

                width: root.width
                height: root.rowHeight

                Item {
                    id: mark

                    width: root.indexWidth
                    height: parent.height

                    Rectangle {
                        id: dot

                        visible: row.modelData.active && !check.containsMouse
                        anchors.verticalCenter: parent.verticalCenter
                        width: 13
                        height: 13
                        radius: 7
                        color: root.theme.accent

                        SequentialAnimation on opacity {
                            running: dot.visible && root.visible
                            loops: Animation.Infinite

                            NumberAnimation {
                                from: 1
                                to: 0.3
                                duration: 1100
                                easing.type: Easing.InOutSine
                            }

                            NumberAnimation {
                                from: 0.3
                                to: 1
                                duration: 1100
                                easing.type: Easing.InOutSine
                            }
                        }
                    }

                    Text {
                        visible: !row.modelData.active && !check.containsMouse
                        anchors.verticalCenter: parent.verticalCenter
                        text: String(row.index + 1).padStart(2, "0")
                        color: root.theme.accent
                        font.family: root.theme.mono
                        font.pixelSize: root.size - 4
                    }

                    Text {
                        visible: check.containsMouse
                        anchors.verticalCenter: parent.verticalCenter
                        text: "check_circle"
                        color: root.theme.accent
                        font.family: root.theme.icons
                        font.pixelSize: root.size
                    }

                    SceneLink {
                        id: check

                        anchors.fill: parent
                        onClicked: DesktopData.completeTask(row.modelData.id)
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: root.indexWidth
                    width: root.width - root.indexWidth - (due.visible ? due.implicitWidth + 16 : 0)
                    elide: Text.ElideRight
                    text: row.modelData.title
                    color: link.containsMouse ? root.theme.accent : root.theme.ink
                    font.family: root.theme.sans
                    font.pixelSize: root.size
                    font.weight: row.modelData.active ? Font.Bold : Font.Medium
                    font.underline: link.containsMouse
                }

                Text {
                    id: due

                    visible: row.dueText !== ""
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.dueText
                    color: row.dueIn <= 0 && (row.recent || !row.overdue) ? root.theme.hot : row.dueIn === 1 ? root.theme.accent : root.theme.dim
                    font.family: root.theme.sans
                    font.pixelSize: root.size - 6
                    font.weight: Font.Bold
                }

                SceneLink {
                    id: link

                    anchors.left: parent.left
                    anchors.leftMargin: root.indexWidth
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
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

        Text {
            visible: !DesktopData.focoConfirmed && DesktopData.tasks.length > 0
            topPadding: 10
            text: "foco sin confirmar · propuesto por reglas"
            color: root.theme.faint
            font.family: root.theme.mono
            font.pixelSize: 16
        }
    }
}
