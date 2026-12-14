import QtQuick

Item {
    id: root

    required property SceneTheme theme
    required property var account
    property int size: 24
    property int barHeight: 14
    property int tagWidth: 54
    property int valueWidth: 72
    property int resetWidth: 66
    property int gap: 12

    implicitHeight: head.implicitHeight + rows.implicitHeight + 4

    Text {
        id: head

        text: root.account.name
        color: root.theme.ink
        font.family: root.theme.sans
        font.pixelSize: root.size
        font.weight: Font.Medium
    }

    Text {
        visible: root.account.useIt
        anchors.right: parent.right
        anchors.verticalCenter: head.verticalCenter
        text: "úsala o se pierde"
        color: root.theme.accent
        font.family: root.theme.mono
        font.pixelSize: 16
        font.letterSpacing: 1
    }

    Column {
        id: rows

        anchors.top: head.bottom
        anchors.topMargin: 4
        width: root.width
        spacing: 4

        Repeater {
            model: root.account.windows

            Item {
                id: win

                required property var modelData
                readonly property bool low: modelData.left < 16
                readonly property bool highlight: root.account.useIt && modelData.tag === "sem"

                width: rows.width
                height: root.barHeight + 4

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.modelData.tag
                    color: root.theme.dim
                    font.family: root.theme.mono
                    font.pixelSize: 17
                }

                SceneSegments {
                    anchors.verticalCenter: parent.verticalCenter
                    x: root.tagWidth + root.gap
                    width: parent.width - root.tagWidth - root.valueWidth - root.resetWidth - root.gap * 3
                    height: root.barHeight
                    theme: root.theme
                    fill: win.low ? root.theme.hot : win.highlight ? root.theme.accent : root.theme.ink
                    filled: Math.round(win.modelData.left / 10)
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: root.resetWidth + root.gap
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.modelData.left + "%"
                    color: win.low ? root.theme.hot : root.theme.ink
                    font.family: root.theme.mono
                    font.pixelSize: root.size - 2
                    font.weight: Font.Medium
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.modelData.reset
                    color: win.highlight ? root.theme.accent : root.theme.faint
                    font.family: root.theme.mono
                    font.pixelSize: 16
                }
            }
        }
    }
}
