import QtQuick
import qs.services

Column {
    id: root

    required property SceneTheme theme
    property string label: "Siguiente"
    property int titleSize: 70
    property int titleWeight: 750
    property string titleFamily: theme.sans
    property bool upper: true
    property int etaSize: 44
    property color etaColor: theme.accent

    readonly property var ev: DesktopData.next
    readonly property bool live: ev !== null && ev.start <= DesktopData.now
    readonly property string eta: {
        if (!ev)
            return "nada más hoy";
        if (live)
            return "Ahora";
        const m = Math.max(0, Math.round((ev.start - DesktopData.now) / 60000));
        const h = Math.floor(m / 60);
        return "en " + (h ? h + " h " + String(m % 60).padStart(2, "0") : m + " min");
    }

    SceneLabel {
        width: root.width
        theme: root.theme
        text: root.label
    }

    Text {
        width: root.width
        topPadding: 22
        text: root.ev ? (root.upper ? root.ev.title.toUpperCase() : root.ev.title) : "Libre"
        elide: Text.ElideRight
        color: titleLink.containsMouse ? root.theme.accent : root.theme.ink
        font.family: root.titleFamily
        font.pixelSize: root.titleSize
        font.weight: root.titleWeight
        font.letterSpacing: -root.titleSize * 0.02

        SceneLink {
            id: titleLink

            anchors.fill: parent
            anchors.topMargin: parent.topPadding
            onClicked: DesktopData.openAgenda()
        }
    }

    Text {
        topPadding: 14
        text: root.eta
        color: root.etaColor
        font.family: root.theme.sans
        font.pixelSize: root.etaSize
        font.weight: Font.DemiBold
    }

    Row {
        topPadding: 8
        spacing: 0
        visible: root.ev !== null

        Text {
            text: root.ev ? Qt.formatTime(root.ev.start, "HH:mm") + (root.ev.place ? " · " : "") : ""
            color: root.theme.dim
            font.family: root.theme.mono
            font.pixelSize: 21
        }

        Text {
            text: root.ev?.place ?? ""
            color: placeLink.containsMouse ? root.theme.accent : root.theme.dim
            font.family: root.theme.mono
            font.pixelSize: 21
            font.underline: placeLink.containsMouse

            SceneLink {
                id: placeLink

                anchors.fill: parent
                onClicked: DesktopData.openMaps(root.ev.address)
            }
        }

        Text {
            visible: !!root.ev?.place
            leftPadding: 8
            text: "north_east"
            color: placeLink.containsMouse ? root.theme.accent : root.theme.faint
            font.family: root.theme.icons
            font.pixelSize: 20
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    Item {
        width: 1
        height: 20
    }

    SceneCountdown {
        width: root.width
        height: 16
        theme: root.theme
        fill: root.etaColor
    }
}
