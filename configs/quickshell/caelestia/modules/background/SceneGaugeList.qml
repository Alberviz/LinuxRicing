import QtQuick
import qs.services

Item {
    id: root

    required property SceneTheme theme
    property string kind: "battery"
    property string label: kind === "ai" ? "IA · lo que queda" : "Batería"
    property bool always: false
    property int showBelow: 30
    property int size: 24
    property int nameWidth: 150
    property int valueWidth: 92
    property int barHeight: 22
    property int spacing: 22

    readonly property bool ai: kind === "ai"
    readonly property var items: ai ? DesktopData.accounts : DesktopData.devices.filter(d => root.always || (d.on && (d.charging || d.value < root.showBelow)))
    readonly property bool shown: items.length > 0

    visible: shown
    implicitHeight: shown ? col.implicitHeight : 0

    Column {
        id: col

        width: root.width
        spacing: root.spacing

        SceneLabel {
            visible: root.label !== ""
            width: root.width
            theme: root.theme
            text: root.label
        }

        Repeater {
            model: root.items

            Loader {
                id: entry

                required property var modelData

                width: root.width
                sourceComponent: root.ai ? account : gauge

                Component {
                    id: account

                    SceneAccount {
                        theme: root.theme
                        account: entry.modelData
                        size: root.size
                        barHeight: Math.min(root.barHeight, 16)
                        valueWidth: root.valueWidth - 14
                    }
                }

                Component {
                    id: gauge

                    SceneGauge {
                        theme: root.theme
                        name: entry.modelData.name
                        on: entry.modelData.on ?? true
                        value: entry.modelData.value
                        lowAt: 20
                        size: root.size
                        nameWidth: root.nameWidth
                        valueWidth: root.valueWidth
                        barHeight: root.barHeight
                    }
                }
            }
        }
    }
}
