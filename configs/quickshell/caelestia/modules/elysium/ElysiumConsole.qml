pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.assistant

PanelWindow {
    id: win

    required property var elysium
    readonly property bool shown: elysium.consoleShown
    readonly property int world: elysium.activeWorld
    readonly property var games: elysium.games
    property int gameIdx: 0
    readonly property var currentGame: games[Math.min(Math.max(0, gameIdx), Math.max(0, games.length - 1))] ?? null
    readonly property bool currentGameRunning: elysium.playing && currentGame !== null && elysium.runningGame?.proc === currentGame.proc
    readonly property bool currentGameUpdating: elysium.updRunning && currentGame?.updates === "hookshot"
    property int sysIdx: 0
    property bool exitArm: false
    property string clockText: Qt.formatTime(new Date(), "HH:mm")

    readonly property color worldAccent: {
        if (world === 1) return "#f5b963";
        if (world === 2) return "#9ebaff";
        return currentGame?.accent ?? "#5ee09a";
    }

    readonly property bool batteryPresent: UPower.displayDevice?.isPresent ?? false
    readonly property int batteryPct: Math.round((UPower.displayDevice?.percentage ?? 0) * 100)
    readonly property bool lauraOn: currentGame ? elysium.lauraFor(currentGame) : false
    readonly property bool lauraServiceOn: LauraService.state === "on"

    screen: elysium.consoleScreen
    visible: elysium.active || rootItem.opacity > 0.01
    color: "transparent"
    WlrLayershell.namespace: "caelestia-elysium"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Timer {
        interval: 15000
        repeat: true
        triggeredOnStart: true
        running: win.shown
        onTriggered: win.clockText = Qt.formatTime(new Date(), "HH:mm")
    }

    Timer {
        id: exitArmTimer
        interval: 2500
        onTriggered: win.exitArm = false
    }

    function launchCurrentGame(): void {
        if (!currentGame) return;
        if (currentGameUpdating) {
            elysium.sfx("select");
            elysium.updView = true;
            return;
        }
        elysium.sfx("confirm");
        if (elysium.playing && elysium.runningGame?.proc === currentGame.proc) {
            elysium.summoned = false;
        } else {
            elysium.launch(currentGame);
        }
    }

    function selectGame(idx: int): void {
        const next = Math.max(0, Math.min(games.length - 1, idx));
        if (next === gameIdx) return;
        gameIdx = next;
        elysium.sfx("move");
        heroSwapAnim.restart();
    }

    function runSysModule(idx: int): void {
        if (idx === 0) {
            elysium.setPlayOnTv(!elysium.playOnTv);
            elysium.sfx("toggle_on");
        } else if (idx === 1) {
            elysium.openAudioMenu();
        } else if (idx === 2) {
            elysium.cycleCompanion();
            elysium.sfx("move");
        } else if (idx === 3) {
            if (lauraServiceOn) {
                LauraService.stop();
                elysium.lauraManuallyDisabled = true;
                elysium.sfx("toggle_off");
            } else {
                LauraService.start();
                elysium.lauraManuallyDisabled = false;
                elysium.sfx("toggle_on");
            }
        } else if (idx === 4) {
            elysium.setMusic(!elysium.musicOn);
        } else if (idx === 5) {
            elysium.setSound(!elysium.soundOn);
        } else if (idx === 6) {
            elysium.sfx("back");
            elysium.leave(true);
        } else if (idx === 7) {
            elysium.sfx("back");
            elysium.leave(false);
        }
    }

    function handlePad(b: string): void {
        if (elysium.updAsk) {
            if (b === "a" || b === "start") {
                elysium.updAsk = false;
                elysium.hookshotUpdate(elysium.hsSimulate);
            } else if (b === "b") {
                elysium.updAsk = false;
                elysium.sfx("back");
            }
            return;
        }
        if (elysium.updView) {
            if (b === "b" || (b === "a" && !elysium.updRunning)) {
                elysium.updView = false;
                elysium.sfx("back");
            } else if (b === "y" && elysium.updRunning) {
                elysium.hookshotCancel();
            }
            return;
        }
        if (elysium.audioMenuOpen) {
            audioMenu.pad(b);
            return;
        }
        if (elysium.gameInfoOpen) {
            gameInfo.handlePad(b);
            return;
        }

        // Home: si hay juego en marcha y la consola fue invocada, vuelve al juego.
        if (b === "home") {
            if (elysium.playing && elysium.summoned) {
                elysium.summoned = false;
                elysium.sfx("back");
            }
            return;
        }

        // Cuando estamos dentro de una playlist, LB/RB saltan de 8 en 8 pistas.
        if (world === 1 && spotifyLib.inPlaylist) {
            spotifyLib.handlePad(b);
            return;
        }

        if (b === "lb") {
            elysium.setActiveWorld(world - 1);
            return;
        }
        if (b === "rb") {
            elysium.setActiveWorld(world + 1);
            return;
        }

        if (world === 0) {
            if (b === "left") {
                selectGame(gameIdx - 1);
            } else if (b === "right") {
                selectGame(gameIdx + 1);
            } else if (b === "a" || b === "start") {
                launchCurrentGame();
            } else if (b === "y") {
                if (currentGame)
                    elysium.openGameInfo(currentGame);
            } else if (b === "x") {
                if (currentGameRunning) {
                    elysium.sfx("back");
                    elysium.closeGame();
                } else if (currentGame) {
                    const next = !elysium.lauraFor(currentGame);
                    elysium.setLauraFor(currentGame, next);
                    elysium.sfx(next ? "toggle_on" : "toggle_off");
                }
            } else if (b === "b") {
                if (elysium.playing && elysium.summoned) {
                    elysium.summoned = false;
                    elysium.sfx("back");
                } else if (exitArm) {
                    exitArm = false;
                    exitArmTimer.stop();
                    elysium.leave(false);
                } else {
                    exitArm = true;
                    exitArmTimer.restart();
                    elysium.sfx("back");
                }
            }
        } else if (world === 1) {
            spotifyLib.handlePad(b);
        } else if (world === 2) {
            if (b === "b") {
                elysium.setActiveWorld(0);
            } else if (b === "left") {
                if (sysIdx === 7) sysIdx = 6;
                else if (sysIdx < 6 && sysIdx % 3 > 0) sysIdx--;
                else return;
                elysium.sfx("move");
            } else if (b === "right") {
                if (sysIdx === 6) sysIdx = 7;
                else if (sysIdx < 6 && sysIdx % 3 < 2) sysIdx++;
                else return;
                elysium.sfx("move");
            } else if (b === "up") {
                if (sysIdx === 6) sysIdx = 3;
                else if (sysIdx === 7) sysIdx = 5;
                else if (sysIdx >= 3) sysIdx -= 3;
                else return;
                elysium.sfx("move");
            } else if (b === "down") {
                if (sysIdx < 3) sysIdx += 3;
                else if (sysIdx === 3 || sysIdx === 4) sysIdx = 6;
                else if (sysIdx === 5) sysIdx = 7;
                else return;
                elysium.sfx("move");
            } else if (b === "a" || b === "start") {
                runSysModule(sysIdx);
            }
        }
    }

    Connections {
        target: win.elysium

        function onPad(b: string): void {
            if (win.shown)
                win.handlePad(b);
        }
    }

    onShownChanged: {
        if (shown) {
            keyHandler.forceActiveFocus();
            exitArm = false;
            elysium.loadGameInfo(currentGame);
            updateNavPill();
        }
    }

    onWorldChanged: updateNavPill()

    function updateNavPill(): void {
        const targetBtn = world === 0 ? navGames : (world === 1 ? navMusic : navSys);
        navPill.x = targetBtn.x;
        navPill.width = targetBtn.width;
    }

    Item {
        id: rootItem

        anchors.fill: parent
        opacity: win.shown ? 1 : 0
        focus: true

        Behavior on opacity {
            NumberAnimation {
                duration: PowerSaving.active ? 0 : 280
                easing.type: Easing.OutCubic
            }
        }

        // Atajos de teclado equivalentes al mando.
        Item {
            id: keyHandler
            anchors.fill: parent
            focus: true

            Keys.onPressed: event => {
                if (event.isAutoRepeat) return;
                if (event.key === Qt.Key_Q) { win.handlePad("lb"); event.accepted = true; }
                else if (event.key === Qt.Key_E) { win.handlePad("rb"); event.accepted = true; }
                else if (event.key === Qt.Key_Left) { win.handlePad("left"); event.accepted = true; }
                else if (event.key === Qt.Key_Right) { win.handlePad("right"); event.accepted = true; }
                else if (event.key === Qt.Key_Up) { win.handlePad("up"); event.accepted = true; }
                else if (event.key === Qt.Key_Down) { win.handlePad("down"); event.accepted = true; }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { win.handlePad("a"); event.accepted = true; }
                else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace) { win.handlePad("b"); event.accepted = true; }
                else if (event.key === Qt.Key_X) { win.handlePad("x"); event.accepted = true; }
                else if (event.key === Qt.Key_Y) { win.handlePad("y"); event.accepted = true; }
                else if (event.key === Qt.Key_M) { win.elysium.toggleMusicHud(); event.accepted = true; }
            }
        }

        // --- Atmósfera dinámica (Canvas estático: se pinta solo al cambiar mundo o tamaño) ---
        Canvas {
            id: atmoCanvas

            anchors.fill: parent
            readonly property color accentColor: win.worldAccent
            readonly property real worldOffset: win.world * -0.03

            onAccentColorChanged: requestPaint()
            onWorldOffsetChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                const w = width;
                const h = height;
                if (w <= 0 || h <= 0) return;

                ctx.clearRect(0, 0, w, h);
                ctx.fillStyle = "#04050b";
                ctx.fillRect(0, 0, w, h);

                const c = accentColor;
                const r = Math.round(c.r * 255);
                const g = Math.round(c.g * 255);
                const b = Math.round(c.b * 255);

                function drawRadial(cx, cy, radius, a0) {
                    const grd = ctx.createRadialGradient(cx, cy, 0, cx, cy, radius);
                    grd.addColorStop(0, `rgba(${r},${g},${b},${a0})`);
                    grd.addColorStop(0.45, `rgba(${r},${g},${b},${a0 * 0.42})`);
                    grd.addColorStop(1, `rgba(${r},${g},${b},0)`);
                    ctx.fillStyle = grd;
                    ctx.fillRect(0, 0, w, h);
                }

                // 3 radiales suaves fieles a Horizonte Vivo v3
                drawRadial(w * 0.72, h * 0.28, w * 0.56, 0.26);
                drawRadial(w * 0.50, h * 0.96, w * 0.62, 0.20);
                drawRadial(w * 0.14, h * 0.18, w * 0.36, 0.10);

                // Planeta curvo inferior (círculo real de gran radio)
                const pr = w * 1.95;
                const px = w * 0.5 + w * worldOffset;
                const py = h * 0.82 + pr;

                // Resplandor atmosférico exterior sobre el limbo del planeta
                const rimGlow = ctx.createRadialGradient(px, py, pr - 6, px, py, pr + 95);
                rimGlow.addColorStop(0, `rgba(${r},${g},${b},0.34)`);
                rimGlow.addColorStop(0.35, `rgba(${r},${g},${b},0.14)`);
                rimGlow.addColorStop(1, `rgba(${r},${g},${b},0)`);
                ctx.fillStyle = rimGlow;
                ctx.beginPath();
                ctx.arc(px, py, pr + 95, Math.PI, 2 * Math.PI);
                ctx.fill();

                // Cuerpo del planeta
                const bodyGrad = ctx.createLinearGradient(0, h * 0.80, 0, h);
                bodyGrad.addColorStop(0, `rgba(${r},${g},${b},0.18)`);
                bodyGrad.addColorStop(0.45, "#05060c");
                bodyGrad.addColorStop(1, "#000000");
                ctx.fillStyle = bodyGrad;
                ctx.beginPath();
                ctx.arc(px, py, pr, 0, 2 * Math.PI);
                ctx.fill();

                // Línea especular fina del horizonte
                ctx.strokeStyle = "rgba(255,255,255,0.78)";
                ctx.lineWidth = 1.5;
                ctx.beginPath();
                ctx.arc(px, py, pr, Math.PI * 1.15, Math.PI * 1.85);
                ctx.stroke();
            }
        }

        // Campo de estrellas con parallax
        Item {
            id: starField
            width: parent.width * 1.4
            height: parent.height * 0.65
            x: -parent.width * (0.06 + win.world * 0.06)
            opacity: 0.72

            Behavior on x {
                NumberAnimation {
                    duration: PowerSaving.active ? 0 : 720
                    easing.type: Easing.OutCubic
                }
            }

            Repeater {
                model: [
                    [0.08, 0.18, 2.0, 0.72], [0.15, 0.42, 1.4, 0.48], [0.22, 0.14, 2.2, 0.80],
                    [0.29, 0.34, 1.6, 0.52], [0.36, 0.22, 1.8, 0.64], [0.43, 0.46, 1.3, 0.40],
                    [0.50, 0.12, 2.0, 0.60], [0.57, 0.38, 1.6, 0.62], [0.64, 0.20, 1.9, 0.70],
                    [0.71, 0.48, 1.4, 0.44], [0.78, 0.24, 2.1, 0.65], [0.85, 0.40, 1.6, 0.70],
                    [0.91, 0.16, 1.8, 0.56], [0.12, 0.62, 1.3, 0.42], [0.34, 0.68, 1.5, 0.50],
                    [0.62, 0.60, 1.4, 0.46], [0.82, 0.66, 1.7, 0.52]
                ]

                delegate: Rectangle {
                    required property var modelData
                    x: starField.width * modelData[0]
                    y: starField.height * modelData[1]
                    width: modelData[2]
                    height: modelData[2]
                    radius: width / 2
                    color: (modelData[0] > 0.2 && modelData[0] < 0.25) || (modelData[0] > 0.8 && modelData[0] < 0.88)
                        ? win.worldAccent
                        : "#ffffff"
                    opacity: modelData[3]
                }
            }
        }

        // --- Barra superior persistente ---
        Item {
            id: topbar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 28
            anchors.leftMargin: 56
            anchors.rightMargin: 56
            height: 46
            z: 50

            // Izquierda: marca ELYSIUM
            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 11

                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "stadia_controller"
                    fill: 1
                    color: win.worldAccent
                    fontStyle: Tokens.font.icon.size(16).build()
                    renderType: Text.CurveRendering

                    Behavior on color {
                        ColorAnimation { duration: 400 }
                    }
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "ELYSIUM"
                    color: "#f7f5fa"
                    font.family: Tokens.font.label.small.family
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    font.letterSpacing: 5.7
                }
            }

            // Centro: selector LB [ Juegos · Música · Sistema ] RB con píldora deslizante
            Rectangle {
                id: worldNav
                anchors.centerIn: parent
                implicitWidth: navRow.implicitWidth + 16
                implicitHeight: 44
                radius: 22
                color: Qt.rgba(1, 1, 1, 0.06)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.14)

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.22)
                }

                Item {
                    id: navRow
                    anchors.centerIn: parent
                    implicitWidth: navInner.implicitWidth
                    implicitHeight: 36

                    // Píldora deslizante
                    Rectangle {
                        id: navPill
                        y: 0
                        height: 36
                        radius: 18
                        color: Qt.rgba(win.worldAccent.r, win.worldAccent.g, win.worldAccent.b, 0.28)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.30)

                        Behavior on x {
                            NumberAnimation {
                                duration: PowerSaving.active ? 0 : 340
                                easing.type: Easing.OutCubic
                            }
                        }
                        Behavior on width {
                            NumberAnimation {
                                duration: PowerSaving.active ? 0 : 340
                                easing.type: Easing.OutCubic
                            }
                        }
                        Behavior on color {
                            ColorAnimation { duration: 360 }
                        }
                    }

                    Row {
                        id: navInner
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        PadGlyph {
                            anchors.verticalCenter: parent.verticalCenter
                            letter: "LB"
                            size: 22
                        }

                        Item { width: 6; height: 1 }

                        NavBtn {
                            id: navGames
                            label: qsTr("Juegos")
                            active: win.world === 0
                            onClicked: win.elysium.setActiveWorld(0)
                        }

                        NavBtn {
                            id: navMusic
                            label: qsTr("Música")
                            active: win.world === 1
                            onClicked: win.elysium.setActiveWorld(1)
                        }

                        NavBtn {
                            id: navSys
                            label: qsTr("Sistema")
                            active: win.world === 2
                            onClicked: win.elysium.setActiveWorld(2)
                        }

                        Item { width: 6; height: 1 }

                        PadGlyph {
                            anchors.verticalCenter: parent.verticalCenter
                            letter: "RB"
                            size: 22
                        }
                    }
                }

                Component.onCompleted: win.updateNavPill()
            }

            // Derecha: micro-beacon Spotify + audio + batería + reloj
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                Rectangle {
                    id: updateBeacon
                    visible: win.elysium.updRunning
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: updRow.implicitWidth + 24
                    implicitHeight: 34
                    radius: 17
                    clip: true
                    color: updArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)
                    border.width: 1
                    border.color: Qt.alpha(win.worldAccent, 0.45)

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * win.elysium.upd.pct
                        color: Qt.alpha(win.worldAccent, 0.16)

                        Behavior on width {
                            NumberAnimation { duration: 600; easing.type: Easing.OutCubic }
                        }
                    }

                    Row {
                        id: updRow
                        anchors.centerIn: parent
                        spacing: 8

                        MaterialIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: win.elysium.upd.stage === "download" ? "downloading" : win.elysium.upd.stage === "shaders" ? "deployed_code" : "memory"
                            color: win.worldAccent
                            fontStyle: Tokens.font.icon.size(14).build()
                            renderType: Text.CurveRendering
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Longshot · %1 %").arg(Math.round(win.elysium.upd.pct * 100))
                            color: "#f7f5fa"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            font.features: { "tnum": 1 }
                        }
                    }

                    MouseArea {
                        id: updArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.elysium.sfx("select");
                            win.elysium.updView = true;
                        }
                    }
                }

                Rectangle {
                    id: spotifyBeacon
                    visible: win.elysium.hasTrack
                    opacity: win.world === 1 ? 0 : 1
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: Math.min(260, beaconRow.implicitWidth + 24)
                    implicitHeight: 34
                    radius: 17
                    color: Qt.rgba(1, 1, 1, 0.06)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.14)

                    Behavior on opacity {
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }

                    Row {
                        id: beaconRow
                        anchors.centerIn: parent
                        spacing: 8

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2.5
                            height: 13

                            Repeater {
                                model: 3
                                delegate: Rectangle {
                                    required property int index
                                    width: 2.5
                                    height: 5
                                    anchors.bottom: parent.bottom
                                    radius: 1.5
                                    color: "#f5b963"

                                    SequentialAnimation on height {
                                        running: win.shown && win.world !== 1 && win.elysium.spotifyPlaying && !PowerSaving.active
                                        loops: Animation.Infinite
                                        NumberAnimation { to: 13; duration: 360 + index * 110; easing.type: Easing.InOutSine }
                                        NumberAnimation { to: 4; duration: 360 + index * 110; easing.type: Easing.InOutSine }
                                    }
                                }
                            }
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(180, implicitWidth)
                            text: [win.elysium.trackTitle, win.elysium.trackArtist].filter(Boolean).join(" · ")
                            color: "#f7f5fa"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        enabled: win.world !== 1
                        onClicked: win.elysium.setActiveWorld(1)
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    height: 34
                    radius: 17
                    color: Qt.rgba(1, 1, 1, 0.06)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.14)

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: win.elysium.currentAudioIcon
                        color: "#f7f5fa"
                        fontStyle: Tokens.font.icon.size(14).build()
                        renderType: Text.CurveRendering
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.elysium.openAudioMenu()
                    }
                }

                Row {
                    visible: win.batteryPresent
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    MaterialIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        text: win.batteryPct > 80 ? "battery_full" : (win.batteryPct > 40 ? "battery_4_bar" : "battery_2_bar")
                        color: "#c6c2ce"
                        fontStyle: Tokens.font.icon.size(14).build()
                        renderType: Text.CurveRendering
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: `${win.batteryPct}%`
                        color: "#c6c2ce"
                        font.pixelSize: 13
                    }
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.clockText
                    color: "#f7f5fa"
                    font.family: Tokens.font.label.small.family
                    font.pixelSize: 19
                }
            }
        }

        // --- Carrusel horizontal de 3 mundos ---
        Item {
            id: railViewport
            anchors.fill: parent
            clip: true
            z: 10

            Row {
                id: rail
                width: railViewport.width * 3
                height: railViewport.height
                x: -win.world * railViewport.width

                Behavior on x {
                    NumberAnimation {
                        duration: PowerSaving.active ? 0 : 520
                        easing.type: Easing.OutExpo
                    }
                }

                // ========== MUNDO 0: JUEGOS ==========
                Item {
                    width: railViewport.width
                    height: railViewport.height

                    // Arte difuminado gigante a la derecha
                    Item {
                        id: heroArt
                        x: parent.width * 0.48
                        y: parent.height * 0.10
                        width: parent.width * 0.46
                        height: parent.height * 0.46
                        opacity: 0.24

                        Image {
                            id: heroArtImg
                            anchors.fill: parent
                            source: win.currentGame?.logo ? `file://${win.currentGame.logo}` : ""
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                            asynchronous: true
                            visible: false
                        }

                        MultiEffect {
                            anchors.fill: heroArtImg
                            source: heroArtImg
                            visible: heroArtImg.status === Image.Ready
                            blurEnabled: true
                            blur: 0.42
                            blurMax: 32
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 56
                        anchors.rightMargin: 56
                        anchors.topMargin: 104
                        anchors.bottomMargin: 76
                        spacing: 12

                        // Zona superior: Hero del juego
                        ColumnLayout {
                            id: gameHero
                            Layout.fillWidth: true
                            Layout.maximumWidth: 700
                            Layout.topMargin: 18
                            spacing: 14

                            SequentialAnimation {
                                id: heroSwapAnim
                                NumberAnimation { target: gameHero; property: "opacity"; to: 0; duration: PowerSaving.active ? 0 : 90; easing.type: Easing.OutCubic }
                                NumberAnimation { target: gameHero; property: "opacity"; to: 1; duration: PowerSaving.active ? 0 : 200; easing.type: Easing.OutCubic }
                            }

                            Image {
                                Layout.preferredHeight: 124
                                Layout.preferredWidth: 380
                                source: win.currentGame?.logo ? `file://${win.currentGame.logo}` : ""
                                fillMode: Image.PreserveAspectFit
                                horizontalAlignment: Image.AlignLeft
                                smooth: true
                                mipmap: true
                                asynchronous: true
                                visible: status === Image.Ready
                            }

                            StyledText {
                                visible: !(win.currentGame?.logo)
                                text: win.currentGame?.shortName ?? win.currentGame?.name ?? ""
                                color: "#f7f5fa"
                                font.family: Tokens.font.display.large.family
                                font.pixelSize: 60
                                font.weight: Font.Medium
                            }

                            StyledText {
                                text: [win.currentGame?.subtitle, win.currentGame?.tag].filter(Boolean).join(" · ")
                                color: "#c6c2ce"
                                font.pixelSize: 18
                            }

                            // Línea de metadatos compacta
                            Row {
                                spacing: 20

                                MetaChip {
                                    iconName: "verified"
                                    filled: true
                                    text: win.elysium.gameInfoData.version || "v4.1.0"
                                }
                                MetaChip {
                                    iconName: "hard_drive"
                                    text: win.elysium.gameInfoData.totalSize || "27 GB"
                                }
                                MetaChip {
                                    iconName: win.lauraOn ? "graphic_eq" : "voice_over_off"
                                    text: win.lauraOn ? qsTr("Laura activa") : qsTr("Laura apagada")
                                }
                            }

                            // 3 acciones
                            Row {
                                Layout.topMargin: 6
                                spacing: 12

                                // A Jugar
                                Rectangle {
                                    implicitWidth: playBtnRow.implicitWidth + 38
                                    implicitHeight: 46
                                    radius: 23
                                    color: win.worldAccent
                                    scale: playBtnArea.pressed ? 0.96 : 1.0

                                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                                    Row {
                                        id: playBtnRow
                                        anchors.centerIn: parent
                                        spacing: 10

                                        PadGlyph {
                                            anchors.verticalCenter: parent.verticalCenter
                                            letter: "A"
                                            dark: true
                                            size: 24
                                        }

                                        StyledText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: win.currentGameUpdating
                                                ? qsTr("Ver actualización · %1 %").arg(Math.round(win.elysium.upd.pct * 100))
                                                : win.elysium.playing && win.elysium.runningGame?.proc === win.currentGame?.proc
                                                ? qsTr("Volver al juego")
                                                : qsTr("Jugar")
                                            color: "#070a08"
                                            font.pixelSize: 15
                                            font.weight: Font.DemiBold
                                        }
                                    }

                                    MouseArea {
                                        id: playBtnArea
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.launchCurrentGame()
                                    }
                                }

                                // Y Más información
                                GlassBtn {
                                    glyph: "Y"
                                    label: qsTr("Más información")
                                    onClicked: if (win.currentGame) win.elysium.openGameInfo(win.currentGame)
                                }

                                // X Cerrar juego (si está abierto) o Encender/Apagar Laura
                                GlassBtn {
                                    glyph: "X"
                                    danger: win.currentGameRunning
                                    label: win.currentGameRunning
                                        ? qsTr("Cerrar juego")
                                        : (win.lauraOn ? qsTr("Apagar Laura") : qsTr("Encender Laura"))
                                    onClicked: {
                                        if (win.currentGameRunning) {
                                            win.elysium.sfx("back");
                                            win.elysium.closeGame();
                                        } else if (win.currentGame) {
                                            const next = !win.elysium.lauraFor(win.currentGame);
                                            win.elysium.setLauraFor(win.currentGame, next);
                                            win.elysium.sfx(next ? "toggle_on" : "toggle_off");
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // Zona inferior: Biblioteca / Carrusel sin saltos de layout
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            StyledText {
                                text: qsTr("BIBLIOTECA · %1 %2").arg(win.games.length).arg(win.games.length === 1 ? "TÍTULO" : "TÍTULOS")
                                color: "#c6c2ce"
                                font.family: Tokens.font.label.small.family
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                font.letterSpacing: 0.9
                            }

                            ListView {
                                id: shelf
                                Layout.fillWidth: true
                                Layout.preferredHeight: 204
                                orientation: ListView.Horizontal
                                spacing: 28
                                clip: false
                                model: win.games
                                leftMargin: 8
                                rightMargin: 8

                                delegate: Item {
                                    required property int index
                                    required property var modelData

                                    readonly property bool selected: index === win.gameIdx
                                    width: 248
                                    height: 184

                                    Rectangle {
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 12
                                        width: 248
                                        height: 148
                                        radius: 20
                                        clip: true
                                        opacity: selected ? 1.0 : (cardArea.containsMouse ? 0.88 : 0.56)
                                        scale: selected ? 1.08 : (cardArea.containsMouse ? 1.02 : 1.0)
                                        y: selected ? 4 : (cardArea.containsMouse ? 16 : 20)
                                        transformOrigin: Item.Bottom
                                        border.width: 1.5
                                        border.color: selected ? (modelData.accent ?? "#5ee09a") : Qt.rgba(1, 1, 1, 0.12)
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: modelData.tint ?? "#0c2218" }
                                            GradientStop { position: 0.58; color: "#07100c" }
                                            GradientStop { position: 1.0; color: modelData.tintEnd ?? "#210a0f" }
                                        }

                                        Behavior on opacity { NumberAnimation { duration: PowerSaving.active ? 0 : 240; easing.type: Easing.OutCubic } }
                                        Behavior on scale { NumberAnimation { duration: PowerSaving.active ? 0 : 340; easing.type: Easing.OutCubic } }
                                        Behavior on y { NumberAnimation { duration: PowerSaving.active ? 0 : 340; easing.type: Easing.OutCubic } }
                                        Behavior on border.color { ColorAnimation { duration: 220 } }

                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.leftMargin: 16
                                            anchors.rightMargin: 16
                                            height: 1
                                            color: Qt.rgba(1, 1, 1, selected ? 0.34 : 0.20)
                                        }

                                        Image {
                                            anchors.fill: parent
                                            anchors.leftMargin: 20
                                            anchors.rightMargin: 20
                                            anchors.topMargin: 14
                                            anchors.bottomMargin: 14
                                            source: modelData.logo ? `file://${modelData.logo}` : ""
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            mipmap: true
                                            asynchronous: true
                                            visible: status === Image.Ready
                                        }

                                        ColumnLayout {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            anchors.margins: 16
                                            visible: !modelData.logo
                                            spacing: 2

                                            StyledText {
                                                text: modelData.shortName ?? modelData.name ?? ""
                                                color: "#ffffff"
                                                font.pixelSize: 18
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }
                                            StyledText {
                                                text: modelData.tag ?? ""
                                                color: "#c6c2ce"
                                                font.pixelSize: 12
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: cardArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (win.gameIdx === index)
                                                    win.launchCurrentGame();
                                                else
                                                    win.selectGame(index);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ========== MUNDO 1: MÚSICA (SPOTIFY) ==========
                Item {
                    width: railViewport.width
                    height: railViewport.height

                    SpotifyLibrary {
                        id: spotifyLib
                        anchors.fill: parent
                        anchors.leftMargin: 56
                        anchors.rightMargin: 56
                        anchors.topMargin: 100
                        anchors.bottomMargin: 0
                        elysium: win.elysium
                    }
                }

                // ========== MUNDO 2: SISTEMA (CABINA TÁCTICA) ==========
                Item {
                    width: railViewport.width
                    height: railViewport.height

                    ColumnLayout {
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 112, 1140)
                        spacing: 22

                        StyledText {
                            text: qsTr("Sistema y consola")
                            color: "#f7f5fa"
                            font.family: Tokens.font.display.small.family
                            font.pixelSize: 40
                            font.weight: Font.Normal
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 3
                            columnSpacing: 16
                            rowSpacing: 16

                            SysModule {
                                modIdx: 0
                                iconName: win.elysium.playOnTv ? "tv" : "laptop"
                                title: qsTr("Pantalla de juego")
                                value: win.elysium.playOnTv
                                    ? (win.elysium.hdmiTvScreen ? qsTr("Tele %1").arg(win.elysium.hdmiTvScreen.name) : qsTr("Tele"))
                                    : qsTr("Portátil")
                                on: win.elysium.playOnTv
                            }

                            SysModule {
                                modIdx: 1
                                iconName: win.elysium.currentAudioIcon
                                title: qsTr("Salida de audio")
                                value: qsTr("%1 · cambiar").arg(win.elysium.currentAudioLabel)
                                on: true
                            }

                            SysModule {
                                modIdx: 2
                                iconName: "monitoring"
                                title: qsTr("Modo portátil")
                                value: win.elysium.companionMode === "apoyo"
                                    ? qsTr("Apoyo")
                                    : (win.elysium.companionMode === "escritorio" ? qsTr("Escritorio") : qsTr("Apagada"))
                                on: win.elysium.companionMode === "apoyo"
                            }

                            SysModule {
                                modIdx: 3
                                iconName: win.lauraServiceOn ? "graphic_eq" : "voice_over_off"
                                title: qsTr("Laura IA")
                                value: win.lauraServiceOn ? qsTr("Activa") : qsTr("Apagada · VRAM libre")
                                on: win.lauraServiceOn
                            }

                            SysModule {
                                modIdx: 4
                                iconName: "music_note"
                                title: qsTr("Ambiente Elysium")
                                value: win.elysium.musicOn ? qsTr("Sonando") : qsTr("Silencio")
                                on: win.elysium.musicOn
                            }

                            SysModule {
                                modIdx: 5
                                iconName: win.elysium.soundOn ? "volume_up" : "volume_off"
                                title: qsTr("Sonidos de interfaz")
                                value: win.elysium.soundOn ? qsTr("Activos") : qsTr("Silenciados")
                                on: win.elysium.soundOn
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            spacing: 16

                            SysWideCard {
                                modIdx: 6
                                iconName: "desktop_windows"
                                title: qsTr("Ir al escritorio (modo juego)")
                                desc: qsTr("Cierra la consola y deja rendimiento alto para jugar")
                            }

                            SysWideCard {
                                modIdx: 7
                                iconName: "power_settings_new"
                                title: qsTr("Salir de Elysium")
                                desc: qsTr("Restaurar sistema completo")
                                danger: true
                            }
                        }
                    }
                }
            }
        }

        // --- Barra inferior única de pistas ---
        Item {
            id: footer
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottomMargin: 24
            anchors.leftMargin: 56
            anchors.rightMargin: 56
            height: 28
            z: 60

            StyledText {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: win.exitArm ? qsTr("Pulsa B otra vez para salir de Elysium") : ""
                color: "#ff9ca6"
                font.pixelSize: 13
                font.weight: Font.Medium
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 22

                FooterHint {
                    visible: win.elysium.gameInfoOpen
                    letter: "↑↓"
                    label: qsTr("Elegir fila")
                }
                FooterHint {
                    visible: win.elysium.gameInfoOpen
                    letter: "A"
                    label: qsTr("Ejecutar")
                }
                FooterHint {
                    visible: win.elysium.gameInfoOpen
                    letter: "B"
                    label: qsTr("Volver")
                }

                // Mundo 0: Juegos
                FooterHint {
                    visible: !win.elysium.gameInfoOpen && !win.elysium.audioMenuOpen && win.world === 0
                    letter: "<>"
                    label: qsTr("Navegar")
                }
                FooterHint {
                    visible: !win.elysium.gameInfoOpen && !win.elysium.audioMenuOpen && win.world === 0
                    letter: "A"
                    label: win.currentGameUpdating ? qsTr("Ver actualización") : qsTr("Jugar")
                }
                FooterHint {
                    visible: !win.elysium.gameInfoOpen && !win.elysium.audioMenuOpen && win.world === 0
                    letter: "Y"
                    label: qsTr("Info")
                }
                FooterHint {
                    visible: !win.elysium.gameInfoOpen && !win.elysium.audioMenuOpen && win.world === 0
                    letter: "X"
                    label: win.currentGameRunning ? qsTr("Cerrar") : qsTr("Laura")
                }

                // Mundo 1: Música
                FooterHint {
                    visible: !win.elysium.gameInfoOpen && !win.elysium.audioMenuOpen && win.world === 1 && !spotifyLib.inPlaylist && spotifyLib.zone === "player"
                    letter: "A"
                    label: win.elysium.spotifyPlaying ? qsTr("Pausa") : qsTr("Play")
                }
                FooterHint {
                    visible: !win.elysium.gameInfoOpen && !win.elysium.audioMenuOpen && win.world === 1 && !spotifyLib.inPlaylist && spotifyLib.zone === "player"
                    letter: "X"
                    label: qsTr("Aleatorio")
                }
                FooterHint {
                    visible: !win.elysium.gameInfoOpen && !win.elysium.audioMenuOpen && win.world === 1 && !spotifyLib.inPlaylist && spotifyLib.zone === "playlists"
                    letter: "A"
                    label: qsTr("Abrir")
                }
                FooterHint {
                    visible: !win.elysium.gameInfoOpen && !win.elysium.audioMenuOpen && win.world === 1 && (spotifyLib.inPlaylist || spotifyLib.zone === "playlists")
                    letter: "X"
                    label: qsTr("Desde inicio")
                }
                FooterHint {
                    visible: !win.elysium.gameInfoOpen && !win.elysium.audioMenuOpen && win.world === 1 && (spotifyLib.inPlaylist || spotifyLib.zone === "playlists")
                    letter: "Y"
                    label: qsTr("Aleatorio")
                }
                FooterHint {
                    visible: !win.elysium.gameInfoOpen && !win.elysium.audioMenuOpen && win.world === 1 && spotifyLib.inPlaylist
                    letter: "LB/RB"
                    label: qsTr("Saltar 8")
                }
                FooterHint {
                    visible: !win.elysium.gameInfoOpen && !win.elysium.audioMenuOpen && win.world === 1 && spotifyLib.inPlaylist
                    letter: "B"
                    label: qsTr("Volver")
                }

                // Mundo 2: Sistema
                FooterHint {
                    visible: !win.elysium.gameInfoOpen && !win.elysium.audioMenuOpen && win.world === 2
                    letter: "<>"
                    label: qsTr("Mover")
                }
                FooterHint {
                    visible: !win.elysium.gameInfoOpen && !win.elysium.audioMenuOpen && win.world === 2
                    letter: "A"
                    label: qsTr("Cambiar")
                }
                FooterHint {
                    visible: !win.elysium.gameInfoOpen && !win.elysium.audioMenuOpen && win.world === 2
                    letter: "B"
                    label: qsTr("Juegos")
                }

                // AudioOutputMenu
                FooterHint {
                    visible: win.elysium.audioMenuOpen
                    letter: "↑↓"
                    label: qsTr("Elegir")
                }
                FooterHint {
                    visible: win.elysium.audioMenuOpen
                    letter: "A"
                    label: qsTr("Usar")
                }
                FooterHint {
                    visible: win.elysium.audioMenuOpen
                    letter: "X"
                    label: qsTr("Actualizar")
                }
                FooterHint {
                    visible: win.elysium.audioMenuOpen
                    letter: "B"
                    label: qsTr("Cerrar")
                }
            }
        }

        // --- Overlays ---
        GameInfoView {
            id: gameInfo
            anchors.fill: parent
            z: 55
            visible: win.elysium.gameInfoOpen
            elysium: win.elysium
            game: win.currentGame
            onCloseRequested: win.elysium.closeGameInfo()
            onPlayRequested: {
                win.elysium.closeGameInfo();
                win.launchCurrentGame();
            }
        }

        AudioOutputMenu {
            id: audioMenu
            anchors.fill: parent
            z: 70
            visible: win.elysium.audioMenuOpen
            elysium: win.elysium
        }

        UpdateDialog {
            anchors.fill: parent
            z: 80
            visible: win.elysium.updAsk
            elysium: win.elysium
        }

        UpdateView {
            anchors.fill: parent
            z: 85
            visible: win.elysium.updView
            elysium: win.elysium
        }
    }

    // --- Componentes locales ---
    component NavBtn: Rectangle {
        id: nb
        property string label
        property bool active: false
        signal clicked()

        implicitWidth: nbTxt.implicitWidth + 44
        height: 36
        radius: 18
        color: "transparent"

        StyledText {
            id: nbTxt
            anchors.centerIn: parent
            text: nb.label
            color: nb.active ? "#ffffff" : "#c6c2ce"
            font.family: Tokens.font.label.small.family
            font.pixelSize: 14
            font.weight: Font.Medium

            Behavior on color { ColorAnimation { duration: 200 } }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: nb.clicked()
        }
    }

    component GlassBtn: Rectangle {
        id: gb
        property string glyph
        property string label
        property bool danger: false
        signal clicked()

        implicitWidth: gbRow.implicitWidth + 32
        implicitHeight: 46
        radius: 23
        color: danger
            ? (gbArea.containsMouse ? Qt.rgba(255 / 255, 140 / 255, 152 / 255, 0.24) : Qt.rgba(255 / 255, 140 / 255, 152 / 255, 0.14))
            : (gbArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
        border.width: 1
        border.color: danger ? Qt.rgba(255 / 255, 140 / 255, 152 / 255, 0.55) : Qt.rgba(1, 1, 1, 0.14)
        scale: gbArea.pressed ? 0.96 : 1.0

        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        Row {
            id: gbRow
            anchors.centerIn: parent
            spacing: 10

            PadGlyph {
                anchors.verticalCenter: parent.verticalCenter
                letter: gb.glyph
                size: 24
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: gb.label
                color: gb.danger ? "#ffb3bc" : "#f7f5fa"
                font.pixelSize: 14
                font.weight: Font.Medium
            }
        }

        MouseArea {
            id: gbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: gb.clicked()
        }
    }

    component MetaChip: Row {
        property string iconName
        property bool filled: false
        property string text
        spacing: 6

        MaterialIcon {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.iconName
            fill: parent.filled ? 1 : 0
            color: win.worldAccent
            fontStyle: Tokens.font.icon.size(13).build()
            renderType: Text.CurveRendering
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.text
            color: "#c6c2ce"
            font.pixelSize: 14
            font.weight: Font.Medium
        }
    }

    component SysModule: Rectangle {
        id: sm
        property int modIdx
        property string iconName
        property string title
        property string value
        property bool on: false
        readonly property bool selected: win.sysIdx === modIdx

        Layout.fillWidth: true
        Layout.preferredHeight: 142
        radius: 22
        color: Qt.rgba(1, 1, 1, selected ? 0.08 : 0.045)
        border.width: 1.5
        border.color: selected ? win.worldAccent : Qt.rgba(1, 1, 1, 0.14)
        scale: selected ? 1.02 : 1.0

        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 200 } }
        Behavior on color { ColorAnimation { duration: 200 } }

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 22
            anchors.rightMargin: 22
            height: 1
            color: Qt.rgba(1, 1, 1, 0.20)
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 22

            RowLayout {
                Layout.fillWidth: true

                MaterialIcon {
                    text: sm.iconName
                    fill: sm.on ? 1 : 0
                    color: (sm.on || sm.selected) ? win.worldAccent : "#c6c2ce"
                    fontStyle: Tokens.font.icon.size(21).build()
                    renderType: Text.CurveRendering
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    width: 9
                    height: 9
                    radius: 4.5
                    color: sm.on ? win.worldAccent : Qt.rgba(1, 1, 1, 0.22)
                }
            }

            Item { Layout.fillHeight: true }

            StyledText {
                Layout.fillWidth: true
                text: sm.title
                color: "#f7f5fa"
                font.pixelSize: 19
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                text: sm.value
                color: "#c6c2ce"
                font.pixelSize: 13
                elide: Text.ElideRight
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: win.sysIdx = sm.modIdx
            onClicked: {
                win.sysIdx = sm.modIdx;
                win.runSysModule(sm.modIdx);
            }
        }
    }

    component SysWideCard: Rectangle {
        id: sw
        property int modIdx
        property string iconName
        property string title
        property string desc
        property bool danger: false
        readonly property bool selected: win.sysIdx === modIdx

        Layout.fillWidth: true
        Layout.preferredHeight: 78
        radius: 20
        color: Qt.rgba(1, 1, 1, selected ? 0.08 : 0.045)
        border.width: 1.5
        border.color: selected ? (danger ? "#ff8c98" : win.worldAccent) : Qt.rgba(1, 1, 1, 0.14)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 22
            anchors.rightMargin: 22
            spacing: 16

            MaterialIcon {
                text: sw.iconName
                color: sw.danger ? "#ff8c98" : "#c6c2ce"
                fontStyle: Tokens.font.icon.size(18).build()
                renderType: Text.CurveRendering
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    text: sw.title
                    color: "#f7f5fa"
                    font.pixelSize: 16
                    font.weight: Font.Medium
                }
                StyledText {
                    text: sw.desc
                    color: "#c6c2ce"
                    font.pixelSize: 12
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: win.sysIdx = sw.modIdx
            onClicked: {
                win.sysIdx = sw.modIdx;
                win.runSysModule(sw.modIdx);
            }
        }
    }

    component FooterHint: Row {
        property string letter
        property string label
        spacing: 8

        PadGlyph {
            anchors.verticalCenter: parent.verticalCenter
            letter: parent.letter
            size: 22
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.label
            color: "#f7f5fa"
            font.pixelSize: 13
            font.weight: Font.Medium
        }
    }
}
