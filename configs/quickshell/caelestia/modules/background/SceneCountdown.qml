import QtQuick
import qs.services

Item {
    id: root

    required property SceneTheme theme
    property int count: 24
    property color fill: theme.accent

    readonly property var ev: DesktopData.next
    readonly property bool live: ev !== null && ev.start <= DesktopData.now
    readonly property real fraction: {
        if (!ev)
            return 0;
        const n = DesktopData.now;
        if (live)
            return Math.min(1, (n - ev.start) / (ev.end - ev.start));
        const from = Math.max(DesktopData.previousEnd ? +DesktopData.previousEnd : 0, +ev.start - 4 * 3600000);
        return Math.min(1, Math.max(0, (n - from) / (ev.start - from)));
    }

    implicitHeight: 16
    visible: ev !== null

    SceneSegments {
        anchors.fill: parent
        visible: !root.live
        theme: root.theme
        spacing: 4
        count: root.count
        fill: root.fill
        trackOpacity: 0.5
        filled: Math.floor(root.fraction * root.count)
        pulseAt: Math.min(root.count - 1, Math.floor(root.fraction * root.count))
    }

    Rectangle {
        visible: root.live
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 8
        color: root.theme.faint

        Rectangle {
            width: parent.width * root.fraction
            height: parent.height
            color: root.fill
        }
    }
}
