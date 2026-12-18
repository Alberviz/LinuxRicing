pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.services

PanelWindow {
    id: win

    required property var elysium
    readonly property bool shown: elysium.musicHudVisible
    readonly property color accent: "#f5b963"
    property real ringFrac: 0

    screen: elysium.consoleScreen
    visible: shown || card.opacity > 0.01
    color: "transparent"
    WlrLayershell.namespace: "caelestia-elysium-music-hud"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors.top: true
    anchors.right: true
    implicitWidth: 490
    implicitHeight: 300

    mask: Region {
        item: maskTarget
    }

    Item {
        id: maskTarget

        x: win.shown ? card.x : 0
        y: win.shown ? card.y : 0
        width: win.shown ? card.width : 0
        height: win.shown ? card.height : 0
    }

    ServiceRef {
        service: win.shown && win.elysium.spotifyPlaying ? Audio.cava : null
    }

    function restartRing(): void {
        ringAnim.stop();
        win.ringFrac = 1.0;
        if (win.shown)
            ringAnim.start();
    }

    onShownChanged: {
        if (shown)
            restartRing();
        else
            ringAnim.stop();
    }

    Connections {
        target: win.elysium

        function onHudIdleTokenChanged(): void {
            if (win.shown)
                win.restartRing();
        }
    }

    NumberAnimation {
        id: ringAnim

        target: win
        property: "ringFrac"
        from: 1.0
        to: 0.0
        duration: PowerSaving.active ? 0 : 6000
    }

    Rectangle {
        id: card

        anchors.right: parent.right
        anchors.rightMargin: 40
        y: win.shown ? 36 : 16
        width: 410
        implicitHeight: body.implicitHeight + 38
        height: implicitHeight
        radius: 26
        color: Qt.rgba(12 / 255, 14 / 255, 22 / 255, 0.96)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.16)
        opacity: win.shown ? 1 : 0
        scale: win.shown ? 1 : 0.96
        transformOrigin: Item.TopRight
        clip: true

        Behavior on y {
            NumberAnimation {
                duration: PowerSaving.active ? 0 : 280
                easing.type: Easing.OutCubic
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: PowerSaving.active ? 0 : 220
                easing.type: Easing.OutCubic
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: PowerSaving.active ? 0 : 280
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            height: 1
            color: Qt.rgba(1, 1, 1, 0.24)
        }

        ColumnLayout {
            id: body

            anchors.fill: parent
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            anchors.topMargin: 20
            anchors.bottomMargin: 18
            spacing: 11

            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                StyledClippingRect {
                    Layout.preferredWidth: 64
                    Layout.preferredHeight: 64
                    Layout.alignment: Qt.AlignVCenter
                    radius: 14
                    color: Qt.rgba(1, 1, 1, 0.06)

                    Image {
                        id: hudCover

                        anchors.fill: parent
                        source: win.elysium.trackArtUrl
                        sourceSize.width: 192
                        sourceSize.height: 192
                        fillMode: Image.PreserveAspectCrop
                        smooth: true
                        mipmap: true
                        asynchronous: true
                        visible: status === Image.Ready
                    }

                    MaterialIcon {
                        anchors.centerIn: parent
                        visible: hudCover.status !== Image.Ready
                        text: "music_note"
                        color: win.accent
                        fontStyle: Tokens.font.icon.size(21).build()
                        renderType: Text.CurveRendering
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    StyledText {
                        Layout.fillWidth: true
                        text: {
                            const parts = ["LB + ↓"];
                            const dev = win.elysium.spotifyDeviceLabel;
                            parts.push(dev ? `SPOTIFY ${dev}` : "SPOTIFY");
                            if (win.elysium.spotifyVolumeText.length > 0)
                                parts.push(win.elysium.spotifyVolumeText);
                            return parts.join(" · ").toUpperCase();
                        }
                        color: win.accent
                        font.family: Tokens.font.label.small.family
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.9
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: win.elysium.hasTrack ? win.elysium.trackTitle : qsTr("Nada sonando")
                        color: "#f7f5fa"
                        font.family: Tokens.font.title.medium.family
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: win.elysium.hasTrack
                            ? (win.elysium.trackArtist || "Spotify")
                            : qsTr("Pulsa A para reproducir")
                        color: "#c6c2ce"
                        font.pixelSize: 13
                        elide: Text.ElideRight
                    }
                }
            }

            Row {
                Layout.fillWidth: true
                Layout.preferredHeight: 22
                spacing: 3

                Repeater {
                    model: 24

                    delegate: Rectangle {
                        required property int index

                        readonly property var vals: Audio.cava.values || []
                        readonly property real raw: (win.shown && win.elysium.spotifyPlaying && vals.length > 0)
                            ? (vals[Math.min(vals.length - 1, Math.floor(index * vals.length / 24))] ?? 0)
                            : 0
                        readonly property real norm: Math.max(0, Math.min(1, raw))

                        width: Math.max(2, (parent.width - 23 * 3) / 24)
                        height: Math.max(4, Math.round(4 + norm * 18))
                        anchors.bottom: parent.bottom
                        radius: 2
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#ffe0ad" }
                            GradientStop { position: 0.7; color: "#f5b963" }
                            GradientStop { position: 1.0; color: Qt.rgba(245 / 255, 185 / 255, 99 / 255, 0.25) }
                        }

                        Behavior on height {
                            NumberAnimation {
                                duration: PowerSaving.active ? 0 : 95
                                easing.type: Easing.OutQuad
                            }
                        }
                    }
                }
            }

            Row {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 2
                Layout.bottomMargin: 2
                spacing: 12

                TransportBtn {
                    iconName: "skip_previous"
                    filled: true
                    iconSize: 21
                    onClicked: {
                        win.elysium.bumpMusicHud();
                        win.elysium.sfx("move");
                        win.elysium.spotifyPrev();
                    }
                }

                TransportBtn {
                    primary: true
                    size: 46
                    iconName: win.elysium.spotifyPlaying ? "pause" : "play_arrow"
                    filled: true
                    iconSize: 26
                    onClicked: {
                        win.elysium.bumpMusicHud();
                        win.elysium.sfx(win.elysium.spotifyPlaying ? "toggle_off" : "toggle_on");
                        win.elysium.spotifyPlayPause();
                    }
                }

                TransportBtn {
                    iconName: "skip_next"
                    filled: true
                    iconSize: 21
                    onClicked: {
                        win.elysium.bumpMusicHud();
                        win.elysium.sfx("move");
                        win.elysium.spotifyNext();
                    }
                }

                TransportBtn {
                    iconName: "shuffle"
                    toggled: win.elysium.spotifyShuffle
                    iconSize: 19
                    onClicked: {
                        win.elysium.bumpMusicHud();
                        win.elysium.spotifyToggleShuffle();
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Qt.rgba(1, 1, 1, 0.08)
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                HudHint {
                    letter: "A"
                    label: win.elysium.spotifyPlaying ? qsTr("Pausa") : qsTr("Play")
                }

                HudHint {
                    letter: "LB/RB"
                    label: qsTr("Pista")
                }

                HudHint {
                    letter: "X"
                    label: qsTr("Aleatorio")
                    accented: win.elysium.spotifyShuffle
                }

                HudHint {
                    letter: "↑↓"
                    label: qsTr("Vol")
                }

                Item {
                    Layout.fillWidth: true
                }

                HudHint {
                    letter: "B"
                    label: qsTr("Cerrar")
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 2.5
                radius: 2
                color: Qt.rgba(1, 1, 1, 0.12)

                Rectangle {
                    height: parent.height
                    width: parent.width * Math.max(0, Math.min(1, win.ringFrac))
                    radius: 2
                    color: win.accent
                }
            }
        }
    }

    component TransportBtn: Rectangle {
        id: tb

        property string iconName
        property bool filled: false
        property bool primary: false
        property bool toggled: false
        property int size: 40
        property int iconSize: 20

        signal clicked()

        width: size
        height: size
        radius: size / 2
        color: primary
            ? win.accent
            : (toggled
                ? Qt.rgba(245 / 255, 185 / 255, 99 / 255, 0.22)
                : (tbArea.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06)))
        border.width: primary ? 0 : 1
        border.color: toggled ? Qt.rgba(245 / 255, 185 / 255, 99 / 255, 0.65) : Qt.rgba(1, 1, 1, 0.14)
        scale: tbArea.pressed ? 0.92 : 1.0

        Behavior on scale {
            NumberAnimation {
                duration: 120
                easing.type: Easing.OutCubic
            }
        }

        MaterialIcon {
            anchors.centerIn: parent
            text: tb.iconName
            fill: tb.filled ? 1 : 0
            color: tb.primary ? "#0c0906" : (tb.toggled ? win.accent : "#f7f5fa")
            fontStyle: Tokens.font.icon.size(Math.max(10, Math.round((tb.iconSize) * 0.75))).build()
            renderType: Text.CurveRendering
        }

        MouseArea {
            id: tbArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tb.clicked()
        }
    }

    component HudHint: Row {
        property string letter
        property string label
        property bool accented: false

        spacing: 5

        PadGlyph {
            anchors.verticalCenter: parent.verticalCenter
            size: 20
            letter: parent.letter
            tone: parent.accented ? win.accent : "#f7f5fa"
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.label
            color: parent.accented ? win.accent : "#c6c2ce"
            font.family: Tokens.font.label.small.family
            font.pixelSize: 12
            font.weight: Font.Medium
        }
    }
}
