pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.UPower
import Caelestia
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.assistant
import QtMultimedia

// Elysium — el modo consola. Al conectar un mando sale un aviso arriba a la
// derecha; si no tocas nada en 6 s entra en Elysium (sistema a pantalla
// completa para mando). También ofrece quedarse solo en el modo juego normal.
Scope {
    id: root

    // Clase de ventana que Elysium IMPONE al juego (HOS_WM_CLASS). Así no depende del
    // app-id que cada versión de Hookshot lleve de fábrica (cambió de pixl27 a NotRexed).
    readonly property string hookshotClass: "elysium.hookshot"

    // Biblioteca. `proc` es lo que se busca con pgrep para saber si sigue abierto.
    readonly property var games: [
        {
            "name": "The Legend of Zelda",
            "shortName": "Ocarina of Time",
            "subtitle": "Ocarina of Time · Longshot",
            "tag": "Recompilación nativa N64",
            "icon": `${Quickshell.env("HOME")}/Games/Longshot/longshot.png`,
            "logo": `${Quickshell.env("HOME")}/Games/Longshot/elysium/oot-logo-light.png`,
            "installPath": `${Quickshell.env("HOME")}/Games/Longshot`,
            "logPath": `${Quickshell.env("HOME")}/Games/Longshot/diagnostics/logs/longshot_log.txt`,
            "updates": "hookshot",
            "exec": `env HOS_WM_CLASS=${hookshotClass} LONGSHOT_SKIP_UPDATE_CHECK=1 prime-run ${Quickshell.env("HOME")}/Games/Longshot/longshot`,
            "proc": "Games/Longshot/longshot",
            "wmClass": hookshotClass,
            "accent": "#5ee09a",
            "accentRgb": "94, 224, 154",
            "tint": "#0c2218",
            "tintEnd": "#210a0f"
        }
    ]

    // --- navegación de mundos (Horizonte Vivo) ---
    property int activeWorld: 0       // 0: Juegos, 1: Música, 2: Sistema
    property bool gameInfoOpen: false
    property var gameInfoData: ({
        "version": "—",
        "source": "",
        "totalSize": "—",
        "romfsSize": "—",
        "binSize": "—",
        "cacheSize": "—",
        "romfsFrac": 0.92,
        "binFrac": 0.05,
        "cacheFrac": 0.03,
        "lastRun": "—",
        "logSummary": "Sin datos aún",
        "logLines": [],
        "logErrorCount": 0,
        "logWarnCount": 0,
        "loading": false
    })

    // --- estado ---
    property bool prompt: false
    property string padName: ""
    property int countdown: 6
    property bool active: false       // Elysium encendido
    property bool playing: false      // hay un juego lanzado (la consola se aparta)
    property bool summoned: false     // botón Home durante el juego: la consola vuelve encima
    property var runningGame: null

    property bool ownGameMode: false
    property bool ownDnd: false
    property int prevProfile: PowerProfile.Balanced

    // Mientras el juego abre, Elysium sigue en pantalla (carga) hasta que la ventana
    // está en su sitio: así la tele nunca enseña el escritorio.
    property bool gameReady: true
    readonly property bool consoleShown: active && (!playing || summoned || !gameReady)

    // --- tele ---
    // La tele es cualquier salida HDMI externa (sin Tablet ni CAST-) o CAST-1 si va por Wi-Fi.
    readonly property var hdmiTvScreen: Quickshell.screens.find(s => !s.name.startsWith("eDP") && !s.name.startsWith("Tablet") && !s.name.startsWith("CAST-")) ?? null
    readonly property var castTvScreen: Quickshell.screens.find(s => s.name.startsWith("CAST-")) ?? null
    readonly property var tvScreen: hdmiTvScreen ?? castTvScreen
    readonly property bool canPlayOnTv: hdmiTvScreen !== null || Tele.chromecastOnline
    readonly property bool tvIsWifi: hdmiTvScreen === null && castTvScreen !== null
    readonly property var laptopScreen: Quickshell.screens.find(s => s.name.startsWith("eDP")) ?? null
    property bool wifiTvRequested: false
    onTvScreenChanged: {
        if (active && wifiTvRequested && tvScreen && !onTv) {
            wifiTvRequested = false;
            tvSetup();
        }
    }
    property bool onTv: false
    // Qué hace el portátil mientras se juega en la tele: apoyo | escritorio | apagada
    property string companionMode: "apoyo"
    property date enteredAt: new Date()
    property bool audioMenuOpen: false
    property var audioSinks: []
    property string currentSink: ""
    readonly property var currentSinkInfo: audioSinks.find(s => s.name === currentSink) ?? null
    readonly property string currentAudioLabel: currentSinkInfo?.shortLabel ?? qsTr("Audio")
    readonly property string currentAudioIcon: currentSinkInfo?.icon ?? "volume_up"
    readonly property var consoleScreen: onTv ? tvScreen : (Quickshell.screens.find(s => Hypr.monitorFor(s) === Hypr.focusedMonitor) ?? Quickshell.screens[0])

    function setCompanion(mode: string): void {
        if (mode === companionMode)
            return;
        if (companionMode === "apagada")
            Quickshell.execDetached(["brightnessctl", "-r"]);
        if (mode === "apagada")
            Quickshell.execDetached(["brightnessctl", "-s", "set", "0"]);
        companionMode = mode;
    }

    function cycleCompanion(): void {
        setCompanion({ "apoyo": "escritorio", "escritorio": "apagada", "apagada": "apoyo" }[companionMode]);
    }

    // Reglas de Hyprland mientras se juega en la tele: el workspace «gaming» vive en
    // el HDMI y las ventanas de los juegos de Elysium van a él.
    function tvRules(on: bool): void {
        const off = "for _, r in ipairs({ _G.elyWs, _G.elyWin }) do if r then r:set_enabled(false) end end";
        if (!on || !tvScreen) {
            Quickshell.execDetached(["hyprctl", "eval", off]);
            return;
        }
        const classes = games.map(g => g.wmClass).filter(c => c).join("|");
        const tv = tvScreen.name;
        Quickshell.execDetached(["sh", "-c", `hyprctl eval '${off}; _G.elyWs = hl.workspace_rule({ workspace = "name:gaming", monitor = "${tv}" }); _G.elyWin = hl.window_rule({ match = { class = "^(${classes})$" }, workspace = "name:gaming" })'; hyprctl dispatch 'hl.dsp.workspace.move({ workspace = "name:gaming", monitor = "${tv}" })'`]);
    }

    function focusTv(): void {
        if (!onTv || !tvScreen)
            return;
        const n = tvScreen.name;
        Hypr.dispatch(Hypr.usingLua ? `hl.dsp.focus({ monitor = "${n}" })` : `focusmonitor ${n}`);
    }

    signal pad(string b)

    function showPrompt(name: string): void {
        if (active)
            return;
        padName = name;
        countdown = 6;
        prompt = true;
        sfx("prompt");
    }

    function enterNormal(): void {
        prompt = false;
        GameMode.enabled = true;
        PowerProfiles.profile = PowerProfile.Balanced;
    }

    // Jugar en la tele (si está conectada) o en el portátil. Se recuerda entre sesiones.
    // Escritorio que tenía la tele al entrar: se le devuelve al salir (si no, se quedaba
    // en el workspace «gaming» vacío y no se podía usar para trabajar).
    property string prevTvWs: ""

    function tvSetup(): void {
        onTv = true;
        const ws = Hypr.monitorFor(tvScreen)?.activeWorkspace?.name ?? "";
        prevTvWs = ws === "gaming" ? "" : ws;
        companionMode = "apoyo";
        Quickshell.execDetached(["sh", "-c", `m=$(display-mode status | python3 -c 'import json,sys;print(json.load(sys.stdin)["mode"])'); [ "$m" = extend ] || display-mode extend`]);
        tvRules(true);
    }

    function tvTeardown(): void {
        setCompanion("apoyo");
        tvRules(false);
        restoreTvWorkspace();
        if (tvIsWifi || Tele.mode === "gaming")
            Tele.setMode("off", false);
        wifiTvRequested = false;
        onTv = false;
    }

    function restoreTvWorkspace(): void {
        if (!tvScreen)
            return;
        const tv = tvScreen.name, back = laptopScreen?.name ?? "";
        // Sin escritorio previo: el primer número libre a partir del 6 (no roba uno del portátil).
        const ws = prevTvWs || "$(hyprctl workspaces -j | python3 -c 'import json,sys; u={w[\"name\"] for w in json.load(sys.stdin)}; print(next(str(n) for n in range(6,20) if str(n) not in u))')";
        prevTvWs = "";
        if (Hypr.usingLua)
            Quickshell.execDetached(["sh", "-c", `hyprctl dispatch 'hl.dsp.focus({ monitor = "${tv}" })'; hyprctl dispatch "hl.dsp.focus({ workspace = \"${ws}\" })"; ${back ? `hyprctl dispatch 'hl.dsp.focus({ monitor = "${back}" })'` : ""}`]);
    }

    function setSink(sink: string): void {
        if (!sink)
            return;
        currentSink = sink;
        Quickshell.execDetached(["sh", "-c", "pactl set-default-sink \"$1\" && for r in 0 1.2; do sleep \"$r\"; for i in $(pactl list short sink-inputs | cut -f1); do pactl move-sink-input \"$i\" \"$1\" 2>/dev/null || true; done; done", "_", sink]);
    }

    function selectAudioSink(sink: string): void {
        if (!sink)
            return;
        prefs.preferredSink = sink;
        setSink(sink);
    }

    function openAudioMenu(): void {
        audioMenuOpen = true;
        refreshAudioSinks();
        sfx("dialog");
    }

    function refreshAudioSinks(): void {
        if (!audioSinksProc.running)
            audioSinksProc.running = true;
    }

    function classifySink(s: var): var {
        const name = (s.name ?? "").toString();
        const desc = (s.description ?? "").toString();
        const port = (s.active_port ?? "").toString().toLowerCase();
        const nl = name.toLowerCase();
        const dl = desc.toLowerCase();

        let kind = "other";
        let kindLabel = qsTr("Salida de audio");
        let icon = "volume_up";
        let label = desc || name;
        let shortLabel = label;

        if (nl.includes("bluez") || dl.includes("bluetooth")) {
            kind = "bluetooth";
            kindLabel = qsTr("Bluetooth");
            icon = "headphones";
            shortLabel = label.length > 18 ? label.slice(0, 17) + "…" : label;
        } else if (nl.includes("hdmi") || port.includes("hdmi")) {
            kind = "tv";
            kindLabel = qsTr("HDMI");
            icon = "tv";
            const m = desc.match(/\[([^\]]+)\]/);
            label = m ? m[1] : qsTr("Tele / Monitor HDMI");
            shortLabel = m ? m[1] : qsTr("HDMI");
        } else if (nl.includes("usb") || port.includes("headphone") || port.includes("headset")) {
            kind = "usb";
            kindLabel = port.includes("headphone") || port.includes("headset") ? qsTr("Auriculares") : qsTr("USB");
            icon = "headphones";
            shortLabel = label.length > 18 ? label.slice(0, 17) + "…" : label;
        } else if (nl.includes("analog") || port.includes("speaker")) {
            kind = "speaker";
            kindLabel = qsTr("Portátil");
            icon = "laptop";
            label = qsTr("Altavoces del portátil");
            shortLabel = qsTr("Altavoces");
        }

        return {
            "name": name,
            "description": desc,
            "label": label,
            "shortLabel": shortLabel,
            "kind": kind,
            "kindLabel": kindLabel,
            "icon": icon
        };
    }

    function applyPreferredSink(): void {
        const pref = prefs.preferredSink;
        if (!pref || pref === currentSink)
            return;
        if (audioSinks.some(s => s.name === pref))
            setSink(pref);
    }

    function setPlayOnTv(v: bool): void {
        prefs.playOnTv = v;
        if (!active)
            return;
        if (v && tvScreen && !onTv) {
            tvSetup();
        } else if (v && !tvScreen && Tele.chromecastOnline) {
            wifiTvRequested = true;
            Tele.setMode("gaming", true);
        } else if (!v && onTv) {
            tvTeardown();
        }
    }

    // --- Laura por juego ---
    property bool lauraStoppedForGame: false
    property bool lauraManuallyDisabled: false

    function lauraFor(g: var): bool {
        return g?.proc ? (prefs.lauraOff.indexOf(g.proc) < 0) : true;
    }

    function setLauraFor(g: var, on: bool): void {
        if (!g?.proc)
            return;
        const l = prefs.lauraOff.filter(p => p !== g.proc);
        if (!on)
            l.push(g.proc);
        prefs.lauraOff = l;
        // Si ese juego está abierto, aplicarlo ya.
        if (playing && runningGame?.proc === g.proc) {
            if (!on && LauraService.state !== "off") {
                lauraStoppedForGame = true;
                LauraService.stop();
            } else if (on && lauraStoppedForGame) {
                lauraStoppedForGame = false;
                LauraService.start();
            }
        }
    }

    function enter(): void {
        prompt = false;
        if (active)
            return;
        lauraManuallyDisabled = false;
        Quickshell.execDetached(["sh", "-c", `touch ${Quickshell.env("XDG_RUNTIME_DIR")}/elysium-active; rm -f ${Quickshell.env("HOME")}/.cache/laura-disabled-in-elysium`]);
        ownGameMode = !GameMode.enabled;
        GameMode.enabled = true;
        prevProfile = PowerProfiles.profile;
        PowerProfiles.profile = PowerProfile.Balanced;
        ownDnd = !Notifs.dnd;
        Notifs.dnd = true;
        enteredAt = new Date();
        if (playing)
            summoned = true;
        if (hdmiTvScreen !== null && playOnTv)
            tvSetup();
        refreshAudioSinks();
        lauraCmd("gamemode on");
        active = true;
        sfx("open");
        hookshotCheck(false);
    }

    // keepGameMode: salir al escritorio pero dejando el modo juego normal.
    function leave(keepGameMode: bool): void {
        if (!active)
            return;
        active = false;
        summoned = false;
        spotifyLibraryOpen = false;
        audioMenuOpen = false;
        musicHudVisible = false;
        hideIdleCursor(false);
        sfx("close");
        if (ownDnd)
            Notifs.dnd = false;
        lauraCmd("gamemode off");
        Quickshell.execDetached(["rm", "-f", `${Quickshell.env("XDG_RUNTIME_DIR")}/elysium-active`]);
        if (updRunning) {
            Toaster.toast(
                qsTr("Actualización en curso"),
                qsTr("Longshot sigue actualizándose (%1 %) · lo ves en la barra").arg(Math.round(upd.pct * 100)),
                "downloading"
            );
        }
        // Con un juego abierto en la tele, salir de Elysium no le quita la pantalla ni el audio.
        if (onTv && !playing)
            tvTeardown();
        else if (onTv) {
            tvRules(false);
            onTv = false;
        }
        if (lauraManuallyDisabled || LauraService.state === "off") {
            lauraStoppedForGame = false;
            Quickshell.execDetached(["sh", "-c", `touch ${Quickshell.env("HOME")}/.cache/laura-disabled-in-elysium; rm -f ${Quickshell.env("HOME")}/.cache/modo-juego-laura-active`]);
        } else if (lauraStoppedForGame && LauraService.state !== "off") {
            lauraStoppedForGame = false;
            LauraService.start();
        } else {
            lauraStoppedForGame = false;
        }
        if (!keepGameMode) {
            GameMode.enabled = false;
            ownGameMode = false;
            if (PowerProfiles.profile === PowerProfile.Performance || prevProfile === PowerProfile.Performance)
                PowerProfiles.profile = PowerProfile.Balanced;
            else
                PowerProfiles.profile = prevProfile;
        } else {
            if (PowerProfiles.profile === PowerProfile.Performance)
                PowerProfiles.profile = PowerProfile.Balanced;
        }
    }

    // Cierra el juego abierto (TERM y, si a los 4 s sigue vivo, KILL) y vuelve al menú.
    function closeGame(): void {
        const g = runningGame;
        if (!g)
            return;
        restoreLauraAfterGame();
        Quickshell.execDetached([`${Quickshell.env("HOME")}/.local/bin/elysium-close`, g.wmClass ?? "", g.proc]);
        playing = false;
        summoned = false;
        gameReady = true;
        runningGame = null;
    }

    function restoreLauraAfterGame(): void {
        if (!lauraManuallyDisabled && LauraService.state !== "off" && lauraStoppedForGame) {
            lauraStoppedForGame = false;
            LauraService.start();
        } else {
            lauraStoppedForGame = false;
        }
    }

    // ================= Sonidos =================
    function sfx(name: string): void {
        if (!prefs.sound)
            return;
        const e = sfxObj[name];
        if (e) {
            e.stop();
            e.play();
        }
    }

    readonly property var sfxObj: ({
            "move": sMove,
            "select": sSelect,
            "back": sBack,
            "dialog": sDialog,
            "toggle_on": sOn,
            "toggle_off": sOff,
            "prompt": sPrompt,
            "error": sError,
            "success": sSuccess,
            "open": sOpen,
            "close": sClose,
            "launch": sLaunch
        })

    // Salida de audio: siempre la que el sistema tenga por defecto (tele, cascos…).
    MediaDevices {
        id: mediaDevices
    }

    component Sfx: SoundEffect {
        volume: 0.7
        audioDevice: mediaDevices.defaultAudioOutput
    }

    Sfx { id: sMove; source: Qt.resolvedUrl("sounds/move.wav"); volume: 0.5 }
    Sfx { id: sSelect; source: Qt.resolvedUrl("sounds/select.wav") }
    Sfx { id: sBack; source: Qt.resolvedUrl("sounds/back.wav") }
    Sfx { id: sDialog; source: Qt.resolvedUrl("sounds/dialog.wav") }
    Sfx { id: sOn; source: Qt.resolvedUrl("sounds/toggle_on.wav") }
    Sfx { id: sOff; source: Qt.resolvedUrl("sounds/toggle_off.wav") }
    Sfx { id: sPrompt; source: Qt.resolvedUrl("sounds/prompt.wav") }
    Sfx { id: sError; source: Qt.resolvedUrl("sounds/error.wav") }
    Sfx { id: sSuccess; source: Qt.resolvedUrl("sounds/success.wav") }
    Sfx { id: sOpen; source: Qt.resolvedUrl("sounds/open.wav") }
    Sfx { id: sClose; source: Qt.resolvedUrl("sounds/close.wav") }
    Sfx { id: sLaunch; source: Qt.resolvedUrl("sounds/launch.wav") }

    Connections {
        target: LauraService

        function onStateChanged(): void {
            if (!root.active)
                return;
            if (LauraService.state === "on")
                root.sfx("toggle_on");
            else if (LauraService.state === "off")
                root.sfx("toggle_off");
            else if (LauraService.state === "error")
                root.sfx("error");
        }
    }

    // ================= Música ambiente =================
    // Suena en los menús (no con un juego abierto ni con Spotify sonando), se funde
    // al entrar/salir y baja cuando habla Laura. Si hay audio en ~/Música/Elysium/,
    // se usa eso (aleatorio); si no, la pieza propia (music/elysium-ambient.ogg).
    readonly property bool musicWanted: prefs.music && active && consoleShown && !playing && !spotifyPlaying
    property real musicLevel: musicWanted ? 1 : 0
    property var userTracks: []
    property int trackIdx: 0

    Behavior on musicLevel {
        NumberAnimation {
            duration: PowerSaving.active ? 0 : 750
            easing.type: Easing.InOutSine
        }
    }

    onMusicWantedChanged: {
        if (musicWanted) {
            musicDir.running = true;
            if (music.playbackState !== MediaPlayer.PlayingState)
                music.play();
        } else if (music.playbackState === MediaPlayer.PlayingState) {
            music.pause();
        }
    }

    function nextTrack(): void {
        if (userTracks.length === 0)
            return;
        trackIdx = Math.floor(Math.random() * userTracks.length);
        music.source = "file://" + userTracks[trackIdx];
        music.play();
    }

    Process {
        id: musicDir

        command: ["sh", "-c", `find "${Quickshell.env("HOME")}/Música/Elysium" -maxdepth 2 -type f \\( -iname '*.ogg' -o -iname '*.mp3' -o -iname '*.flac' -o -iname '*.opus' -o -iname '*.m4a' -o -iname '*.wav' \\) 2>/dev/null`]
        stdout: StdioCollector {
            onStreamFinished: {
                const list = text.split("\n").filter(l => l.length > 0);
                const changed = JSON.stringify(list) !== JSON.stringify(root.userTracks);
                root.userTracks = list;
                if (changed && list.length > 0)
                    root.nextTrack();
            }
        }
    }

    MediaPlayer {
        id: music

        source: Qt.resolvedUrl("music/elysium-ambient.ogg")
        loops: root.userTracks.length > 0 ? 1 : MediaPlayer.Infinite
        audioOutput: AudioOutput {
            device: mediaDevices.defaultAudioOutput
            volume: 0.65 * root.musicLevel * (Laura.active ? 0.25 : 1)
        }
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.EndOfMedia && root.userTracks.length > 0)
            root.nextTrack()
    }

    function setMusic(on: bool): void {
        prefs.music = on;
        if (on && active && consoleShown && !playing && !spotifyPlaying) {
            music.play();
        } else if (!on && music.playbackState === MediaPlayer.PlayingState) {
            music.pause();
        }
        sfx(on ? "toggle_on" : "toggle_off");
    }

    function setSound(on: bool): void {
        if (on) {
            prefs.sound = true;
            sfx("toggle_on");
        } else {
            sfx("toggle_off");
            prefs.sound = false;
        }
    }

    // ================= Actualizaciones de Hookshot =================
    // check: {current, latest, published, sizeMB, update} · upd: estado de la actualización
    // en curso (archivo que escribe `elysium-hookshot run`, en segundo plano con systemd).
    readonly property string hsHelper: `${Quickshell.env("HOME")}/.local/bin/elysium-hookshot`
    property var hsCheck: ({})
    property bool hsChecking: false
    property real hsCheckedAt: 0
    readonly property var upd: ElysiumService.upd
    readonly property bool updRunning: ElysiumService.updating
    readonly property bool updAlive: ElysiumService.updAlive
    property bool updView: false      // pantalla de progreso abierta (si no, va en segundo plano)
    property bool updAsk: false       // diálogo «¿Actualizar?»
    property bool updAskedThisSession: false
    property var updAskGame: null
    property string _lastUpdState: ""

    function hookshotCheck(force: bool): void {
        if (hsChecking || updRunning || (!force && Date.now() - hsCheckedAt < 20 * 60 * 1000))
            return;
        hsChecking = true;
        hsCheckProc.running = true;
    }

    property bool hsSimulate: false   // prueba: la actualización corre en simulación

    function hookshotUpdate(simulate: bool): void {
        simulate = simulate || hsSimulate;
        if (updRunning)
            return;
        updAsk = false;
        updView = true;
        sfx("select");
        Quickshell.execDetached([hsHelper, "update"].concat(simulate ? ["--simulate"] : []));
    }

    function openUpdate(): void {
        enter();
        updView = true;
    }

    function hookshotCancel(): void {
        Quickshell.execDetached([hsHelper, "cancel"]);
        sfx("toggle_off");
    }

    Process {
        id: hsCheckProc

        command: [root.hsHelper, "check"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text);
                    root.hsCheck = j;
                    // Nada más entrar: si hay versión nueva, preguntarlo una vez por sesión.
                    if (j.update && root.active && !root.playing && !root.updAskedThisSession) {
                        root.updAskedThisSession = true;
                        root.updAskGame = root.games.find(g => g.updates === "hookshot") ?? null;
                        root.updAsk = true;
                        root.sfx("prompt");
                    }
                } catch (e) {}
                root.hsChecking = false;
                root.hsCheckedAt = Date.now();
            }
        }
        onExited: root.hsChecking = false
    }



    onUpdChanged: {
        const st = upd.state ?? "";
        if (st === _lastUpdState)
            return;
        const prev = _lastUpdState;
        _lastUpdState = st;
        if (!prev)
            return;   // primera lectura al arrancar el shell: sin avisos
        if (st === "shaders") {
            sfx("prompt");
            Toaster.toast(qsTr("Precompilando shaders"), qsTr("Longshot sigue en segundo plano: puedes usar el PC mientras tanto"), "deployed_code");
        } else if (st === "done") {
            sfx("success");
            Toaster.toast(qsTr("Longshot actualizado"), qsTr("Versión %1 lista para jugar").arg(upd.latest ?? ""), "check_circle");
            hsCheck = Object.assign({}, hsCheck, { "update": false, "current": upd.latest ?? hsCheck.current });
            updAsk = false;
            if (!hsSimulate)
                hookshotCheck(true);
            hsSimulate = false;
        } else if (st === "error") {
            sfx("error");
            Toaster.toast(qsTr("La actualización de Longshot falló"), upd.error ?? "", "error");
        }
    }

    function launch(g: var): void {
        runningGame = g;
        // Laura desactivada para este juego: se apaga y libera la gráfica.
        if (!lauraFor(g) && LauraService.state !== "off") {
            lauraStoppedForGame = true;
            LauraService.stop();
        }
        focusTv();
        gameReady = !g.wmClass;
        if (g.wmClass) {
            readyProc.command = [`${Quickshell.env("HOME")}/.local/bin/elysium-tv-move`, g.wmClass].concat(onTv && tvScreen ? [tvScreen.name] : []);
            readyProc.running = true;
        }
        Quickshell.execDetached(["setsid", "-f", "sh", "-c", g.exec]);
        playing = true;
        summoned = false;
        aliveTimer.misses = 0;
    }

    Process {
        id: audioSinksProc

        command: ["sh", "-c", "pactl get-default-sink; pactl -f json list sinks"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                const nl = raw.indexOf("\n");
                if (nl < 0)
                    return;
                const def = raw.slice(0, nl).trim();
                const jsonText = raw.slice(nl + 1).trim();
                root.currentSink = def;
                try {
                    const list = JSON.parse(jsonText);
                    if (Array.isArray(list)) {
                        root.audioSinks = list.map(s => root.classifySink(s));
                        if (root.active)
                            root.applyPreferredSink();
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: readyProc

        stdout: SplitParser {
            onRead: () => root.gameReady = true
        }
        onExited: root.gameReady = true
    }

    // Preferencias que se guardan: pantalla de juego y juegos sin Laura.
    QtObject {
        id: prefs

        property bool playOnTv: true
        property var lauraOff: []
        property bool sound: true
        property bool music: true
        property bool trackToasts: true
        property string preferredSink: ""
        property bool loaded: false

        onPlayOnTvChanged: if (loaded)
            prefsFile.save()
        onLauraOffChanged: if (loaded)
            prefsFile.save()
        onSoundChanged: if (loaded)
            prefsFile.save()
        onMusicChanged: if (loaded)
            prefsFile.save()
        onTrackToastsChanged: if (loaded)
            prefsFile.save()
        onPreferredSinkChanged: if (loaded)
            prefsFile.save()
    }

    readonly property bool playOnTv: prefs.playOnTv
    readonly property bool musicOn: prefs.music
    readonly property bool soundOn: prefs.sound
    readonly property bool trackToastsOn: prefs.trackToasts
    readonly property string preferredSink: prefs.preferredSink

    FileView {
        id: prefsFile

        path: `${Quickshell.env("HOME")}/.local/state/caelestia/elysium.json`
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text());
                prefs.playOnTv = j.playOnTv ?? true;
                prefs.lauraOff = j.lauraOff ?? [];
                prefs.sound = j.sound ?? true;
                prefs.music = j.music ?? true;
                prefs.trackToasts = j.trackToasts ?? true;
                prefs.preferredSink = j.preferredSink ?? "";
            } catch (e) {}
            prefs.loaded = true;
        }
        onLoadFailed: prefs.loaded = true

        function save(): void {
            setText(JSON.stringify({
                "playOnTv": prefs.playOnTv,
                "lauraOff": prefs.lauraOff,
                "sound": prefs.sound,
                "music": prefs.music,
                "trackToasts": prefs.trackToasts,
                "preferredSink": prefs.preferredSink
            }, null, 2));
        }
    }

    // ================= Spotify (MPRIS + spotify-tele) =================
    readonly property string spotifyTele: `${Quickshell.env("HOME")}/.local/bin/spotify-tele`
    readonly property var spotifyPlayer: Players.list.find(p => Players.getIdentity(p).toLowerCase().includes("spotify")) ?? null
    readonly property var musicPlayer: spotifyPlayer ?? Players.active

    property string localHostname: ""
    property var spotifyState: ({ "abierto": false })
    property bool spotifyLiked: false
    property bool spotifyShuffle: false
    property string spotifyVolumeText: ""
    property bool spotifyLibraryOpen: false
    property bool playlistsLoading: false
    property var playlists: []
    property string playlistsError: ""
    property bool playlistsNeedSpotify: false
    property string launchingPlaylistUri: ""
    property var activePlaylist: null
    property var playlistTracks: []
    property bool playlistTracksLoading: false
    property string playlistTracksError: ""
    property var spotifyQueue: ({ "actual": null, "cola": [], "siguientes": [] })
    property bool queueLoading: false
    property string queueError: ""
    property string launchingTrackUri: ""
    property var pendingSpotifyCmd: null

    property bool musicHudVisible: false
    property int hudIdleToken: 0
    property bool trackToastVisible: false
    property string _lastToastKey: ""
    property bool _toastPrimed: false

    readonly property bool spotifyPlaying: musicPlayer ? musicPlayer.isPlaying : !!(spotifyState.sonando)
    readonly property string trackTitle: musicPlayer?.trackTitle || spotifyState.cancion || ""
    readonly property string trackArtist: musicPlayer?.trackArtist || spotifyState.artista || ""
    readonly property string trackAlbum: musicPlayer?.trackAlbum || ""
    readonly property string trackArtUrl: (musicPlayer ? Players.getArtUrl(musicPlayer) : "") || spotifyState.portada || ""
    readonly property bool hasTrack: trackTitle.length > 0
    readonly property real trackLength: {
        const l = musicPlayer?.length ?? spotifyState.duracion_s ?? 0;
        return l > 2147483647 ? 0 : Math.max(0, l);
    }
    readonly property real trackPosition: Math.max(0, musicPlayer?.position ?? spotifyState.posicion_s ?? 0)
    readonly property string spotifyDeviceLabel: {
        const d = (spotifyState.dispositivo ?? "").trim();
        if (d) {
            if (localHostname && d.toLowerCase() === localHostname.toLowerCase())
                return qsTr("PC");
            return d;
        }
        return spotifyPlaying ? qsTr("PC") : "";
    }

    FileView {
        path: "/etc/hostname"
        printErrors: false
        onLoaded: root.localHostname = text().trim()
    }

    // La posición MPRIS no avanza sola: refrescar cada segundo solo mientras se ve.
    Timer {
        interval: 1000
        repeat: true
        running: root.spotifyPlaying && (root.consoleShown || root.musicHudVisible || (root.active && root.onTv && root.companionMode === "apoyo"))
        onTriggered: root.musicPlayer?.positionChanged()
    }

    function refreshSpotifyState(): void {
        if (!spotifyEstadoProc.running)
            spotifyEstadoProc.running = true;
    }

    Timer {
        interval: 8000
        repeat: true
        triggeredOnStart: true
        running: root.consoleShown || root.musicHudVisible || (root.active && root.onTv && root.companionMode === "apoyo")
        onTriggered: root.refreshSpotifyState()
    }

    Process {
        id: spotifyEstadoProc

        command: [root.spotifyTele, "estado"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text);
                    if (j && j.ok) {
                        root.spotifyState = j;
                        if (j.me_gusta !== undefined && j.me_gusta !== null)
                            root.spotifyLiked = !!j.me_gusta;
                        if (j.aleatorio !== undefined && j.aleatorio !== null)
                            root.spotifyShuffle = !!j.aleatorio;
                    }
                } catch (e) {}
            }
        }
    }

    function runSpotifyCmd(args: var): void {
        if (spotifyCmdProc.running) {
            pendingSpotifyCmd = args;
            return;
        }
        spotifyCmdProc.command = [spotifyTele].concat(args);
        spotifyCmdProc.running = true;
    }

    Process {
        id: spotifyCmdProc

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text);
                    if (j && j.ok && j.ahora) {
                        root.spotifyState = Object.assign({ "abierto": true }, j.ahora);
                        if (j.ahora.me_gusta !== undefined && j.ahora.me_gusta !== null)
                            root.spotifyLiked = !!j.ahora.me_gusta;
                        if (j.ahora.aleatorio !== undefined && j.ahora.aleatorio !== null)
                            root.spotifyShuffle = !!j.ahora.aleatorio;
                        if (j.ahora.volumen !== undefined && j.ahora.volumen !== null) {
                            root.spotifyVolumeText = qsTr("Vol %1%").arg(j.ahora.volumen);
                            volHintTimer.restart();
                        }
                    }
                } catch (e) {}
            }
        }
        onExited: {
            if (root.pendingSpotifyCmd) {
                const next = root.pendingSpotifyCmd;
                root.pendingSpotifyCmd = null;
                root.runSpotifyCmd(next);
            }
        }
    }

    Timer {
        id: volHintTimer

        interval: 2200
        onTriggered: root.spotifyVolumeText = ""
    }

    function spotifyPlayPause(): void {
        if (musicPlayer?.canTogglePlaying)
            musicPlayer.togglePlaying();
        else
            runSpotifyCmd(["control", "alternar"]);
    }

    function spotifyNext(): void {
        if (musicPlayer?.canGoNext)
            musicPlayer.next();
        else
            runSpotifyCmd(["control", "siguiente"]);
    }

    function spotifyPrev(): void {
        if (musicPlayer?.canGoPrevious)
            musicPlayer.previous();
        else
            runSpotifyCmd(["control", "anterior"]);
    }

    function spotifyVolUp(): void {
        runSpotifyCmd(["control", "subir"]);
    }

    function spotifyVolDown(): void {
        runSpotifyCmd(["control", "bajar"]);
    }

    function spotifyToggleLike(): void {
        const nextLike = !spotifyLiked;
        spotifyLiked = nextLike;
        sfx(nextLike ? "toggle_on" : "toggle_off");
        runSpotifyCmd(["control", nextLike ? "me_gusta" : "no_me_gusta"]);
    }

    function spotifyToggleShuffle(): void {
        const nextShuf = !spotifyShuffle;
        spotifyShuffle = nextShuf;
        sfx(nextShuf ? "toggle_on" : "toggle_off");
        runSpotifyCmd(["control", "aleatorio", nextShuf ? "si" : "no"]);
    }

    function setActiveWorld(w: int): void {
        const clamped = Math.max(0, Math.min(2, w));
        if (clamped === activeWorld)
            return;
        activeWorld = clamped;
        sfx("move");
        if (clamped === 1) {
            refreshSpotifyState();
            if (playlists.length === 0 && !playlistsLoading)
                loadPlaylists(false);
        }
    }

    function openGameInfo(g: var): void {
        gameInfoOpen = true;
        sfx("dialog");
        loadGameInfo(g);
    }

    function closeGameInfo(): void {
        if (!gameInfoOpen)
            return;
        gameInfoOpen = false;
        sfx("back");
    }

    function loadGameInfo(g: var): void {
        const base = g?.installPath ?? `${Quickshell.env("HOME")}/Games/Longshot`;
        const logFile = g?.logPath ?? `${base}/diagnostics/logs/longshot_log.txt`;
        gameInfoData = Object.assign({}, gameInfoData, { "loading": true });
        if (gameInfoProc.running)
            gameInfoProc.running = false;
        gameInfoProc.command = ["python3", "-c", `
import json, os, subprocess, datetime, re
base = ${JSON.stringify(base)}
logf = ${JSON.stringify(logFile)}
res = {"version": "—", "source": "", "totalSize": "—", "romfsSize": "—", "binSize": "—", "cacheSize": "—",
       "romfsFrac": 0.92, "binFrac": 0.05, "cacheFrac": 0.03, "lastRun": "—",
       "logSummary": "Sin archivo de registro", "logLines": [], "logErrorCount": 0, "logWarnCount": 0}
vf = os.path.join(base, "longshot_version.txt")
if os.path.exists(vf):
    with open(vf, "r", errors="replace") as f:
        for line in f:
            if line.startswith("version="): res["version"] = line.split("=",1)[1].strip()
            elif line.startswith("source="): res["source"] = line.split("=",1)[1].strip()
def du_bytes(p):
    if not os.path.exists(p): return 0
    try:
        out = subprocess.check_output(["du", "-sb", p], stderr=subprocess.DEVNULL).decode().split()[0]
        return int(out)
    except Exception:
        return 0
def fmt(b):
    if b <= 0: return "0 B"
    if b >= 1024**3: return f"{b/1024**3:.1f} GB".replace(".0 ", " ")
    if b >= 1024**2: return f"{b/1024**2:.0f} MB"
    return f"{b/1024:.0f} KB"
rom = du_bytes(os.path.join(base, "romfs"))
bn = du_bytes(os.path.join(base, "longshot-game")) + du_bytes(os.path.join(base, "longshot_vk.so"))
ca = du_bytes(os.path.join(base, "cache"))
tot = du_bytes(base)
res["totalSize"] = fmt(tot)
res["romfsSize"] = fmt(rom)
res["binSize"] = fmt(bn)
res["cacheSize"] = fmt(ca)
denom = max(1, rom + bn + ca)
res["romfsFrac"] = round(rom / denom, 3)
res["binFrac"] = round(bn / denom, 3)
res["cacheFrac"] = round(ca / denom, 3)
if os.path.exists(logf):
    st = os.stat(logf)
    res["lastRun"] = datetime.datetime.fromtimestamp(st.st_mtime).strftime("%d/%m %H:%M")
    pat = re.compile(r"(error|warn|fail|crash|exception|fatal|assert)", re.I)
    errs = 0; warns = 0; hits = []
    with open(logf, "r", errors="replace") as f:
        for line in f:
            s = line.strip()
            if not s: continue
            if re.search(r"\\b(error|fatal|crash|exception)\\b", s, re.I): errs += 1
            elif re.search(r"\\bwarn", s, re.I): warns += 1
            if pat.search(s):
                hits.append(s[:180])
    res["logErrorCount"] = errs
    res["logWarnCount"] = warns
    res["logLines"] = hits[-28:]
    if errs == 0 and warns == 0:
        res["logSummary"] = f"{os.path.basename(logf)} · sin errores ni avisos"
    else:
        parts = []
        if errs: parts.append(f"{errs} error" + ("es" if errs != 1 else ""))
        if warns: parts.append(f"{warns} aviso" + ("s" if warns != 1 else ""))
        res["logSummary"] = f"{os.path.basename(logf)} · " + " · ".join(parts)
print(json.dumps(res))
`];
        gameInfoProc.running = true;
    }

    Process {
        id: gameInfoProc

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text);
                    root.gameInfoData = Object.assign({}, j, { "loading": false });
                } catch (e) {
                    root.gameInfoData = Object.assign({}, root.gameInfoData, { "loading": false });
                }
            }
        }
        onExited: code => {
            if (code !== 0 && root.gameInfoData.loading)
                root.gameInfoData = Object.assign({}, root.gameInfoData, { "loading": false });
        }
    }

    function openSpotifyLibrary(): void {
        activePlaylist = null;
        playlistTracks = [];
        playlistTracksError = "";
        activeWorld = 1;
        spotifyLibraryOpen = true;
        sfx("dialog");
        loadPlaylists(false);
        loadSpotifyQueue();
    }

    function loadPlaylists(launchIfClosed: bool): void {
        if (playlistsLoadProc.running || playlistsCheckProc.running)
            return;
        playlistsLoading = true;
        playlistsError = "";
        playlistsNeedSpotify = false;
        if (launchIfClosed)
            playlistsLoadProc.running = true;
        else
            playlistsCheckProc.running = true;
    }

    Process {
        id: playlistsCheckProc

        command: [root.spotifyTele, "estado"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text);
                    if (j && j.ok && !j.abierto) {
                        root.spotifyState = j;
                        root.playlistsLoading = false;
                        root.playlistsNeedSpotify = true;
                        root.playlistsError = qsTr("Spotify no está abierto");
                        return;
                    }
                    if (j && j.ok)
                        root.spotifyState = j;
                } catch (e) {}
                playlistsLoadProc.running = true;
            }
        }
        onExited: code => {
            if (code !== 0 && root.playlistsLoading && !playlistsLoadProc.running)
                playlistsLoadProc.running = true;
        }
    }

    Process {
        id: playlistsLoadProc

        command: [root.spotifyTele, "playlist", "listar"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text);
                    if (j && j.ok) {
                        root.playlists = j.playlists ?? [];
                        root.playlistsError = "";
                        root.playlistsNeedSpotify = false;
                        root.refreshSpotifyState();
                    } else {
                        root.playlistsError = (j && j.error) ? j.error : qsTr("Error al listar playlists");
                    }
                } catch (e) {
                    root.playlistsError = qsTr("No se pudo leer la respuesta de Spotify");
                }
                root.playlistsLoading = false;
            }
        }
        onExited: code => {
            if (root.playlistsLoading) {
                root.playlistsLoading = false;
                if (code !== 0 && !root.playlistsError)
                    root.playlistsError = qsTr("Spotify no respondió");
            }
        }
    }

    function playPlaylist(pl: var, shuffle: bool): void {
        const uri = pl?.uri ?? "";
        if (!uri)
            return;
        if (playPlaylistProc.running)
            playPlaylistProc.running = false;
        launchingPlaylistUri = uri;
        playlistsError = "";
        if (shuffle === true)
            spotifyShuffle = true;
        else if (shuffle === false)
            spotifyShuffle = false;
        const args = [spotifyTele, "poner", uri, "--tipo", "playlist", "--donde", "actual"];
        if (shuffle === true)
            args.push("--aleatorio");
        else if (shuffle === false)
            args.push("--en-orden");
        playPlaylistProc.command = args;
        playPlaylistProc.running = true;
    }

    function playPlaylistFromStart(pl: var): void {
        const uri = pl?.uri ?? "";
        if (!uri)
            return;
        if (playPlaylistProc.running)
            playPlaylistProc.running = false;
        launchingPlaylistUri = uri;
        playlistsError = "";
        spotifyShuffle = false;
        playPlaylistProc.command = [spotifyTele, "poner", uri, "--tipo", "playlist", "--donde", "actual", "--desde-inicio"];
        playPlaylistProc.running = true;
    }

    Process {
        id: playPlaylistProc

        stdout: StdioCollector {
            onStreamFinished: {
                let ok = false;
                try {
                    const j = JSON.parse(text);
                    ok = !!(j && j.ok);
                    if (ok) {
                        if (j.ahora) {
                            root.spotifyState = Object.assign({ "abierto": true }, j.ahora);
                            if (j.ahora.me_gusta !== undefined && j.ahora.me_gusta !== null)
                                root.spotifyLiked = !!j.ahora.me_gusta;
                            if (j.ahora.aleatorio !== undefined && j.ahora.aleatorio !== null)
                                root.spotifyShuffle = !!j.ahora.aleatorio;
                        }
                        root.spotifyLibraryOpen = false;
                    } else {
                        root.playlistsError = (j && j.error) ? j.error : qsTr("No se pudo poner la playlist");
                        root.sfx("error");
                    }
                } catch (e) {
                    root.playlistsError = qsTr("Error al poner la playlist");
                    root.sfx("error");
                }
                root.launchingPlaylistUri = "";
                if (ok)
                    root.refreshSpotifyState();
            }
        }
        onExited: code => {
            if (root.launchingPlaylistUri) {
                root.launchingPlaylistUri = "";
                if (code !== 0)
                    root.sfx("error");
            }
        }
    }

    function openPlaylistTracks(pl: var): void {
        const uri = pl?.uri ?? "";
        if (!uri)
            return;
        activePlaylist = pl;
        playlistTracks = [];
        playlistTracksError = "";
        playlistTracksLoading = true;
        playlistTracksProc.command = [spotifyTele, "playlist", "ver", uri];
        playlistTracksProc.running = true;
    }

    function closePlaylistTracks(): void {
        activePlaylist = null;
        playlistTracks = [];
        playlistTracksError = "";
        playlistTracksLoading = false;
    }

    Process {
        id: playlistTracksProc

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text);
                    if (j && j.ok) {
                        root.playlistTracks = j.canciones ?? [];
                        root.playlistTracksError = "";
                    } else {
                        root.playlistTracksError = (j && j.error) ? j.error : qsTr("No se pudieron cargar las canciones");
                    }
                } catch (e) {
                    root.playlistTracksError = qsTr("Error al leer las canciones");
                }
                root.playlistTracksLoading = false;
            }
        }
        onExited: code => {
            if (root.playlistTracksLoading) {
                root.playlistTracksLoading = false;
                if (code !== 0 && !root.playlistTracksError)
                    root.playlistTracksError = qsTr("Spotify no respondió");
            }
        }
    }

    function loadSpotifyQueue(): void {
        if (queueLoadProc.running)
            return;
        queueLoading = true;
        queueError = "";
        queueLoadProc.running = true;
    }

    Process {
        id: queueLoadProc

        command: [root.spotifyTele, "cola", "ver"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text);
                    if (j && j.ok) {
                        root.spotifyQueue = {
                            "actual": j.actual ?? null,
                            "cola": j.cola ?? [],
                            "siguientes": j.siguientes ?? []
                        };
                        root.queueError = "";
                    } else {
                        root.queueError = (j && j.error) ? j.error : qsTr("No se pudo cargar la cola");
                    }
                } catch (e) {
                    root.queueError = qsTr("Error al leer la cola");
                }
                root.queueLoading = false;
            }
        }
        onExited: code => {
            if (root.queueLoading) {
                root.queueLoading = false;
                if (code !== 0 && !root.queueError)
                    root.queueError = qsTr("Spotify no respondió");
            }
        }
    }

    function playTrack(uri: string): void {
        if (!uri || playTrackProc.running)
            return;
        launchingTrackUri = uri;
        playTrackProc.command = [spotifyTele, "poner", uri, "--tipo", "cancion", "--donde", "actual"];
        playTrackProc.running = true;
    }

    Process {
        id: playTrackProc

        stdout: StdioCollector {
            onStreamFinished: {
                let ok = false;
                try {
                    const j = JSON.parse(text);
                    ok = !!(j && j.ok);
                    if (ok && j.ahora) {
                        root.spotifyState = Object.assign({ "abierto": true }, j.ahora);
                        if (j.ahora.me_gusta !== undefined && j.ahora.me_gusta !== null)
                            root.spotifyLiked = !!j.ahora.me_gusta;
                        if (j.ahora.aleatorio !== undefined && j.ahora.aleatorio !== null)
                            root.spotifyShuffle = !!j.ahora.aleatorio;
                    } else if (!ok) {
                        root.sfx("error");
                    }
                } catch (e) {
                    root.sfx("error");
                }
                root.launchingTrackUri = "";
                if (ok) {
                    root.refreshSpotifyState();
                    root.loadSpotifyQueue();
                }
            }
        }
        onExited: code => {
            if (root.launchingTrackUri) {
                root.launchingTrackUri = "";
                if (code !== 0)
                    root.sfx("error");
            }
        }
    }

    function queueTrack(uri: string, title: string): void {
        if (!uri)
            return;
        runSpotifyCmd(["control", "cola", uri]);
        Toaster.toast(qsTr("Añadida a la cola"), title || qsTr("Canción en cola"), "queue_music");
        queueRefreshDelay.restart();
    }

    Timer {
        id: queueRefreshDelay

        interval: 600
        onTriggered: root.loadSpotifyQueue()
    }

    // Mini-reproductor (LB + ↓).
    function toggleMusicHud(): void {
        if (musicHudVisible) {
            musicHudVisible = false;
            hudHideTimer.stop();
            sfx("back");
        } else {
            trackToastVisible = false;
            trackToastTimer.stop();
            musicHudVisible = true;
            hudIdleToken++;
            hudHideTimer.restart();
            refreshSpotifyState();
            sfx("dialog");
        }
    }

    function bumpMusicHud(): void {
        if (!musicHudVisible)
            return;
        hudIdleToken++;
        hudHideTimer.restart();
    }

    function handleChord(c: string): void {
        if (c === "lb+down")
            toggleMusicHud();
    }

    function handleMusicHudPad(b: string): void {
        if (b === "b") {
            musicHudVisible = false;
            hudHideTimer.stop();
            sfx("back");
            return;
        }
        if (b === "home") {
            musicHudVisible = false;
            hudHideTimer.stop();
            if (active && playing && !summoned)
                summoned = true;
            return;
        }
        bumpMusicHud();
        if (b === "a" || b === "start") {
            sfx(spotifyPlaying ? "toggle_off" : "toggle_on");
            spotifyPlayPause();
        } else if (b === "lb") {
            sfx("move");
            spotifyPrev();
        } else if (b === "rb") {
            sfx("move");
            spotifyNext();
        } else if (b === "up") {
            sfx("move");
            spotifyVolUp();
        } else if (b === "down") {
            sfx("move");
            spotifyVolDown();
        } else if (b === "x") {
            spotifyToggleShuffle();
        }
    }

    Timer {
        id: hudHideTimer

        interval: 6000
        onTriggered: {
            if (root.musicHudVisible) {
                root.musicHudVisible = false;
                root.sfx("back");
            }
        }
    }

    // Píldora de cambio de canción durante el juego (4 s).
    readonly property string _trackKey: trackTitle ? `${trackTitle}\0${trackArtist}` : ""

    on_TrackKeyChanged: {
        if (!_toastPrimed) {
            _toastPrimed = true;
            _lastToastKey = _trackKey;
            return;
        }
        if (_trackKey && _trackKey !== _lastToastKey)
            trackCoalesceTimer.restart();
    }

    Timer {
        id: trackCoalesceTimer

        interval: 150
        onTriggered: {
            const k = root._trackKey;
            if (!k || k === root._lastToastKey)
                return;
            root._lastToastKey = k;
            if (root.playing && !root.consoleShown && !root.musicHudVisible && prefs.trackToasts) {
                root.trackToastVisible = true;
                trackToastTimer.restart();
            }
        }
    }

    Timer {
        id: trackToastTimer

        interval: 4000
        onTriggered: root.trackToastVisible = false
    }

    onConsoleShownChanged: if (consoleShown) {
        trackToastVisible = false;
        trackToastTimer.stop();
    }

    // --- mando ---
    property bool padRestart: false

    Process {
        id: watcher

        running: !PowerSaving.active && !root.padRestart
        stdinEnabled: true
        command: [`${Quickshell.env("HOME")}/.local/bin/gamepad-watch`]
        onRunningChanged: if (running)
            write(root.padGrab ? "grab\n" : "ungrab\n")
        stdout: SplitParser {
            onRead: line => {
                const sp = line.indexOf(" ");
                const kind = line.slice(0, sp);
                const arg = line.slice(sp + 1);
                if (kind === "connected")
                    root.showPrompt(arg);
                else if (kind === "disconnected")
                    root.padName = "";
                else if (kind === "present")
                    root.padName = arg;
                else if (kind === "btn")
                    root.handle(arg);
                else if (kind === "chord")
                    root.handleChord(arg);
                else if (kind === "hold")
                    root.handleHold(arg);
            }
        }
        onExited: if (!PowerSaving.active) {
            root.padRestart = true;
            restartWatcher.start();
        }
    }

    Timer {
        id: restartWatcher

        interval: 3000
        onTriggered: root.padRestart = false
    }

    // Home mantenido: hablar con Laura sin soltar el mando (también jugando).
    // Laura sigue viva en Elysium (no se para el servicio como en `modo-juego`):
    // solo pausa la palabra de activación y descarga Ollama entre frases.
    function lauraCmd(cmd: string): void {
        Quickshell.execDetached(["python3", "-c", `import socket,os
try:
    s=socket.socket(socket.AF_UNIX);s.settimeout(1.5);s.connect(os.environ["XDG_RUNTIME_DIR"]+"/laura.sock");s.sendall(b"${cmd}\\n");s.recv(512)
except Exception: pass`]);
    }

    // Hablar con Laura desde el mando. Solo dispara si está en reposo (empieza a
    // escuchar) o hablando (la corta y escucha): si ya escucha o piensa, un segundo
    // disparo cerraría el ciclo («disparo repetido») y parecía que Laura no iba.
    property bool talkPending: false

    function talkToLaura(): void {
        // Apagada (la apagó Alberto, GameMode o el ahorro): arrancarla y hablar al estar lista.
        if (LauraService.state !== "on") {
            talkPending = true;
            LauraService.start();
            return;
        }
        if (Laura.state !== "idle" && Laura.state !== "speaking")
            return;
        Quickshell.execDetached(["python3", `${Quickshell.env("HOME")}/proyectos/LinuxRicing/assistant/laura-toggle`, "centro"]);
    }

    Connections {
        target: LauraService

        function onReady(): void {
            if (root.talkPending) {
                root.talkPending = false;
                root.talkToLaura();
            }
        }
    }

    // Mantener −/View = Laura (Home no: con xpadneo el botón Xbox es «shift» y
    // mantenerlo apaga el mando).
    function handleHold(b: string): void {
        if (b === "select" || b === "home")
            talkToLaura();
    }

    // Devuelve el foco al juego (al volver del menú) y aparta el cursor de la tele.
    function focusGame(): void {
        const cls = runningGame?.wmClass;
        if (!cls)
            return;
        Hypr.dispatch(Hypr.usingLua ? `hl.dsp.focus({ window = "class:${cls}" })` : `focuswindow class:${cls}`);
        parkCursor();
        // Pantalla completa ya con el foco (pedida antes, mientras Elysium tenía el
        // teclado, Hyprland la ignoraba en el portátil).
        Quickshell.execDetached(["sh", "-c", `sleep 0.3; hyprctl clients -j | python3 -c 'import json,sys; sys.exit(0 if any(c["class"]=="${cls}" and not c["fullscreen"] for c in json.load(sys.stdin)) else 1)' && hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "fullscreen", window = "class:${cls}" })'`]);
    }

    // Cursor al centro-abajo del portátil: no tapa el juego y el foco se queda en él.
    // Cursor oculto tras 1 s quieto mientras se juega (las esquinas abren paneles de
    // Caelestia, así que no se «aparca» en una esquina). En la tele, además, se lleva
    // al portátil para que no quede encima del juego.
    property var prevCursorTimeout: null

    function hideIdleCursor(on: bool): void {
        if (on) {
            if (prevCursorTimeout === null)
                prevCursorTimeout = Hypr.options["cursor:inactive_timeout"] ?? 0; // qmllint disable missing-property
            Hypr.extras.applyOptions({ "cursor:inactive_timeout": 1 });
        } else if (prevCursorTimeout !== null) {
            Hypr.extras.applyOptions({ "cursor:inactive_timeout": prevCursorTimeout });
            prevCursorTimeout = null;
        }
    }

    onPlayingChanged: {
        hideIdleCursor(playing);
        if (!playing) {
            trackToastVisible = false;
            trackToastTimer.stop();
        }
    }

    function parkCursor(): void {
        if (!onTv || !laptopScreen)
            return;
        const sc = laptopScreen;
        const x = sc.x + Math.round(sc.width / 2);
        const y = sc.y + sc.height - 80;
        Hypr.dispatch(Hypr.usingLua ? `hl.dsp.cursor.move({ x = ${x}, y = ${y} })` : `movecursor ${x} ${y}`);
    }

    // Con Elysium encima de un juego, el mando es solo de Elysium (si no, cada botón
    // del menú llegaba también al juego). También con el mini-reproductor abierto.
    readonly property bool padGrab: (consoleShown && playing) || musicHudVisible
    onPadGrabChanged: if (watcher.running)
        watcher.write(padGrab ? "grab\n" : "ungrab\n")

    // El foco se pide con retraso: al soltar Elysium el teclado, Hyprland lo devuelve
    // a la ventana anterior y pisaba la orden.
    Timer {
        id: focusTimer

        interval: 400
        onTriggered: root.focusGame()
    }

    onSummonedChanged: if (!summoned && playing && gameReady)
        focusTimer.restart()
    onGameReadyChanged: if (gameReady && playing)
        focusTimer.restart()

    function findGame(q: string): var {
        const n = q.toLowerCase();
        return games.find(g => `${g.name} ${g.subtitle} ${g.tag}`.toLowerCase().includes(n)) ?? null;
    }

    function handle(b: string): void {
        if (prompt) {
            if (b === "a" || b === "start")
                enter();
            else if (b === "y")
                enterNormal();
            else if (b === "b")
                prompt = false;
            return;
        }
        if (musicHudVisible) {
            handleMusicHudPad(b);
            return;
        }
        // Desde el escritorio: un toque de Home abre Elysium (por si no salió el aviso).
        if (!active) {
            if (b === "home")
                enter();
            return;
        }
        if (playing && !summoned) {
            if (b === "home")
                summoned = true;
            return;
        }
        pad(b);
    }

    // ¿Sigue vivo el juego? Polling barato cada 3 s solo mientras se juega.
    Timer {
        id: aliveTimer

        property int misses: 0

        interval: 3000
        repeat: true
        running: root.playing
        onTriggered: alive.running = true
    }

    Process {
        id: alive

        // Vivo si existe su ventana o algún proceso del lanzador (antes de que abra la
        // ventana). Con pgrep solo, el binario real (./bin/hookshot) no casaba y Elysium
        // creía que el juego se había cerrado: al volver lo relanzaba.
        command: ["sh", "-c", `hyprctl clients -j | grep -qF '"class": "${root.runningGame?.wmClass ?? "__none__"}"' || pgrep -f '[${(root.runningGame?.proc ?? "__none__")[0]}]${(root.runningGame?.proc ?? "__none__").slice(1)}' >/dev/null`]
        onExited: code => {
            if (code === 0) {
                aliveTimer.misses = 0;
                return;
            }
            // Dos fallos seguidos (el lanzador tarda en exec'ear el binario).
            if (++aliveTimer.misses >= 2) {
                root.restoreLauraAfterGame();
                root.playing = false;
                root.summoned = false;
                if (!root.active) {
                    GameMode.enabled = false;
                    root.ownGameMode = false;
                    if (PowerProfiles.profile === PowerProfile.Performance || root.prevProfile === PowerProfile.Performance)
                        PowerProfiles.profile = PowerProfile.Balanced;
                    else
                        PowerProfiles.profile = root.prevProfile;
                }
            }
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.prompt
        onTriggered: {
            if (--root.countdown <= 0)
                root.enter();
        }
    }

    // --- aviso al conectar el mando ---
    PanelWindow {
        id: promptWin

        visible: root.prompt || card.opacity > 0
        screen: root.consoleScreen
        color: "transparent"
        WlrLayershell.namespace: "caelestia-elysium-prompt"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        anchors.top: true
        anchors.right: true
        implicitWidth: 500
        implicitHeight: 200

        ElysiumPrompt {
            id: card

            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 24
            elysium: root
        }
    }

    // --- la consola ---
    LazyLoader {
        id: consoleLoader

        activeAsync: root.active || lingerTimer.running

        ElysiumConsole {
            elysium: root
        }
    }

    // Pantalla de apoyo en el portátil mientras se juega en la tele.
    LazyLoader {
        activeAsync: root.active && root.onTv && root.laptopScreen !== null && root.companionMode !== "escritorio"

        ElysiumCompanion {
            elysium: root
        }
    }

    // Mini-reproductor durante el juego (LB + ↓) y píldora de cambio de canción.
    MusicHud {
        elysium: root
    }

    TrackToast {
        elysium: root
    }

    Timer {
        id: lingerTimer

        interval: 700
    }

    onActiveChanged: if (!active)
        lingerTimer.restart()

    IpcHandler {
        target: "elysium"

        function enter(): void {
            root.enter();
        }

        function leave(): void {
            root.leave(false);
        }

        function prompt(): void {
            root.showPrompt(root.padName || "Mando");
        }

        // Lanza un juego por nombre (entra en Elysium si hace falta). Devuelve el nombre o "".
        function play(name: string): string {
            const g = root.findGame(name);
            if (!g)
                return "";
            root.enter();
            if (!(root.playing && root.runningGame?.proc === g.proc))
                root.launch(g);
            root.summoned = false;
            return `${g.name} · ${g.subtitle}`;
        }

        // Simula un botón del mando (depuración): a b x y start select home up down left right
        function pad(b: string): void {
            root.handle(b);
        }

        // Simula mantener un botón (depuración): select | home
        function hold(b: string): void {
            root.handleHold(b);
        }

        // Simula un acorde (depuración): lb+down
        function chord(c: string): void {
            root.handleChord(c);
        }

        // Alterna el mini-reproductor flotante.
        function musicHud(): void {
            root.toggleMusicHud();
        }

        // Abre la biblioteca de playlists de Spotify (entra en Elysium si hace falta).
        function library(): void {
            if (!root.active)
                root.enter();
            root.openSpotifyLibrary();
        }

        function audioMenu(): void {
            if (!root.active)
                root.enter();
            root.openAudioMenu();
        }

        function world(idx: int): void {
            if (!root.active)
                root.enter();
            root.setActiveWorld(idx);
        }

        function gameInfo(open: bool): void {
            if (!root.active)
                root.enter();
            if (open)
                root.openGameInfo(root.games[0]);
            else
                root.closeGameInfo();
        }

        function setSink(name: string): void {
            root.selectAudioSink(name);
        }

        function trackToasts(on: bool): void {
            prefs.trackToasts = on;
        }

        // Prueba: muestra la píldora de canción actual durante 4 s.
        function trackToast(): void {
            if (root.hasTrack) {
                root.trackToastVisible = true;
                trackToastTimer.restart();
            }
        }

        // Estado interno (depuración).
        function debug(): string {
            return JSON.stringify({
                "active": root.active,
                "playing": root.playing,
                "summoned": root.summoned,
                "gameReady": root.gameReady,
                "consoleShown": root.consoleShown,
                "onTv": root.onTv,
                "playOnTv": root.playOnTv,
                "padGrab": root.padGrab,
                "consoleScreen": root.consoleScreen?.name ?? null,
                "laura": LauraService.state,
                "lauraStoppedForGame": root.lauraStoppedForGame,
                "music": ["parado", "sonando", "pausa"][music.playbackState] + " vol=" + music.audioOutput.volume.toFixed(2),
                "spotifyTitle": root.trackTitle,
                "spotifyArtist": root.trackArtist,
                "spotifyPlaying": root.spotifyPlaying,
                "spotifyDevice": root.spotifyDeviceLabel,
                "musicHudVisible": root.musicHudVisible,
                "spotifyLibraryOpen": root.spotifyLibraryOpen,
                "trackToastVisible": root.trackToastVisible,
                "currentSink": root.currentSink,
                "preferredSink": root.preferredSink,
                "audioMenuOpen": root.audioMenuOpen,
                "audioSinkCount": root.audioSinks.length
            });
        }

        function hookshotCheck(): void {
            root.hookshotCheck(true);
        }

        function showUpdate(): void {
            root.openUpdate();
        }

        // Actualiza Hookshot (simulate=true: recorrido acelerado para probar la interfaz).
        function hookshotUpdate(simulate: bool): void {
            root.hookshotUpdate(simulate);
        }

        // Prueba: finge que hay versión nueva (la actualización correrá en simulación).
        function fakeUpdate(): void {
            root.hsSimulate = true;
            root.hsCheck = Object.assign({}, root.hsCheck, {
                "update": true,
                "latest": "v2.3.3",
                "published": "2026-11-20"
            });
            root.updAskGame = root.games[0];
            root.updAsk = true;
            root.sfx("prompt");
        }

        function music(on: bool): void {
            root.setMusic(on);
        }

        function sound(on: bool): void {
            prefs.sound = on;
        }

        function list(): string {
            return root.games.map(g => `${g.name} · ${g.subtitle}`).join("\n");
        }

        function status(): string {
            return root.active ? (root.playing ? `jugando: ${root.runningGame?.subtitle ?? "?"}` : "abierto") : "cerrado";
        }

        // apoyo | escritorio | apagada | siguiente
        function companion(mode: string): void {
            if (mode === "siguiente")
                root.cycleCompanion();
            else
                root.setCompanion(mode);
        }

        function toggle(): void {
            if (root.active)
                root.leave(false);
            else
                root.enter();
        }
    }
}
