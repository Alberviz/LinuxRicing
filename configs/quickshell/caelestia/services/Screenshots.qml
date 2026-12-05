pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string helper: `${Quickshell.env("HOME")}/.local/bin/caelestia-shots`
    readonly property string cacheDir: `${Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")}/caelestia/screenshots`
    readonly property string indexPath: `${cacheDir}/index.json`

    property var items: []
    property var activeToast: null
    property bool toastVisible: false
    property int toastSeq: 0
    property bool galleryOpen: false
    property bool quickLookOpen: false
    property int quickLookIndex: 0
    property string lastCopiedId: ""

    readonly property var currentQuickLookItem: {
        if (!items || items.length === 0)
            return null;
        const idx = Math.max(0, Math.min(quickLookIndex, items.length - 1));
        return items[idx] || null;
    }

    readonly property int tempCount: {
        let n = 0;
        for (const it of items) {
            if (!it.saved)
                n++;
        }
        return n;
    }

    readonly property int savedCount: {
        let n = 0;
        for (const it of items) {
            if (it.saved)
                n++;
        }
        return n;
    }

    function reloadIndex(): void {
        indexFile.reload();
    }

    function registerCapture(path: string, width: int, height: int): void {
        registerProc.running = false;
        registerProc.command = [root.helper, "register", path, String(width || 0), String(height || 0)];
        registerProc.running = true;
    }

    function captureFullscreen(): void {
        fullscreenProc.running = false;
        fullscreenProc.command = [root.helper, "fullscreen"];
        fullscreenProc.running = true;
    }

    function copyItem(id: string): void {
        if (!id)
            return;
        Quickshell.execDetached([root.helper, "copy", id]);
        root.lastCopiedId = id;
        copiedResetTimer.restart();
    }

    function saveItem(id: string): void {
        if (!id)
            return;
        saveProc.running = false;
        saveProc.targetId = id;
        saveProc.command = [root.helper, "save", id];
        saveProc.running = true;
    }

    function editItem(id: string): void {
        if (!id)
            return;
        Quickshell.execDetached([root.helper, "edit", id]);
        dismissToast();
        closeQuickLook();
        closeGallery();
    }

    function deleteItem(id: string): void {
        if (!id)
            return;
        if (root.activeToast && root.activeToast.id === id)
            dismissToast();
        actionProc.running = false;
        actionProc.command = [root.helper, "delete", id];
        actionProc.running = true;
    }

    function clearTemporary(): void {
        if (root.activeToast && !root.activeToast.saved)
            dismissToast();
        actionProc.running = false;
        actionProc.command = [root.helper, "clear-temp"];
        actionProc.running = true;
    }

    function openFolder(id: string): void {
        if (id)
            Quickshell.execDetached([root.helper, "open-folder", id]);
        else
            Quickshell.execDetached([root.helper, "open-folder"]);
    }

    function prune(): void {
        pruneProc.running = false;
        pruneProc.command = [root.helper, "prune"];
        pruneProc.running = true;
    }

    function showToastForEntry(entry: var): void {
        if (!entry)
            return;
        root.activeToast = entry;
        root.toastSeq += 1;
        root.toastVisible = true;
    }

    function dismissToast(): void {
        root.toastVisible = false;
    }

    function openQuickLookById(id: string): void {
        dismissToast();
        closeGallery();
        reloadIndex();
        let idx = 0;
        if (id && items && items.length > 0) {
            const found = items.findIndex(it => it.id === id);
            if (found >= 0)
                idx = found;
        }
        root.quickLookIndex = idx;
        root.quickLookOpen = true;
    }

    function openQuickLookAt(index: int): void {
        if (!items || items.length === 0)
            return;
        dismissToast();
        closeGallery();
        root.quickLookIndex = Math.max(0, Math.min(index, items.length - 1));
        root.quickLookOpen = true;
    }

    function closeQuickLook(): void {
        root.quickLookOpen = false;
    }

    function nextQuickLook(): void {
        if (!items || items.length <= 1)
            return;
        root.quickLookIndex = (root.quickLookIndex + 1) % items.length;
    }

    function prevQuickLook(): void {
        if (!items || items.length <= 1)
            return;
        root.quickLookIndex = (root.quickLookIndex - 1 + items.length) % items.length;
    }

    function openGallery(): void {
        dismissToast();
        closeQuickLook();
        reloadIndex();
        root.galleryOpen = true;
    }

    function closeGallery(): void {
        root.galleryOpen = false;
    }

    function toggleGallery(): void {
        if (root.galleryOpen)
            closeGallery();
        else
            openGallery();
    }

    function effectivePath(item: var): string {
        if (!item)
            return "";
        if (item.saved && item.savedPath)
            return item.savedPath;
        return item.path || "";
    }

    function formatRelativeTime(epochSec: real): string {
        if (!epochSec)
            return "";
        const diff = Math.max(0, Math.floor(Date.now() / 1000 - epochSec));
        if (diff < 45)
            return "ahora";
        if (diff < 3600)
            return `hace ${Math.floor(diff / 60)} min`;
        if (diff < 86400)
            return `hace ${Math.floor(diff / 3600)} h`;
        const days = Math.floor(diff / 86400);
        return days === 1 ? "ayer" : `hace ${days} d`;
    }

    Component.onCompleted: {
        reloadIndex();
        prune();
    }

    Timer {
        id: copiedResetTimer
        interval: 1150
        onTriggered: root.lastCopiedId = ""
    }

    Timer {
        id: periodicPrune
        interval: 3600 * 1000
        repeat: true
        running: true
        onTriggered: root.prune()
    }

    FileView {
        id: indexFile
        path: root.indexPath
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                root.items = Array.isArray(parsed) ? parsed : [];
                if (root.activeToast) {
                    const updated = root.items.find(it => it.id === root.activeToast.id);
                    if (updated)
                        root.activeToast = updated;
                }
                if (root.quickLookOpen && root.items.length === 0)
                    root.quickLookOpen = false;
                else if (root.quickLookIndex >= root.items.length)
                    root.quickLookIndex = Math.max(0, root.items.length - 1);
            } catch (e) {
                root.items = [];
            }
        }
        onLoadFailed: {
            root.items = [];
        }
    }

    Process {
        id: registerProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(text);
                    if (res.ok && res.entry) {
                        root.reloadIndex();
                        root.showToastForEntry(res.entry);
                    }
                } catch (e) {
                    console.warn("Screenshots register parse error:", e);
                }
            }
        }
    }

    Process {
        id: fullscreenProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(text);
                    if (res.ok && res.entry) {
                        root.reloadIndex();
                        root.showToastForEntry(res.entry);
                    }
                } catch (e) {
                    console.warn("Screenshots fullscreen parse error:", e);
                }
            }
        }
    }

    Process {
        id: saveProc
        property string targetId: ""
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(text);
                    if (res.ok) {
                        if (root.activeToast && root.activeToast.id === saveProc.targetId) {
                            const updated = Object.assign({}, root.activeToast, {
                                saved: true,
                                savedPath: res.savedPath || ""
                            });
                            root.activeToast = updated;
                        }
                        root.reloadIndex();
                    }
                } catch (e) {
                    console.warn("Screenshots save parse error:", e);
                }
            }
        }
    }

    Process {
        id: actionProc
        onExited: root.reloadIndex()
    }

    Process {
        id: pruneProc
        onExited: root.reloadIndex()
    }
}
