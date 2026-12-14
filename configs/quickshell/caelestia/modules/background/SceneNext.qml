import QtQuick
import qs.services

Column {
    id: root

    required property SceneTheme theme
    property string label: "Siguiente"
    property int titleSize: 40
    property int titleWeight: 700
    property string titleFamily: theme.sans
    property bool upper: false
    property int etaSize: 64
    property color etaColor: theme.accent
    property int urgentMinutes: 30

    readonly property var ev: DesktopData.next
    readonly property bool live: ev !== null && ev.start <= DesktopData.now
    readonly property int minutes: ev ? Math.max(0, Math.round((ev.start - DesktopData.now) / 60000)) : 0
    readonly property bool urgent: ev !== null && !live && minutes < urgentMinutes
    readonly property color tone: urgent ? theme.hot : etaColor
    readonly property string eta: {
        if (!ev)
            return "nada más hoy";
        if (live)
            return "Ahora";
        const h = Math.floor(minutes / 60);
        return "en " + (h ? h + " h " + String(minutes % 60).padStart(2, "0") : minutes + " min");
    }

    SceneLabel {
        width: root.width
        theme: root.theme
        text: root.label
    }

    Text {
        topPadding: 12
        text: root.eta
        color: root.tone
        font.family: root.theme.sans
        font.pixelSize: root.etaSize
        font.weight: Font.Bold
        font.letterSpacing: -root.etaSize * 0.02
    }

    Text {
        visible: root.ev !== null
        width: root.width
        topPadding: 4
        text: root.ev ? (root.upper ? root.ev.title.toUpperCase() : root.ev.title) : ""
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        elide: Text.ElideRight
        color: titleLink.containsMouse ? root.theme.accent : root.theme.ink
        font.family: root.titleFamily
        font.pixelSize: root.titleSize
        font.weight: root.titleWeight

        SceneLink {
            id: titleLink

            anchors.fill: parent
            anchors.topMargin: parent.topPadding
            onClicked: DesktopData.openAgenda()
        }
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
        visible: root.ev !== null
        width: 1
        height: 18
    }

    SceneCountdown {
        width: root.width
        height: 16
        theme: root.theme
        fill: root.tone
    }
}
