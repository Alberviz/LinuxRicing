pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import qs.components.misc
import qs.services

Scope {
    id: root

    ScreenshotToast {}
    ScreenshotGallery {}

    IpcHandler {
        target: "screenshots"

        function toggle(): void {
            Screenshots.toggleGallery();
        }

        function open(): void {
            Screenshots.openGallery();
        }

        function close(): void {
            Screenshots.closeGallery();
        }

        function fullscreen(): void {
            Screenshots.captureFullscreen();
        }

        function prune(): void {
            Screenshots.prune();
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "screenshotsGallery"
        description: "Open recent screenshots gallery"
        onPressed: Screenshots.toggleGallery()
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "screenshotFull"
        description: "Take fullscreen screenshot to clipboard + preview"
        onPressed: Screenshots.captureFullscreen()
    }
}
