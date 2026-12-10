pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Models
import qs.services

Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/.config/caelestia/escenas"
    readonly property string wallpaperName: (Wallpapers.current ?? "").split("/").pop()
    readonly property string stem: root.stemOf(root.wallpaperName)
    property var scene: null
    readonly property bool available: root.scene !== null
    readonly property var stems: sceneFiles.entries.map(e => root.stemOf(e.name))
    readonly property bool onlyScenes: DesktopMode.mode === "escritorio" && root.stems.length > 0
    readonly property var selectable: root.onlyScenes ? Wallpapers.list.filter(w => root.has(w.path)) : Wallpapers.list

    function stemOf(name: string): string {
        return name.split("/").pop().replace(/\.[^.]+$/, "");
    }

    function has(path: string): bool {
        return root.stems.indexOf(root.stemOf(path)) >= 0;
    }

    function pick(walls: var): var {
        return root.onlyScenes ? walls.filter(w => root.has(w.path)) : walls;
    }

    function random(): void {
        const pool = root.selectable.filter(w => w.path !== Wallpapers.actualCurrent);
        if (pool.length === 0)
            return;
        Wallpapers.setWallpaper(pool[Math.floor(Math.random() * pool.length)].path);
    }

    FileSystemModel {
        id: sceneFiles

        path: root.dir
        nameFilters: ["*.json"]
    }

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

    IpcHandler {
        target: "escenas"

        function random(): void {
            root.random();
        }

        function list(): string {
            return root.stems.join("\n");
        }
    }
}
