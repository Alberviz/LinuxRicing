import QtQuick
import qs.services

Loader {
    id: root

    required property SceneTheme theme
    required property var block
    property bool positioned: true

    readonly property var files: ({
            clock: "SceneClock.qml",
            date: "SceneDate.qml",
            next: "SceneNext.qml",
            countdown: "SceneCountdown.qml",
            day: "SceneDayList.qml",
            focus: "SceneFocusList.qml",
            music: "SceneMusic.qml",
            battery: "SceneGaugeList.qml",
            ai: "SceneGaugeList.qml",
            label: "SceneLabel.qml",
            line: "SceneLine.qml",
            space: "SceneSpace.qml",
            stack: "SceneStack.qml",
            ring: "SceneRing.qml",
            devices: "SceneDevices.qml",
            dress: "SceneDress.qml",
            inbox: "SceneInbox.qml",
            status: "SceneStatus.qml"
        })
    readonly property var layoutKeys: ["type", "x", "y", "w", "right", "bottom", "cx", "cy", "behind", "theme", "for"]
    readonly property var override: block.theme ?? ({})

    active: DesktopMode.shows(block.for ?? block.type)
    visible: active
    x: !positioned ? 0 : block.right !== undefined ? 1920 - block.right - width : block.cx !== undefined ? block.cx - width / 2 : (block.x ?? 0)
    y: !positioned ? 0 : block.bottom !== undefined ? 1080 - block.bottom - height : block.cy !== undefined ? block.cy - height / 2 : (block.y ?? 0)
    width: block.w ?? implicitWidth

    SceneTheme {
        id: own

        ink: root.override.ink ?? root.theme.ink
        accent: root.override.accent ?? root.theme.accent
        hot: root.override.hot ?? root.theme.hot
        sans: root.override.sans ?? root.theme.sans
        mono: root.override.mono ?? root.theme.mono
        display: root.override.display ?? root.theme.display
        skew: root.override.skew ?? root.theme.skew
    }

    Component.onCompleted: {
        const file = root.files[root.block.type];
        if (!file) {
            console.warn("Escena: tipo de bloque desconocido:", root.block.type);
            return;
        }
        const props = {
            theme: root.block.theme ? own : root.theme
        };
        for (const k in root.block)
            if (root.layoutKeys.indexOf(k) < 0)
                props[k] = root.block[k];
        if (root.block.type === "battery" || root.block.type === "ai")
            props.kind = root.block.type;
        root.setSource(file, props);
    }
}
