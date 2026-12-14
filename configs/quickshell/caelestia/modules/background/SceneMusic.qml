import QtQuick
import QtQuick.Effects
import Quickshell.Services.Mpris
import qs.services

Item {
    id: root

    required property SceneTheme theme
    property int coverSize: 76
    property bool showLabel: true

    readonly property MprisPlayer player: Players.active
    readonly property bool playing: player?.isPlaying ?? false

    property int pausedMinutes: 0
    property int hideAfterMinutes: 10

    readonly property bool shown: player !== null && (playing || pausedMinutes < hideAfterMinutes)

    visible: shown
    implicitHeight: shown ? col.implicitHeight : 0

    onPlayingChanged: pausedMinutes = 0

    Timer {
        interval: 60000
        repeat: true
        running: root.player !== null && !root.playing
        onTriggered: root.pausedMinutes++
    }

    function mmss(s: real): string {
        const t = Math.max(0, Math.floor(s || 0));
        return Math.floor(t / 60) + ":" + String(t % 60).padStart(2, "0");
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.playing && root.visible
        onTriggered: root.player.positionChanged()
    }

    Column {
        id: col

        width: root.width

        SceneLabel {
            visible: root.showLabel
            width: root.width
            theme: root.theme
            text: !root.player ? "Música" : root.playing ? "Sonando" : "En pausa"
        }

        Item {
            visible: root.showLabel
            width: 1
            height: 16
        }

        Row {
            spacing: 20

            Rectangle {
                width: root.coverSize
                height: root.coverSize
                radius: 2
                color: "transparent"
                border.color: root.theme.faint
                border.width: 1

                Image {
                    id: art

                    anchors.fill: parent
                    anchors.margins: 1
                    visible: false
                    source: Players.getArtUrl(root.player)
                    sourceSize.width: root.coverSize * 2
                    sourceSize.height: root.coverSize * 2
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                MultiEffect {
                    anchors.fill: art
                    source: art
                    visible: art.status === Image.Ready
                    saturation: -1
                    colorization: 0.35
                    colorizationColor: root.theme.ink
                    contrast: 0.12
                }

                Rectangle {
                    anchors.fill: parent
                    visible: link.containsMouse
                    color: Qt.rgba(0, 0, 0, 0.45)

                    Text {
                        anchors.centerIn: parent
                        text: root.playing ? "pause" : "play_arrow"
                        color: root.theme.ink
                        font.family: root.theme.icons
                        font.pixelSize: root.coverSize * 0.5
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: !root.player && !link.containsMouse
                    text: "music_note"
                    color: root.theme.dim
                    font.family: root.theme.icons
                    font.pixelSize: root.coverSize * 0.42
                }
            }

            Column {
                width: root.width - root.coverSize - 20
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.player?.trackTitle || "Spotify"
                    color: link.containsMouse ? root.theme.accent : root.theme.ink
                    font.family: root.theme.sans
                    font.pixelSize: 30
                    font.weight: Font.Bold
                }

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.player ? (root.player.trackArtist || root.player.identity) : "Toca para seguir escuchando"
                    color: root.theme.dim
                    font.family: root.theme.mono
                    font.pixelSize: 21
                }
            }
        }

        Item {
            visible: root.player !== null && (root.player.lengthSupported ?? true) && root.player.length > 0
            width: root.width
            height: visible ? 38 : 0

            Text {
                id: pos

                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 6
                text: root.mmss(root.player?.position)
                color: root.theme.dim
                font.family: root.theme.mono
                font.pixelSize: 17
            }

            Text {
                id: len

                anchors.right: parent.right
                anchors.verticalCenter: pos.verticalCenter
                text: root.mmss(root.player?.length)
                color: root.theme.dim
                font.family: root.theme.mono
                font.pixelSize: 17
            }

            Rectangle {
                anchors.left: pos.right
                anchors.leftMargin: 14
                anchors.right: len.left
                anchors.rightMargin: 14
                anchors.verticalCenter: pos.verticalCenter
                height: 3
                color: root.theme.faint

                Rectangle {
                    width: parent.width * Math.min(1, (root.player?.position ?? 0) / Math.max(1, root.player?.length ?? 1))
                    height: parent.height
                    color: root.theme.ink
                }
            }
        }
    }

    SceneLink {
        id: link

        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                root.player?.next();
            else
                DesktopData.toggleMusic();
        }
    }
}
