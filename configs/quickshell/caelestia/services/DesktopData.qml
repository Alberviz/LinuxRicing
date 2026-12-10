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
    property var foco: null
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
        return (root.foco?.tareas ?? []).filter(t => t.estado !== "hecha").sort((a, b) => (a.prioridad ?? 9) - (b.prioridad ?? 9)).slice(0, 5).map(t => ({
            id: t.id,
            title: root.clean(t.titulo),
            urgent: t.prioridad === 1,
            late: t.fecha_limite ? Math.floor((n - new Date(t.fecha_limite + "T23:59:59")) / 86400000) + 1 : 0
        }));
    }

    readonly property var accounts: (root.uso?.cuentas ?? []).map(c => {
        const w = tp => (c.ventanas ?? []).find(v => v.tipo === tp);
        const l5 = w("5h") ? 100 - Math.round(w("5h").usado_pct) : 100;
        const lw = w("semanal") ? 100 - Math.round(w("semanal").usado_pct) : 100;
        const parts = c.nombre.split(" · ");
        return {
            name: parts[0] === "Claude" ? (parts[1] ?? parts[0]) : parts[0],
            left: Math.min(l5, lw),
            weekly: lw <= l5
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
        return (t ?? "").replace(/^CW[A-Z]? - /, "").split(" — ")[0].split(" (")[0].replace(/ - partido.*/, "");
    }

    function refresh(): void {
        agendaProc.running = true;
        focoProc.running = true;
        usoProc.running = true;
        tiempoProc.running = true;
    }

    function openTask(id: string): void {
        Quickshell.execDetached([root.helper, "olimpo", "#/tarea/" + id]);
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
        signal parsed(var value)

        command: ["olimpo", "--json", what]
        environment: ({ OLIMPO_TOKEN_FILE: root.tokenFile })
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    proc.parsed(JSON.parse(text));
                } catch (e) {}
            }
        }
    }

    OlimpoProc {
        id: agendaProc

        what: "agenda"
        onParsed: v => root.agenda = v
    }

    OlimpoProc {
        id: focoProc

        what: "foco"
        onParsed: v => root.foco = v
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
