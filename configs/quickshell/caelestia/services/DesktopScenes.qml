pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/.config/caelestia/escenas"
    readonly property string wallpaperName: (Wallpapers.actualCurrent ?? "").split("/").pop()
    readonly property string stem: root.wallpaperName.replace(/\.[^.]+$/, "")
    property var scene: null
    readonly property bool available: root.scene !== null

    FileView {
        path: root.stem ? root.dir + "/" + root.stem + ".json" : ""
        printErrors: false
        watchChanges: true
        onPathChanged: root.scene = null
        onFileChanged: reload()
        onLoadFailed: root.scene = null
        onLoaded: {
            try {
                root.scene = JSON.parse(text());
            } catch (e) {
                console.warn("DesktopScenes: escena inválida", path, e);
                root.scene = null;
            }
        }
    }
}
