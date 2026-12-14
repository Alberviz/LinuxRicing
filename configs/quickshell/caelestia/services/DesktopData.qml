pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.services

Singleton {
    id: root

    readonly property bool active: DesktopMode.widgetsActive && DesktopScenes.available
    readonly property string tokenFile: Quickshell.env("HOME") + "/.config/olimpo/claude-code.token"
    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/escritorio-accion"

    property var agenda: null
    readonly property var foco: Tasks.hoy?.foco ?? null
    readonly property bool focoConfirmed: root.foco?.aceptado ?? true
    property date updated: new Date(0)
    readonly property bool hasData: root.updated.getTime() > 0
    readonly property bool offline: !agendaProc.ok || Tasks.failed
    readonly property bool stale: root.offline || (root.now - root.updated) > 360000
    readonly property int staleMinutes: Math.round((root.now - root.updated) / 60000)
    readonly property bool night: root.now.getHours() < 7 || root.now.getHours() >= 23
    property var uso: null
    property var tiempo: null
    property var mchose: null

    readonly property date now: clock.date

    readonly property var events: {
        const hoy = root.agenda?.hoy;
        const dia = (root.agenda?.dias ?? []).find(d => d.fecha === hoy);
        return (dia?.eventos ?? []).filter(e => !e.todo_el_dia).map(e => ({
            id: e.id,
            title: root.clean(e.titulo),
            start: new Date(e.inicio),
            end: new Date(e.fin),
            place: (e.lugar ?? "").split(",")[0],
            address: e.lugar ?? ""
        }));
    }

    readonly property var next: {
        const n = root.now;
        return root.events.find(e => e.end > n) ?? null;
    }

    readonly property var previousEnd: {
        const n = root.now;
        const done = root.events.filter(e => e.end <= n);
        return done.length ? done[done.length - 1].end : null;
    }

    readonly property var tasks: {
        const n = root.now;
        const today = new Date(n.getFullYear(), n.getMonth(), n.getDate());
        const active = t => t.estado === "en_curso" ? 0 : 1;
        return (root.foco?.tareas ?? []).filter(t => t.estado !== "hecha" && t.estado !== "descartada").sort((a, b) => active(a) - active(b) || (a.prioridad ?? 9) - (b.prioridad ?? 9)).slice(0, 5).map(t => ({
            id: t.id,
            title: root.clean(t.titulo),
            urgent: t.prioridad === 1,
            active: t.estado === "en_curso",
            dueIn: t.fecha_limite ? Math.round((new Date(t.fecha_limite + "T00:00:00") - today) / 86400000) : null
        }));
    }

    readonly property var waiting: (Tasks.hoy?.espera_alberto ?? []).map(t => ({
            id: t.id,
            title: root.clean(t.titulo)
        }))

    readonly property var dress: {
        const h = root.tiempo?.hoy;
        return h ? {
            phrase: h.frase ?? "",
            umbrella: !!h.paraguas,
            min: Math.round(h.min),
            max: Math.round(h.max)
        } : null;
    }

    readonly property var accounts: (root.uso?.cuentas ?? []).map(c => {
        const win = (tipo, tag) => {
            const w = (c.ventanas ?? []).find(v => v.tipo === tipo);
            if (!w)
                return null;
            const ms = w.reinicia_en ? new Date(w.reinicia_en) - root.now : 0;
            const h = Math.round(ms / 3600000);
            return {
                tag: tag,
                left: 100 - Math.round(w.usado_pct),
                ms: ms,
                reset: ms <= 0 ? "" : h >= 48 ? Math.round(h / 24) + " d" : h >= 1 ? h + " h" : Math.max(1, Math.round(ms / 60000)) + " min"
            };
        };
        const windows = [win("5h", "5 h"), win("semanal", "sem")].filter(w => w !== null);
        const weekly = windows.find(w => w.tag === "sem");
        const parts = c.nombre.split(" · ");
        return {
            name: parts[0] === "Claude" ? (parts[1] ?? parts[0]) : parts[0],
            windows: windows,
            useIt: !!weekly && weekly.left >= 40 && weekly.ms > 0 && weekly.ms <= 36 * 3600000
        };
    })

    readonly property var gamepad: UPower.devices.values.find(d => d.type === UPowerDeviceType.GamingInput) ?? null

    readonly property var devices: [
        root.device("Casco", root.mchose?.headset),
        root.device("Ratón", root.mchose?.mouse),
        ({
            name: "Mando",
            on: root.gamepad !== null && root.gamepad.isPresent,
            value: root.gamepad ? Math.round(root.gamepad.percentage * 100) : 0,
            charging: root.gamepad?.state === UPowerDeviceState.Charging
        })
    ]

    readonly property string weatherLine: {
        const t = root.tiempo?.ahora;
        return t ? Math.round(t.temp) + "° " + (t.cielo ?? "") : "";
    }

    function device(name: string, d: var): var {
        const on = !!(d?.connected && typeof d.battery === "number");
        return { name: name, on: on, value: on ? d.battery : 0, charging: !!d?.charging };
    }

    function clean(t: string): string {
        return (t ?? "").replace(/^(CW|LAB|W|L|P|S)[A-Z]? - /, "").split(" — ")[0].split(" (")[0].replace(/ - partido.*/, "");
    }

    function refresh(): void {
        agendaProc.running = true;
        Tasks.refresh();
        usoProc.running = true;
        tiempoProc.running = true;
    }

    function openTask(id: string): void {
        Quickshell.execDetached([root.helper, "olimpo", "#/tarea/" + id]);
    }

    function completeTask(id: string): void {
        Tasks.cambiarEstadoId(id, "hecha");
    }

    function openAgenda(): void {
        Quickshell.execDetached([root.helper, "olimpo", "#/agenda"]);
    }

    function openMaps(address: string): void {
        if (address)
            Quickshell.execDetached([root.helper, "mapa", address]);
    }

    function toggleMusic(): void {
        Quickshell.execDetached([root.helper, "musica"]);
    }

    SystemClock {
        id: clock

        enabled: root.active
        precision: SystemClock.Minutes
    }

    Timer {
        interval: 120000
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Timer {
        interval: 60000
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: mchoseProc.running = true
    }

    component OlimpoProc: Process {
        id: proc

        required property string what
        property bool ok: true
        signal parsed(var value)

        command: ["olimpo", "--json", what]
        environment: ({ OLIMPO_TOKEN_FILE: root.tokenFile })
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    proc.parsed(JSON.parse(text));
                    proc.ok = true;
                } catch (e) {
                    proc.ok = false;
                    console.warn("DesktopData: olimpo " + proc.what + " sin respuesta válida:", e);
                }
            }
        }
    }

    OlimpoProc {
        id: agendaProc

        what: "agenda"
        onParsed: v => {
            root.agenda = v;
            root.updated = new Date();
        }
    }

    OlimpoProc {
        id: usoProc

        what: "uso"
        onParsed: v => root.uso = v
    }

    OlimpoProc {
        id: tiempoProc

        what: "tiempo"
        onParsed: v => root.tiempo = v
    }

    Process {
        id: mchoseProc

        command: [Quickshell.env("HOME") + "/.local/bin/mchose-battery", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.mchose = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
}
