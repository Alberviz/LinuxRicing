import QtQuick

Item {
    id: root

    required property var scene
    readonly property var palette: root.scene?.theme ?? ({})

    width: 1920
    height: 1080

    SceneTheme {
        id: sceneTheme

        ink: root.palette.ink ?? "#f3ecc8"
        accent: root.palette.accent ?? "#86cbc4"
        hot: root.palette.hot ?? "#ee8462"
        sans: root.palette.sans ?? "Geist"
        mono: root.palette.mono ?? "Geist Mono"
        display: root.palette.display ?? "Geist Mono"
        skew: root.palette.skew ?? -0.325
    }

    Repeater {
        model: root.scene?.blocks ?? []

        SceneBlock {
            required property var modelData

            theme: sceneTheme
            block: modelData
        }
    }
}
