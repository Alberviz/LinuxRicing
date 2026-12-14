pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

// Hub de Spotify a pantalla completa: Playlists (con detalle de canciones) + Cola.
// Nivel 1 (Tabs): LB/RB cambian entre Playlists y Cola · ←/→ o ↑/↓ navegan · A abre/pone · X pone playlist · Y play/pause · B vuelve.
// Nivel 2 (Dentro de playlist): ↑/↓ navegan · LB/RB saltan de 8 en 8 · A reproduce canción · X añade a la cola · B vuelve a playlists.
Item {
    id: root

    required property var elysium
    readonly property bool shown: elysium.spotifyLibraryOpen
    readonly property color accent: Colours.palette.m3primary
    readonly property var playlists: elysium.playlists ?? []
    readonly property bool inPlaylist: elysium.activePlaylist !== null
    readonly property var tracks: elysium.playlistTracks ?? []

    // Tab 0 = Playlists, Tab 1 = Cola y Siguientes
    property int tabIndex: 0
    property int index: 0
    property int trackIndex: 0
    property int queueIndex: 0

    readonly property var queueItems: {
        const q = elysium.spotifyQueue ?? {};
        const out = [];
        if (q.actual && (q.actual.nombre || q.actual.uri))
            out.push({ "kind": "now", "badge": qsTr("AHORA"), "nombre": q.actual.nombre ?? "", "artista": q.actual.artista ?? "", "uri": q.actual.uri ?? "" });
        const cola = q.cola ?? [];
        for (let i = 0; i < cola.length; i++)
            out.push({ "kind": "queue", "badge": qsTr("EN COLA"), "nombre": cola[i].nombre ?? "", "artista": cola[i].artista ?? "", "uri": cola[i].uri ?? "" });
        const sig = q.siguientes ?? [];
        for (let i = 0; i < sig.length; i++)
            out.push({ "kind": "next", "badge": "", "nombre": sig[i].nombre ?? "", "artista": sig[i].artista ?? "", "uri": sig[i].uri ?? "" });
        return out;
    }

    function clampIndex(): void {
        if (playlists.length === 0)
            index = 0;
        else if (index >= playlists.length)
            index = playlists.length - 1;
        else if (index < 0)
            index = 0;
    }

    function clampTrackIndex(): void {
        if (tracks.length === 0)
            trackIndex = 0;
        else if (trackIndex >= tracks.length)
            trackIndex = tracks.length - 1;
        else if (trackIndex < 0)
            trackIndex = 0;
    }

    function clampQueueIndex(): void {
        if (queueItems.length === 0)
            queueIndex = 0;
        else if (queueIndex >= queueItems.length)
            queueIndex = queueItems.length - 1;
        else if (queueIndex < 0)
            queueIndex = 0;
    }

    onPlaylistsChanged: clampIndex()
    onTracksChanged: clampTrackIndex()
    onQueueItemsChanged: clampQueueIndex()
    onShownChanged: {
        if (shown) {
            clampIndex();
            clampTrackIndex();
            clampQueueIndex();
        }
    }

    function pad(b: string): void {
        const E = elysium;

        if (b === "home") {
            E.closePlaylistTracks();
            E.spotifyLibraryOpen = false;
            E.sfx("back");
            return;
        }

        // Dentro de una playlist: vista de canciones.
        if (inPlaylist) {
            if (b === "b") {
                E.closePlaylistTracks();
                E.sfx("back");
                return;
            }
            if (b === "y") {
                E.spotifyPlayPause();
                E.sfx(E.spotifyPlaying ? "toggle_off" : "toggle_on");
                return;
            }
            if (b === "up" || b === "down" || b === "lb" || b === "rb") {
                if (tracks.length === 0)
                    return;
                const step = (b === "up") ? -1 : (b === "down") ? 1 : (b === "lb") ? -8 : 8;
                const next = Math.max(0, Math.min(tracks.length - 1, trackIndex + step));
                if (next !== trackIndex) {
                    trackIndex = next;
                    E.sfx("move");
                }
                return;
            }
            if (b === "a" || b === "start") {
                if (E.playlistTracksLoading)
                    return;
                const tr = tracks[trackIndex];
                if (tr && tr.uri) {
                    E.sfx("select");
                    E.playTrack(tr.uri);
                } else if (E.playlistTracksError.length > 0) {
                    E.sfx("select");
                    E.openPlaylistTracks(E.activePlaylist);
                }
                return;
            }
            if (b === "x") {
                const tr = tracks[trackIndex];
                if (tr && tr.uri) {
                    E.sfx("select");
                    E.queueTrack(tr.uri, tr.nombre ?? "");
                }
                return;
            }
            return;
        }

        // Nivel 1: B cierra biblioteca, Y play/pause, LB/RB cambian pestaña.
        if (b === "b") {
            E.spotifyLibraryOpen = false;
            E.sfx("back");
            return;
        }
        if (b === "y") {
            if (E.hasTrack) {
                E.spotifyPlayPause();
                E.sfx(E.spotifyPlaying ? "toggle_off" : "toggle_on");
            }
            return;
        }
        if (b === "lb" || b === "rb") {
            const nextTab = b === "lb" ? 0 : 1;
            if (tabIndex !== nextTab) {
                tabIndex = nextTab;
                E.sfx("move");
                if (tabIndex === 1)
                    E.loadSpotifyQueue();
            }
            return;
        }

        // Pestaña 0: Playlists
        if (tabIndex === 0) {
            if (b === "left" || b === "right") {
                if (playlists.length === 0)
                    return;
                const next = Math.max(0, Math.min(playlists.length - 1, index + (b === "left" ? -1 : 1)));
                if (next !== index) {
                    index = next;
                    E.sfx("move");
                }
            } else if (b === "a" || b === "start") {
                if (E.playlistsLoading)
                    return;
                if (E.playlistsError.length > 0 || playlists.length === 0) {
                    E.sfx("select");
                    E.loadPlaylists(true);
                    return;
                }
                const pl = playlists[index];
                if (pl) {
                    trackIndex = 0;
                    E.sfx("select");
                    E.openPlaylistTracks(pl);
                }
            } else if (b === "x") {
                const pl = playlists[index];
                if (pl) {
                    E.sfx("select");
                    E.playPlaylist(pl);
                }
            }
            return;
        }

        // Pestaña 1: Cola y Siguientes
        if (tabIndex === 1) {
            if (b === "up" || b === "down") {
                if (queueItems.length === 0)
                    return;
                const next = Math.max(0, Math.min(queueItems.length - 1, queueIndex + (b === "up" ? -1 : 1)));
                if (next !== queueIndex) {
                    queueIndex = next;
                    E.sfx("move");
                }
            } else if (b === "a" || b === "start") {
                const item = queueItems[queueIndex];
                if (item && item.uri) {
                    E.sfx("select");
                    E.playTrack(item.uri);
                } else {
                    E.sfx("select");
                    E.loadSpotifyQueue();
                }
            } else if (b === "x") {
                E.sfx("select");
                E.loadSpotifyQueue();
            }
        }
    }

    function displayName(pl: var): string {
        const n = (pl?.nombre ?? "").trim();
        return n.length > 0 ? n : qsTr("Playlist sin título");
    }

    function glyphChar(pl: var): string {
        const n = (pl?.nombre ?? "").trim();
        if (!n)
            return "♪";
        return Array.from(n)[0].toUpperCase();
    }

    function fmtDuration(sec: var): string {
        const s = Math.max(0, Math.floor(sec ?? 0));
        const m = Math.floor(s / 60);
        const r = (s % 60).toString().padStart(2, "0");
        return `${m}:${r}`;
    }

    visible: opacity > 0.01
    opacity: shown ? 1 : 0

    Behavior on opacity {
        NumberAnimation {
            duration: PowerSaving.active ? 0 : 320
            easing.type: Easing.OutCubic
        }
    }

    // Velo oscuro.
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.01, 0.01, 0.03, 0.97)
    }

    // Halo del acento en la esquina superior izquierda.
    Rectangle {
        x: -220
        y: -220
        width: 680
        height: 680
        radius: 340
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.alpha(root.accent, 0.14)
            }
            GradientStop {
                position: 1
                color: "transparent"
            }
        }
    }

    // ---------- cabecera ----------
    Column {
        x: 96
        y: 56
        width: Math.min(parent.width * 0.56, 860)
        spacing: 6

        StyledText {
            text: root.inPlaylist ? qsTr("PLAYLIST") : qsTr("SPOTIFY")
            color: root.accent
            font.family: Tokens.font.label.small.family
            font.pointSize: 10
            font.weight: Font.DemiBold
            font.letterSpacing: 3.5
        }

        StyledText {
            width: parent.width
            text: root.inPlaylist ? root.displayName(root.elysium.activePlaylist) : (root.tabIndex === 0 ? qsTr("Biblioteca") : qsTr("Cola y siguientes"))
            color: Colours.palette.m3onSurface
            font.family: Tokens.font.title.large.family
            font.pointSize: 40
            font.weight: Font.Light
            elide: Text.ElideRight
        }

        StyledText {
            text: {
                if (root.inPlaylist) {
                    if (root.elysium.playlistTracksLoading)
                        return qsTr("Cargando canciones…");
                    if (root.elysium.playlistTracksError.length > 0)
                        return root.elysium.playlistTracksError;
                    return qsTr("%1 canciones · A reproducir · X añadir a la cola").arg(root.tracks.length);
                }
                if (root.tabIndex === 1) {
                    if (root.elysium.queueLoading)
                        return qsTr("Cargando cola de reproducción…");
                    if (root.elysium.queueError.length > 0)
                        return root.elysium.queueError;
                    return qsTr("%1 canciones en cola y siguientes").arg(root.queueItems.length);
                }
                return root.elysium.playlistsLoading
                    ? qsTr("Cargando tus playlists…")
                    : root.elysium.playlistsError.length > 0
                        ? root.elysium.playlistsError
                        : qsTr("%1 playlists en tu biblioteca · A abrir canciones · X poner playlist").arg(root.playlists.length);
            }
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.title.small
        }
    }

    // ---------- selector de pestañas + ahora suena (arriba a la derecha) ----------
    ColumnLayout {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: 96
        anchors.topMargin: 58
        spacing: 14

        RowLayout {
            Layout.alignment: Qt.AlignRight
            spacing: 10
            visible: !root.inPlaylist

            PadGlyph {
                letter: "LB"
            }

            Repeater {
                model: [qsTr("Playlists"), qsTr("En cola")]

                Rectangle {
                    required property string modelData
                    required property int index
                    readonly property bool sel: root.tabIndex === index

                    implicitHeight: 40
                    implicitWidth: tabTxt.implicitWidth + 32
                    radius: 20
                    color: sel ? Qt.alpha(root.accent, 0.22) : Qt.alpha(Colours.palette.m3onSurface, 0.06)
                    border.width: 1
                    border.color: sel ? root.accent : Qt.alpha(Colours.palette.m3onSurface, 0.12)

                    StyledText {
                        id: tabTxt

                        anchors.centerIn: parent
                        text: modelData
                        color: sel ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.label.large
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.tabIndex = index;
                            root.elysium.sfx("move");
                            if (index === 1)
                                root.elysium.loadSpotifyQueue();
                        }
                    }
                }
            }

            PadGlyph {
                letter: "RB"
            }
        }

        // Píldora compacta de lo que está sonando ahora.
        Rectangle {
            Layout.alignment: Qt.AlignRight
            visible: root.elysium.hasTrack
            implicitHeight: 46
            implicitWidth: Math.min(420, nowRow.implicitWidth + 28)
            radius: 23
            color: Qt.alpha(Colours.palette.m3surfaceContainer, 0.85)
            border.width: 1
            border.color: Qt.alpha(root.accent, 0.30)

            RowLayout {
                id: nowRow

                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 16
                spacing: 10

                MaterialIcon {
                    text: root.elysium.spotifyPlaying ? "graphic_eq" : "pause"
                    color: root.accent
                    fontStyle: Tokens.font.icon.builders.small.build()
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.elysium.trackArtist ? `${root.elysium.trackTitle} · ${root.elysium.trackArtist}` : root.elysium.trackTitle
                    color: Colours.palette.m3onSurface
                    font: Tokens.font.body.medium
                    elide: Text.ElideRight
                }
            }
        }
    }

    // ---------- estado: cargando playlists ----------
    Row {
        id: shimmerRow

        visible: !root.inPlaylist && root.tabIndex === 0 && root.elysium.playlistsLoading
        anchors.verticalCenter: parent.verticalCenter
        x: 96
        spacing: 28

        property real phase: 0

        NumberAnimation on phase {
            from: 0
            to: 1
            duration: 1300
            loops: Animation.Infinite
            running: root.shown && root.elysium.playlistsLoading
        }

        Repeater {
            model: 5

            Column {
                required property int index
                readonly property real wave: 0.5 + 0.5 * Math.sin((shimmerRow.phase * Math.PI * 2) - index * 0.7)

                spacing: 16

                Rectangle {
                    width: 220
                    height: 220
                    radius: 24
                    color: Qt.alpha(Colours.palette.m3onSurface, 0.04 + wave * 0.06)
                    border.width: 1
                    border.color: Qt.alpha(root.accent, 0.12 + wave * 0.18)
                }

                Rectangle {
                    width: 150
                    height: 16
                    radius: 8
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: Qt.alpha(Colours.palette.m3onSurface, 0.05 + wave * 0.05)
                }
            }
        }
    }

    // ---------- estado: error / Spotify cerrado ----------
    Rectangle {
        visible: !root.inPlaylist && root.tabIndex === 0 && !root.elysium.playlistsLoading && (root.elysium.playlistsError.length > 0 || root.playlists.length === 0)
        anchors.centerIn: parent
        width: 620
        height: errCol.implicitHeight + 72
        radius: 28
        color: Colours.palette.m3surfaceContainer
        border.width: 1
        border.color: Qt.alpha(root.accent, 0.38)

        ColumnLayout {
            id: errCol

            anchors.centerIn: parent
            width: parent.width - 72
            spacing: 14

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 60
                implicitHeight: 60
                radius: 30
                color: Qt.alpha(root.accent, 0.15)
                border.width: 1
                border.color: Qt.alpha(root.accent, 0.45)

                MaterialIcon {
                    anchors.centerIn: parent
                    text: root.elysium.playlistsNeedSpotify ? "library_music" : "error_outline"
                    color: root.accent
                    fill: 1
                    fontStyle: Tokens.font.icon.builders.medium.scale(1.6).build()
                }
            }

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.elysium.playlistsNeedSpotify ? qsTr("Spotify no está abierto") : qsTr("No se pudo cargar la biblioteca")
                color: Colours.palette.m3onSurface
                font: Tokens.font.title.large
                wrapMode: Text.WordWrap
            }

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.elysium.playlistsNeedSpotify
                    ? qsTr("Abre Spotify desde aquí para ver tus playlists y empezar a escuchar música.")
                    : (root.elysium.playlistsError || qsTr("No tienes playlists disponibles en tu biblioteca."))
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.large
                wrapMode: Text.WordWrap
            }

            Item {
                implicitHeight: 6
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 14

                Rectangle {
                    implicitHeight: 50
                    implicitWidth: openRow.implicitWidth + 36
                    radius: 25
                    color: root.accent

                    Row {
                        id: openRow

                        anchors.centerIn: parent
                        spacing: 10

                        PadGlyph {
                            anchors.verticalCenter: parent.verticalCenter
                            letter: "A"
                            tone: Colours.palette.m3onPrimary
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.elysium.playlistsNeedSpotify ? qsTr("Abrir Spotify") : qsTr("Reintentar")
                            color: Colours.palette.m3onPrimary
                            font: Tokens.font.title.small
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pad("a")
                    }
                }

                Rectangle {
                    implicitHeight: 50
                    implicitWidth: backRow.implicitWidth + 36
                    radius: 25
                    color: Qt.alpha(Colours.palette.m3onSurface, 0.08)

                    Row {
                        id: backRow

                        anchors.centerIn: parent
                        spacing: 10

                        PadGlyph {
                            anchors.verticalCenter: parent.verticalCenter
                            letter: "B"
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Volver")
                            color: Colours.palette.m3onSurface
                            font: Tokens.font.title.small
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pad("b")
                    }
                }
            }
        }
    }

    // ---------- fila horizontal de playlists ----------
    ListView {
        id: listView

        visible: !root.inPlaylist && root.tabIndex === 0 && !root.elysium.playlistsLoading && root.elysium.playlistsError.length === 0 && root.playlists.length > 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 24
        height: 390
        orientation: ListView.Horizontal
        spacing: 28
        leftMargin: 96
        rightMargin: 96
        clip: false
        interactive: true
        currentIndex: root.index
        preferredHighlightBegin: Math.max(96, width * 0.22)
        preferredHighlightEnd: Math.max(360, width * 0.45)
        highlightRangeMode: ListView.ApplyRange
        highlightMoveDuration: PowerSaving.active ? 0 : 340
        model: root.playlists

        delegate: Item {
            id: cardSlot

            required property var modelData
            required property int index
            readonly property bool sel: index === root.index
            readonly property string coverUrl: modelData.imagen ?? modelData.cover ?? modelData.art ?? ""
            readonly property bool launchingThis: root.elysium.launchingPlaylistUri === (modelData.uri ?? "")
            readonly property real tileSize: 224

            width: tileSize
            height: 360
            z: sel ? 2 : 0

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: cardSlot.sel ? 16 : 32
                spacing: cardSlot.sel ? 24 : 18

                Behavior on y {
                    NumberAnimation {
                        duration: PowerSaving.active ? 0 : 320
                        easing.type: Easing.OutCubic
                    }
                }

                Rectangle {
                    id: tile

                    width: cardSlot.tileSize
                    height: cardSlot.tileSize
                    radius: 24
                    scale: cardSlot.sel ? 1.14 : 0.88
                    opacity: cardSlot.sel ? 1.0 : 0.56
                    color: "#0b0d16"
                    border.width: cardSlot.sel ? 3 : 1
                    border.color: cardSlot.sel ? root.accent : Qt.alpha(Colours.palette.m3onSurface, 0.14)
                    clip: true

                    Behavior on scale {
                        NumberAnimation {
                            duration: PowerSaving.active ? 0 : 320
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.4
                        }
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: PowerSaving.active ? 0 : 240
                        }
                    }

                    StyledClippingRect {
                        anchors.fill: parent
                        anchors.margins: cardSlot.sel ? 3 : 1
                        radius: 22
                        visible: cover.status === Image.Ready

                        Image {
                            id: cover

                            anchors.fill: parent
                            source: cardSlot.coverUrl
                            sourceSize.width: 450
                            sourceSize.height: 450
                            fillMode: Image.PreserveAspectCrop
                            smooth: true
                            mipmap: true
                            asynchronous: true
                        }
                    }

                    Item {
                        anchors.fill: parent
                        visible: cover.status !== Image.Ready

                        Rectangle {
                            anchors.fill: parent
                            radius: 22
                            gradient: Gradient {
                                GradientStop {
                                    position: 0
                                    color: Qt.tint("#121526", Qt.alpha(root.accent, (cardSlot.index % 3 === 0) ? 0.36 : (cardSlot.index % 3 === 1) ? 0.24 : 0.48))
                                }
                                GradientStop {
                                    position: 1
                                    color: Qt.tint("#06070d", Qt.alpha(Colours.palette.m3tertiary, (cardSlot.index % 2 === 0) ? 0.16 : 0.08))
                                }
                            }
                        }

                        Rectangle {
                            x: -40
                            y: -40
                            width: 160
                            height: 160
                            radius: 80
                            gradient: Gradient {
                                GradientStop {
                                    position: 0
                                    color: Qt.alpha(root.accent, 0.28)
                                }
                                GradientStop {
                                    position: 1
                                    color: "transparent"
                                }
                            }
                        }

                        StyledText {
                            anchors.centerIn: parent
                            text: root.glyphChar(cardSlot.modelData)
                            color: Qt.alpha(Colours.palette.m3onSurface, cardSlot.sel ? 0.95 : 0.78)
                            font.family: Tokens.font.title.large.family
                            font.pointSize: 58
                            font.weight: Font.Light
                        }

                        MaterialIcon {
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            anchors.margins: 14
                            text: "queue_music"
                            color: Qt.alpha(root.accent, 0.75)
                            fontStyle: Tokens.font.icon.builders.medium.scale(1.1).build()
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 22
                        color: Qt.rgba(0, 0, 0, 0.55)
                        visible: cardSlot.launchingThis

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "play_circle"
                            color: root.accent
                            fill: 1
                            fontStyle: Tokens.font.icon.builders.medium.scale(2.4).build()
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (cardSlot.sel)
                                root.pad("a");
                            else {
                                root.index = cardSlot.index;
                                root.elysium.sfx("move");
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 3
                    radius: 2
                    width: cardSlot.sel ? tile.width * 0.55 : 0
                    color: root.accent

                    Behavior on width {
                        NumberAnimation {
                            duration: PowerSaving.active ? 0 : 320
                            easing.type: Easing.OutExpo
                        }
                    }
                }

                StyledText {
                    width: cardSlot.tileSize + 24
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: root.displayName(cardSlot.modelData)
                    color: cardSlot.sel ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                    font: cardSlot.sel ? Tokens.font.title.medium : Tokens.font.body.large
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                }
            }
        }
    }

    // ---------- vista 2: canciones dentro de una playlist ----------
    ListView {
        id: tracksView

        visible: root.inPlaylist && !root.elysium.playlistTracksLoading && root.tracks.length > 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: 96
        anchors.rightMargin: 96
        anchors.topMargin: 210
        anchors.bottomMargin: 130
        spacing: 8
        clip: true
        currentIndex: root.trackIndex
        highlightMoveDuration: PowerSaving.active ? 0 : 180
        preferredHighlightBegin: height * 0.25
        preferredHighlightEnd: height * 0.65
        highlightRangeMode: ListView.ApplyRange
        model: root.tracks

        delegate: Rectangle {
            id: trackRow

            required property var modelData
            required property int index
            readonly property bool sel: index === root.trackIndex
            readonly property bool isLaunching: root.elysium.launchingTrackUri === (modelData.uri ?? "")
            readonly property bool isCurrent: root.elysium.trackTitle.length > 0 && (modelData.nombre ?? "").toLowerCase() === root.elysium.trackTitle.toLowerCase()

            width: tracksView.width
            height: 62
            radius: 14
            color: sel ? Qt.alpha(root.accent, 0.16) : Qt.alpha(Colours.palette.m3onSurface, 0.035)
            border.width: 1
            border.color: sel ? root.accent : Qt.alpha(Colours.palette.m3onSurface, 0.06)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                spacing: 16

                Item {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 24

                    MaterialIcon {
                        anchors.centerIn: parent
                        visible: trackRow.isLaunching || trackRow.isCurrent
                        text: trackRow.isLaunching ? "hourglass_top" : "graphic_eq"
                        color: root.accent
                        fontStyle: Tokens.font.icon.builders.small.build()
                    }

                    StyledText {
                        anchors.centerIn: parent
                        visible: !trackRow.isLaunching && !trackRow.isCurrent
                        text: (trackRow.index + 1).toString()
                        color: trackRow.sel ? root.accent : Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.label.large
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    StyledText {
                        Layout.fillWidth: true
                        text: trackRow.modelData.nombre ?? ""
                        color: trackRow.isCurrent ? root.accent : Colours.palette.m3onSurface
                        font: trackRow.sel ? Tokens.font.title.small : Tokens.font.body.large
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: trackRow.modelData.artista ?? ""
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                    }
                }

                StyledText {
                    text: root.fmtDuration(trackRow.modelData.duracion_s)
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.medium
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (trackRow.sel)
                        root.pad("a");
                    else {
                        root.trackIndex = trackRow.index;
                        root.elysium.sfx("move");
                    }
                }
            }
        }
    }

    // ---------- pestaña 1: cola y siguientes ----------
    ListView {
        id: queueView

        visible: !root.inPlaylist && root.tabIndex === 1 && !root.elysium.queueLoading && root.queueItems.length > 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: 96
        anchors.rightMargin: 96
        anchors.topMargin: 210
        anchors.bottomMargin: 130
        spacing: 8
        clip: true
        currentIndex: root.queueIndex
        highlightMoveDuration: PowerSaving.active ? 0 : 180
        preferredHighlightBegin: height * 0.25
        preferredHighlightEnd: height * 0.65
        highlightRangeMode: ListView.ApplyRange
        model: root.queueItems

        delegate: Rectangle {
            id: qRow

            required property var modelData
            required property int index
            readonly property bool sel: index === root.queueIndex
            readonly property bool isNow: modelData.kind === "now"
            readonly property bool isQueued: modelData.kind === "queue"

            width: queueView.width
            height: 62
            radius: 14
            color: sel ? Qt.alpha(root.accent, 0.16) : isNow ? Qt.alpha(root.accent, 0.08) : Qt.alpha(Colours.palette.m3onSurface, 0.035)
            border.width: 1
            border.color: sel ? root.accent : isNow ? Qt.alpha(root.accent, 0.35) : Qt.alpha(Colours.palette.m3onSurface, 0.06)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                spacing: 16

                MaterialIcon {
                    text: qRow.isNow ? "graphic_eq" : qRow.isQueued ? "queue_music" : "music_note"
                    color: (qRow.isNow || qRow.isQueued) ? root.accent : Colours.palette.m3onSurfaceVariant
                    fontStyle: Tokens.font.icon.builders.small.build()
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    StyledText {
                        Layout.fillWidth: true
                        text: qRow.modelData.nombre ?? ""
                        color: qRow.isNow ? root.accent : Colours.palette.m3onSurface
                        font: qRow.sel ? Tokens.font.title.small : Tokens.font.body.large
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: qRow.modelData.artista ?? ""
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    visible: (qRow.modelData.badge ?? "").length > 0
                    implicitHeight: 26
                    implicitWidth: badgeTxt.implicitWidth + 18
                    radius: 13
                    color: Qt.alpha(root.accent, 0.18)

                    StyledText {
                        id: badgeTxt

                        anchors.centerIn: parent
                        text: qRow.modelData.badge ?? ""
                        color: root.accent
                        font.family: Tokens.font.label.small.family
                        font.pointSize: 8
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.4
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (qRow.sel)
                        root.pad("a");
                    else {
                        root.queueIndex = qRow.index;
                        root.elysium.sfx("move");
                    }
                }
            }
        }
    }

    // ---------- pistas de mando ----------
    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 56
        spacing: 26

        HintRow {
            letter: root.inPlaylist ? "↑↓" : (root.tabIndex === 0 ? "←→" : "↑↓")
            label: qsTr("Moverse")
        }

        HintRow {
            visible: root.inPlaylist
            letter: "LB/RB"
            label: qsTr("Saltar 8")
        }

        HintRow {
            letter: "A"
            label: {
                if (root.inPlaylist)
                    return qsTr("Reproducir");
                if (root.tabIndex === 1)
                    return qsTr("Poner canción");
                return root.elysium.playlistsNeedSpotify ? qsTr("Abrir Spotify") : qsTr("Ver canciones");
            }
        }

        HintRow {
            visible: root.inPlaylist || root.tabIndex === 0
            letter: "X"
            label: root.inPlaylist ? qsTr("A la cola") : qsTr("Poner playlist")
        }

        HintRow {
            visible: root.elysium.hasTrack
            letter: "Y"
            label: root.elysium.spotifyPlaying ? qsTr("Pausar") : qsTr("Reanudar")
        }

        HintRow {
            letter: "B"
            label: root.inPlaylist ? qsTr("Playlists") : qsTr("Volver")
        }
    }

    component HintRow: Row {
        property string letter
        property string label

        spacing: 10

        PadGlyph {
            anchors.verticalCenter: parent.verticalCenter
            letter: parent.letter
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.label
            color: Colours.palette.m3onSurface
            font: Tokens.font.label.large
        }
    }
}
