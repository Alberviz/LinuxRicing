import QtQuick

Column {
    id: root

    required property SceneTheme theme
    property var items: []

    Repeater {
        model: root.items

        SceneBlock {
            required property var modelData

            theme: root.theme
            block: modelData
            positioned: false
            width: modelData.w ?? root.width
        }
    }
}
