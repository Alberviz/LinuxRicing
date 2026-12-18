import QtQuick
import qs.services

Item {
    id: root

    required property var scene
    readonly property var palette: root.scene?.theme ?? ({})
    readonly property var blocks: root.scene?.blocks ?? []

    width: 1920
    height: 1080
    opacity: DesktopData.night ? 0.7 : 1

    Behavior on opacity {
        NumberAnimation {
            duration: PowerSaving.active ? 0 : 1500
            easing.type: Easing.InOutSine
        }
    }

    component Blocks: Repeater {
        delegate: SceneBlock {
            required property var modelData

            theme: sceneTheme
            block: modelData
        }
    }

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

    Blocks {
        model: root.blocks.filter(b => b.behind === true)
    }

    Image {
        visible: status === Image.Ready
        width: 1920
        height: 1080
        source: root.scene?.foreground ? "file://" + DesktopScenes.dir + "/" + root.scene.foreground : ""
        asynchronous: true
        cache: false
    }

    Blocks {
        model: root.blocks.filter(b => b.behind !== true)
    }
}
