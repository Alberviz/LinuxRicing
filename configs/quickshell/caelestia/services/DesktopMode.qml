pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Singleton {
    id: root

    readonly property var modes: ["cosmos", "escritorio", "limpio"]

    property string mode: "cosmos"

    readonly property bool saving: PowerSaving.active
    readonly property bool suspended: saving || GameMode.enabled

    readonly property bool cosmosActive: mode === "cosmos" && !suspended
    readonly property bool widgetsActive: mode === "escritorio" && !suspended
    readonly property bool clockActive: mode !== "limpio" && !suspended

    function setMode(m: string): void {
        if (root.modes.indexOf(m) < 0 || m === root.mode)
            return;
        root.mode = m;
        stateView.setText(JSON.stringify({ mode: m }, null, 2) + "\n");
    }

    function cycle(): string {
        root.setMode(root.modes[(root.modes.indexOf(root.mode) + 1) % root.modes.length]);
        return root.mode;
    }

    FileView {
        id: stateView

        path: `${Quickshell.env("HOME")}/.config/caelestia/desktop-mode.json`
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const d = JSON.parse(text());
                if (root.modes.indexOf(d.mode) >= 0)
                    root.mode = d.mode;
            } catch (e) {
                console.warn("DesktopMode: desktop-mode.json inválido:", e);
            }
        }
    }

    IpcHandler {
        target: "desktop"

        function getMode(): string {
            return root.mode;
        }

        function setMode(m: string): void {
            root.setMode(m);
        }

        function cycle(): string {
            return root.cycle();
        }
    }
}
