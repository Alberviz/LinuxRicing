pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.services

Item {
    id: root

    required property var elysium
    readonly property color accent: "#f5b963"
    readonly property bool isActiveWorld: elysium.consoleShown && elysium.activeWorld === 1
    readonly property bool inPlaylist: elysium.activePlaylist !== null
    property string zone: "player"   // "player" | "playlists"
    property int plIdx: 0
    property int trackIdx: 0

    readonly property var playlists: elysium.playlists || []
    readonly property var tracks: elysium.playlistTracks || []
    readonly property int cols: 3

    ServiceRef {
        service: root.isActiveWorld && root.elysium.spotifyPlaying ? Audio.cava : null
    }

    onPlaylistsChanged: {
        if (plIdx >= playlists.length)
            plIdx = Math.max(0, playlists.length - 1);
    }

    onInPlaylistChanged: {
        if (inPlaylist) {
            trackIdx = 0;
            zone = "playlists";
        }
    }

    function fmtTime(s: real): string {
        const total = Math.max(0, Math.floor(s || 0));
        const m = Math.floor(total / 60);
        const sec = total % 60;
        return `${m}:${sec < 10 ? "0" : ""}${sec}`;
    }

    function handlePad(b: string): bool {
        if (inPlaylist) {
            if (b === "b") {
                elysium.closePlaylistTracks();
                elysium.sfx("back");
                return true;
            }
            if (b === "up") {
                if (tracks.length > 0) {
                    trackIdx = Math.max(0, trackIdx - 1);
                    trackList.positionViewAtIndex(trackIdx, ListView.Contain);
                    elysium.sfx("move");
                }
                return true;
            }
            if (b === "down") {
                if (tracks.length > 0) {
                    trackIdx = Math.min(tracks.length - 1, trackIdx + 1);
                    trackList.positionViewAtIndex(trackIdx, ListView.Contain);
                    elysium.sfx("move");
                }
                return true;
            }
            if (b === "lb") {
                if (tracks.length > 0) {
                    trackIdx = Math.max(0, trackIdx - 8);
                    trackList.positionViewAtIndex(trackIdx, ListView.Contain);
                    elysium.sfx("move");
                }
                return true;
            }
            if (b === "rb") {
                if (tracks.length > 0) {
                    trackIdx = Math.min(tracks.length - 1, trackIdx + 8);
                    trackList.positionViewAtIndex(trackIdx, ListView.Contain);
                    elysium.sfx("move");
                }
                return true;
            }
            if (b === "a") {
                const tr = tracks[trackIdx];
                if (tr?.uri) {
                    elysium.sfx("confirm");
                    elysium.playTrack(tr.uri);
                }
                return true;
            }
            if (b === "x") {
                elysium.sfx("confirm");
                elysium.playPlaylistFromStart(elysium.activePlaylist);
                return true;
            }
            if (b === "y") {
                const pl = elysium.activePlaylist;
                const sameCtx = pl?.uri && elysium.spotifyState?.contexto === pl.uri;
                if (sameCtx) {
                    elysium.spotifyToggleShuffle();
                } else {
                    elysium.sfx("confirm");
                    elysium.playPlaylist(pl, true);
                }
                return true;
            }
            return true;
        }

        if (b === "b") {
            elysium.setActiveWorld(0);
            return true;
        }

        if (zone === "player") {
            if (b === "right") {
                if (playlists.length > 0) {
                    zone = "playlists";
                    elysium.sfx("move");
                }
                return true;
            }
            if (b === "a") {
                elysium.sfx(elysium.spotifyPlaying ? "toggle_off" : "toggle_on");
                elysium.spotifyPlayPause();
                return true;
            }
            if (b === "x") {
                elysium.spotifyToggleShuffle();
                return true;
            }
            return false;
        }

        // zone === "playlists"
        if (b === "left") {
            if (plIdx % cols === 0) {
                zone = "player";
                elysium.sfx("move");
            } else if (plIdx > 0) {
                plIdx--;
                plGrid.positionViewAtIndex(plIdx, GridView.Contain);
                elysium.sfx("move");
            }
            return true;
        }
        if (b === "right") {
            if (plIdx + 1 < playlists.length) {
                plIdx++;
                plGrid.positionViewAtIndex(plIdx, GridView.Contain);
                elysium.sfx("move");
            }
            return true;
        }
        if (b === "up") {
            if (plIdx - cols >= 0) {
                plIdx -= cols;
                plGrid.positionViewAtIndex(plIdx, GridView.Contain);
                elysium.sfx("move");
            }
            return true;
        }
        if (b === "down") {
            if (plIdx + cols < playlists.length) {
                plIdx += cols;
                plGrid.positionViewAtIndex(plIdx, GridView.Contain);
                elysium.sfx("move");
            } else if (plIdx < playlists.length - 1) {
                plIdx = playlists.length - 1;
                plGrid.positionViewAtIndex(plIdx, GridView.Contain);
                elysium.sfx("move");
            }
            return true;
        }
        if (b === "a") {
            const pl = playlists[plIdx];
            if (pl) {
                elysium.sfx("dialog");
                elysium.openPlaylistTracks(pl);
            } else if (elysium.playlistsNeedSpotify) {
                elysium.sfx("confirm");
                elysium.loadPlaylists(true);
            }
            return true;
        }
        if (b === "x") {
            const pl = playlists[plIdx];
            if (pl) {
                elysium.sfx("confirm");
                elysium.playPlaylistFromStart(pl);
            }
            return true;
        }
        if (b === "y") {
            const pl = playlists[plIdx];
            if (pl) {
                const sameCtx = pl?.uri && elysium.spotifyState?.contexto === pl.uri;
                if (sameCtx) {
                    elysium.spotifyToggleShuffle();
                } else {
                    elysium.sfx("confirm");
                    elysium.playPlaylist(pl, true);
                }
            }
            return true;
        }
        return false;
    }

    RowLayout {
        anchors.fill: parent
        spacing: 52

        // --- Columna izquierda: Reproductor + Cava + Transporte clásico ---
        Rectangle {
            id: playerCol

            readonly property bool focused: !root.inPlaylist && root.zone === "player"

            Layout.preferredWidth: 370
            Layout.alignment: Qt.AlignVCenter
            implicitHeight: playerLayout.implicitHeight + 48
            radius: 28
            color: Qt.rgba(1, 1, 1, 0.05)
            border.width: playerCol.focused ? 1.5 : 1
            border.color: playerCol.focused ? Qt.rgba(245 / 255, 185 / 255, 99 / 255, 0.80) : Qt.rgba(1, 1, 1, 0.14)

            Behavior on border.color {
                ColorAnimation { duration: 200 }
            }

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 28
                anchors.rightMargin: 28
                height: 1
                color: Qt.rgba(1, 1, 1, 0.22)
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.zone = "player"
            }

            ColumnLayout {
                id: playerLayout

                anchors.fill: parent
                anchors.margins: 24
                spacing: 15

                StyledClippingRect {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 322
                    radius: 20
                    color: Qt.rgba(1, 1, 1, 0.06)

                    Image {
                        id: mainCover

                        anchors.fill: parent
                        source: root.elysium.trackArtUrl
                        sourceSize.width: 640
                        sourceSize.height: 640
                        fillMode: Image.PreserveAspectCrop
                        smooth: true
                        mipmap: true
                        asynchronous: true
                        visible: status === Image.Ready
                        scale: root.elysium.spotifyPlaying ? 1.03 : 1.0

                        Behavior on scale {
                            NumberAnimation {
                                duration: PowerSaving.active ? 0 : 420
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    MaterialIcon {
                        anchors.centerIn: parent
                        visible: mainCover.status !== Image.Ready
                        text: "music_note"
                        color: root.accent
                        fontStyle: Tokens.font.icon.size(48).build()
                        renderType: Text.CurveRendering
                    }
                }

                // 20 barras Cava reales (gateadas solo cuando Música está visible y suena)
                Row {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    spacing: 4

                    Repeater {
                        model: 20

                        delegate: Rectangle {
                            required property int index

                            readonly property var vals: Audio.cava.values || []
                            readonly property real raw: (root.isActiveWorld && root.elysium.spotifyPlaying && vals.length > 0)
                                ? (vals[Math.min(vals.length - 1, Math.floor(index * vals.length / 20))] ?? 0)
                                : 0
                            readonly property real norm: Math.max(0, Math.min(1, raw))

                            width: Math.max(3, (parent.width - 19 * 4) / 20)
                            height: Math.max(5, Math.round(5 + norm * 31))
                            anchors.bottom: parent.bottom
                            radius: 3
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#ffd89b" }
                                GradientStop { position: 0.6; color: "#f5b963" }
                                GradientStop { position: 1.0; color: Qt.rgba(245 / 255, 185 / 255, 99 / 255, 0.28) }
                            }

                            Behavior on height {
                                NumberAnimation {
                                    duration: PowerSaving.active ? 0 : 100
                                    easing.type: Easing.OutQuad
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    StyledText {
                        Layout.fillWidth: true
                        text: {
                            const status = root.elysium.spotifyPlaying ? qsTr("SONANDO") : qsTr("EN PAUSA");
                            const dev = root.elysium.spotifyDeviceLabel;
                            return dev ? `${status} · SPOTIFY ${dev.toUpperCase()}` : `${status} · SPOTIFY`;
                        }
                        color: root.accent
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.9
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: root.elysium.hasTrack ? root.elysium.trackTitle : qsTr("Nada sonando")
                        color: "#f7f5fa"
                        font.family: Tokens.font.display.small.family
                        font.pixelSize: 27
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: root.elysium.hasTrack
                            ? (root.elysium.trackArtist || "Spotify")
                            : qsTr("Elige una playlist o pulsa A")
                        color: "#c6c2ce"
                        font.pixelSize: 14
                        elide: Text.ElideRight
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Qt.rgba(1, 1, 1, 0.16)

                        Rectangle {
                            height: parent.height
                            radius: 2
                            color: root.accent
                            width: parent.width * (root.elysium.trackLength > 0
                                ? Math.max(0, Math.min(1, root.elysium.trackPosition / root.elysium.trackLength))
                                : 0)

                            Behavior on width {
                                NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        StyledText {
                            text: root.fmtTime(root.elysium.trackPosition)
                            color: "#c6c2ce"
                            font.pixelSize: 12
                        }

                        Item { Layout.fillWidth: true }

                        StyledText {
                            text: root.fmtTime(root.elysium.trackLength)
                            color: "#c6c2ce"
                            font.pixelSize: 12
                        }
                    }
                }

                Row {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 2
                    spacing: 12

                    TransportBtn {
                        iconName: "skip_previous"
                        filled: true
                        iconSize: 22
                        onClicked: {
                            root.elysium.sfx("move");
                            root.elysium.spotifyPrev();
                        }
                    }

                    TransportBtn {
                        primary: true
                        size: 50
                        iconName: root.elysium.spotifyPlaying ? "pause" : "play_arrow"
                        filled: true
                        iconSize: 28
                        onClicked: {
                            root.elysium.sfx(root.elysium.spotifyPlaying ? "toggle_off" : "toggle_on");
                            root.elysium.spotifyPlayPause();
                        }
                    }

                    TransportBtn {
                        iconName: "skip_next"
                        filled: true
                        iconSize: 22
                        onClicked: {
                            root.elysium.sfx("move");
                            root.elysium.spotifyNext();
                        }
                    }

                    TransportBtn {
                        iconName: "shuffle"
                        toggled: root.elysium.spotifyShuffle
                        iconSize: 20
                        onClicked: root.elysium.spotifyToggleShuffle()
                    }
                }
            }
        }

        // --- Columna derecha: Cuadrícula de Playlists o Detalle interior ---
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Vista cuadrícula de playlists
            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 12
                anchors.bottomMargin: 0
                spacing: 18
                visible: !root.inPlaylist
                opacity: root.inPlaylist ? 0 : 1

                Behavior on opacity {
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        text: qsTr("Playlists")
                        color: "#f7f5fa"
                        font.family: Tokens.font.display.small.family
                        font.pixelSize: 30
                        font.weight: Font.Normal
                    }

                    StyledText {
                        visible: root.playlists.length > 0
                        text: `  ·  ${root.playlists.length}`
                        color: "#9e99a8"
                        font.pixelSize: 16
                    }

                    Item { Layout.fillWidth: true }

                    StyledText {
                        visible: root.elysium.playlistsLoading
                        text: qsTr("Cargando…")
                        color: root.accent
                        font.pixelSize: 13
                    }
                }

                // Estado vacío / Spotify cerrado
                Rectangle {
                    visible: root.playlists.length === 0 && !root.elysium.playlistsLoading
                    Layout.fillWidth: true
                    Layout.preferredHeight: 160
                    radius: 22
                    color: Qt.rgba(1, 1, 1, 0.045)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.12)

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 10

                        StyledText {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.elysium.playlistsError || qsTr("No hay playlists disponibles")
                            color: "#c6c2ce"
                            font.pixelSize: 15
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: retryLbl.implicitWidth + 32
                            implicitHeight: 38
                            radius: 19
                            color: root.accent

                            StyledText {
                                id: retryLbl
                                anchors.centerIn: parent
                                text: root.elysium.playlistsNeedSpotify ? qsTr("Abrir Spotify") : qsTr("Reintentar")
                                color: "#0c0906"
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.elysium.loadPlaylists(true)
                            }
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.playlists.length > 0

                    GridView {
                        id: plGrid

                        anchors.fill: parent
                        clip: true
                        leftMargin: 10
                        rightMargin: 10
                        topMargin: 6
                        bottomMargin: 120
                        cellWidth: Math.floor((width - leftMargin - rightMargin) / root.cols)
                        cellHeight: 100
                        model: root.playlists

                        delegate: Item {
                            required property int index
                            required property var modelData

                            readonly property bool selected: !root.inPlaylist && root.zone === "playlists" && root.plIdx === index
                            readonly property real relY: y - plGrid.contentY
                            readonly property real bottomDist: plGrid.height - relY
                            readonly property real depthFade: Math.max(0, Math.min(1, bottomDist / 260))
                            readonly property real depthScale: 0.84 + 0.16 * depthFade

                            width: plGrid.cellWidth
                            height: plGrid.cellHeight
                            opacity: selected ? 1.0 : Math.pow(depthFade, 1.35)

                            Rectangle {
                                anchors.fill: parent
                                anchors.leftMargin: 4
                                anchors.rightMargin: 12
                                anchors.topMargin: 4
                                anchors.bottomMargin: 12
                                radius: 18
                                color: selected
                                    ? Qt.rgba(245 / 255, 185 / 255, 99 / 255, 0.22)
                                    : (plArea.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.05))
                                border.width: 1.5
                                border.color: selected ? root.accent : Qt.rgba(1, 1, 1, 0.10)
                                scale: selected ? 1.03 : depthScale
                                transformOrigin: Item.Center

                                Behavior on scale {
                                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                                }

                                Behavior on color {
                                    ColorAnimation { duration: 180 }
                                }

                                Behavior on border.color {
                                    ColorAnimation { duration: 180 }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 11
                                    spacing: 13

                                    StyledClippingRect {
                                        Layout.preferredWidth: 64
                                        Layout.preferredHeight: 64
                                        radius: 12
                                        color: Qt.rgba(1, 1, 1, 0.07)

                                        Image {
                                            id: plImg
                                            anchors.fill: parent
                                            source: modelData.imagen || modelData.portada || ""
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
                                            visible: plImg.status !== Image.Ready
                                            text: "queue_music"
                                            color: "#c6c2ce"
                                            fontStyle: Tokens.font.icon.size(20).build()
                                            renderType: Text.CurveRendering
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        StyledText {
                                            Layout.fillWidth: true
                                            text: modelData.nombre || qsTr("Playlist")
                                            color: "#f7f5fa"
                                            font.pixelSize: 14
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        StyledText {
                                            Layout.fillWidth: true
                                            text: {
                                                const n = modelData.canciones_total ?? modelData.canciones ?? 0;
                                                return qsTr("%1 canciones").arg(n);
                                            }
                                            color: "#c6c2ce"
                                            font.pixelSize: 12
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                MouseArea {
                                    id: plArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.zone = "playlists";
                                        if (root.plIdx === index) {
                                            root.elysium.sfx("dialog");
                                            root.elysium.openPlaylistTracks(modelData);
                                        } else {
                                            root.plIdx = index;
                                            root.elysium.sfx("move");
                                        }
                                    }
                                    onDoubleClicked: {
                                        root.zone = "playlists";
                                        root.plIdx = index;
                                        root.elysium.openPlaylistTracks(modelData);
                                    }
                                }
                            }
                        }
                    }

                    // Degradado inferior hacia el horizonte: da la sensación de que las playlists emergen del abismo
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 210
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.0) }
                            GradientStop { position: 0.65; color: Qt.rgba(0, 0, 0, 0.55) }
                            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.92) }
                        }
                    }
                }
            }

            // Vista interior: Dentro de Playlist
            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 12
                anchors.bottomMargin: 12
                spacing: 18
                visible: root.inPlaylist
                opacity: root.inPlaylist ? 1 : 0

                Behavior on opacity {
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 22

                    StyledClippingRect {
                        Layout.preferredWidth: 92
                        Layout.preferredHeight: 92
                        radius: 16
                        color: Qt.rgba(1, 1, 1, 0.08)

                        Image {
                            id: detailCover
                            anchors.fill: parent
                            source: root.elysium.activePlaylist?.imagen || root.elysium.activePlaylist?.portada || ""
                            sourceSize.width: 280
                            sourceSize.height: 280
                            fillMode: Image.PreserveAspectCrop
                            smooth: true
                            mipmap: true
                            asynchronous: true
                            visible: status === Image.Ready
                        }

                        MaterialIcon {
                            anchors.centerIn: parent
                            visible: detailCover.status !== Image.Ready
                            text: "queue_music"
                            color: root.accent
                            fontStyle: Tokens.font.icon.size(28).build()
                            renderType: Text.CurveRendering
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        StyledText {
                            Layout.fillWidth: true
                            text: root.elysium.activePlaylist?.nombre || qsTr("Playlist")
                            color: "#f7f5fa"
                            font.family: Tokens.font.display.small.family
                            font.pixelSize: 30
                            font.weight: Font.Normal
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: {
                                const pl = root.elysium.activePlaylist;
                                const parts = [];
                                const total = pl?.canciones_total ?? pl?.canciones ?? root.tracks.length;
                                parts.push(qsTr("%1 canciones").arg(total));
                                if (pl?.de)
                                    parts.push(qsTr("de %1").arg(pl.de));
                                return parts.join(" · ");
                            }
                            color: "#c6c2ce"
                            font.pixelSize: 14
                            elide: Text.ElideRight
                        }

                        Row {
                            Layout.topMargin: 8
                            spacing: 10

                            ActionPill {
                                glyph: "X"
                                label: qsTr("Desde el inicio")
                                primary: true
                                onClicked: {
                                    root.elysium.sfx("confirm");
                                    root.elysium.playPlaylistFromStart(root.elysium.activePlaylist);
                                }
                            }

                            ActionPill {
                                glyph: "Y"
                                label: (root.elysium.activePlaylist?.uri && root.elysium.spotifyState?.contexto === root.elysium.activePlaylist.uri && root.elysium.spotifyShuffle)
                                    ? qsTr("Aleatorio ON")
                                    : qsTr("Aleatorio")
                                onClicked: {
                                    const pl = root.elysium.activePlaylist;
                                    const sameCtx = pl?.uri && root.elysium.spotifyState?.contexto === pl.uri;
                                    if (sameCtx) {
                                        root.elysium.spotifyToggleShuffle();
                                    } else {
                                        root.elysium.sfx("confirm");
                                        root.elysium.playPlaylist(pl, true);
                                    }
                                }
                            }

                            ActionPill {
                                glyph: "B"
                                label: qsTr("Volver")
                                onClicked: {
                                    root.elysium.closePlaylistTracks();
                                    root.elysium.sfx("back");
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 22
                    color: Qt.rgba(1, 1, 1, 0.045)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.12)
                    clip: true

                    StyledText {
                        visible: root.elysium.playlistTracksLoading
                        anchors.centerIn: parent
                        text: qsTr("Cargando canciones…")
                        color: root.accent
                        font.pixelSize: 15
                    }

                    StyledText {
                        visible: !root.elysium.playlistTracksLoading && root.tracks.length === 0
                        anchors.centerIn: parent
                        text: root.elysium.playlistTracksError || qsTr("Sin canciones en esta playlist")
                        color: "#c6c2ce"
                        font.pixelSize: 15
                    }

                    ListView {
                        id: trackList

                        anchors.fill: parent
                        anchors.margins: 8
                        visible: !root.elysium.playlistTracksLoading && root.tracks.length > 0
                        clip: true
                        spacing: 2
                        model: root.tracks

                        delegate: Rectangle {
                            required property int index
                            required property var modelData

                            readonly property bool selected: root.trackIdx === index

                            width: trackList.width
                            height: 56
                            radius: 14
                            color: selected
                                ? Qt.rgba(245 / 255, 185 / 255, 99 / 255, 0.18)
                                : (trArea.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                            border.width: 1
                            border.color: selected ? Qt.rgba(245 / 255, 185 / 255, 99 / 255, 0.65) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 16
                                anchors.rightMargin: 16
                                spacing: 14

                                StyledText {
                                    Layout.preferredWidth: 28
                                    text: String(index + 1)
                                    color: selected ? root.accent : "#9e99a8"
                                    font.family: Tokens.font.mono.family
                                    font.pixelSize: 12
                                    horizontalAlignment: Text.AlignHCenter
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: modelData.cancion || modelData.nombre || modelData.titulo || qsTr("Pista")
                                        color: "#f7f5fa"
                                        font.pixelSize: 14
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: modelData.artista || ""
                                        color: "#c6c2ce"
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                    }
                                }

                                StyledText {
                                    text: modelData.duracion || (modelData.duracion_s ? root.fmtTime(modelData.duracion_s) : "")
                                    color: "#9e99a8"
                                    font.family: Tokens.font.mono.family
                                    font.pixelSize: 12
                                }
                            }

                            MouseArea {
                                id: trArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.trackIdx = index
                                onClicked: {
                                    root.trackIdx = index;
                                    if (modelData.uri) {
                                        root.elysium.sfx("confirm");
                                        root.elysium.playTrack(modelData.uri);
                                    }
                                }
                            }
                        }
                    }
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
            ? root.accent
            : (toggled
                ? Qt.rgba(245 / 255, 185 / 255, 99 / 255, 0.22)
                : (tbArea.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06)))
        border.width: primary ? 0 : 1
        border.color: toggled ? Qt.rgba(245 / 255, 185 / 255, 99 / 255, 0.65) : Qt.rgba(1, 1, 1, 0.14)
        scale: tbArea.pressed ? 0.92 : 1.0

        Behavior on scale {
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }

        MaterialIcon {
            anchors.centerIn: parent
            text: tb.iconName
            fill: tb.filled ? 1 : 0
            color: tb.primary ? "#0c0906" : (tb.toggled ? root.accent : "#f7f5fa")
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

    component ActionPill: Rectangle {
        id: ap

        property string glyph
        property string label
        property bool primary: false

        signal clicked()

        implicitWidth: apRow.implicitWidth + 28
        implicitHeight: 38
        radius: 19
        color: primary
            ? root.accent
            : (apArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
        border.width: primary ? 0 : 1
        border.color: Qt.rgba(1, 1, 1, 0.15)
        scale: apArea.pressed ? 0.95 : 1.0

        Behavior on scale {
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }

        Row {
            id: apRow
            anchors.centerIn: parent
            spacing: 8

            PadGlyph {
                anchors.verticalCenter: parent.verticalCenter
                letter: ap.glyph
                dark: ap.primary
                size: 21
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: ap.label
                color: ap.primary ? "#0c0906" : "#f7f5fa"
                font.pixelSize: 14
                font.weight: ap.primary ? Font.DemiBold : Font.Medium
            }
        }

        MouseArea {
            id: apArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ap.clicked()
        }
    }
}
