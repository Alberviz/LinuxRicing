import QtQuick
import qs.services

Item {
    id: root

    required property SceneTheme theme
    property string label: "Qué ponerse"
    property int size: 30

    readonly property var d: DesktopData.dress

    visible: d !== null
    implicitHeight: d ? col.implicitHeight : 0

    Column {
        id: col

        width: root.width

        SceneLabel {
            width: root.width
            theme: root.theme
            text: root.label
        }

        Text {
            width: root.width
            topPadding: 12
            text: root.d?.phrase ?? ""
            wrapMode: Text.WordWrap
            color: root.theme.ink
            font.family: root.theme.sans
            font.pixelSize: root.size
            font.weight: Font.DemiBold
        }

        Row {
            topPadding: 6
            spacing: 14

            Text {
                text: root.d ? root.d.min + "° / " + root.d.max + "°" : ""
                color: root.theme.dim
                font.family: root.theme.mono
                font.pixelSize: 21
            }

            Text {
                visible: root.d?.umbrella ?? false
                text: "umbrella"
                color: root.theme.accent
                font.family: root.theme.icons
                font.pixelSize: 26
            }

            Text {
                visible: root.d?.umbrella ?? false
                text: "lleva paraguas"
                color: root.theme.accent
                font.family: root.theme.mono
                font.pixelSize: 21
            }
        }
    }
}
