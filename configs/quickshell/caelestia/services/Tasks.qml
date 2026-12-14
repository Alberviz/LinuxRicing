pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string tokenFile: Quickshell.env("HOME") + "/.config/olimpo/claude-code.token"
    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/escritorio-accion"

    property var hoy: null
    property bool loaded: false
    property bool failed: false
    property bool syncing: changeProc.running || hoyProc.running

    property bool widgetTransparente: false
    property bool widgetExpandido: false
    property bool _stateLoaded: false

    readonly property var proyectos: {
        const m = {};
        for (const p of root.hoy?.proyectos ?? [])
            m[p.proyecto.id] = p.proyecto.nombre;
        return m;
    }

    readonly property var tareas: {
        const vistas = {};
        const out = [];
        const hoyFecha = root.hoy?.fecha ? new Date(root.hoy.fecha + "T00:00:00") : new Date();
        for (const t of (root.hoy?.foco?.tareas ?? []).concat(root.hoy?.vencidas ?? [])) {
            if (vistas[t.id] || t.estado === "hecha" || t.estado === "descartada")
                continue;
            vistas[t.id] = true;
            out.push({
                id: t.id,
                titulo: t.titulo,
                estado: t.estado,
                prioridad: t.prioridad ?? 9,
                repo: root.proyectos[t.proyecto] ?? "",
                atraso: t.fecha_limite ? Math.max(0, Math.floor((hoyFecha - new Date(t.fecha_limite + "T00:00:00")) / 86400000)) : 0
            });
        }
        out.sort((a, b) => ((a.estado === "en_curso") ? 0 : 1) - ((b.estado === "en_curso") ? 0 : 1) || a.prioridad - b.prioridad);
        return out;
    }
    readonly property int pendientes: tareas.length
    readonly property var repos: [...new Set(tareas.map(t => t.repo))].filter(r => r !== "").map(r => ({ nombre: r }))

    function refresh(): void {
        if (!hoyProc.running)
            hoyProc.running = true;
    }

    function abrir(t): void {
        Quickshell.execDetached([root.helper, "olimpo", "#/tarea/" + t.id]);
    }

    function abrirHoy(): void {
        Quickshell.execDetached([root.helper, "olimpo", "#/"]);
    }

    function siguienteEstado(estado: string): string {
        return estado === "pendiente" ? "en_curso" : "hecha";
    }

    function etiquetaEstado(estado: string): string {
        return estado === "en_curso" ? "en curso" : estado;
    }

    function cambiarEstado(t, estado: string): void {
        root.cambiarEstadoId(t.id, estado);
    }

    function cambiarEstadoId(id: string, estado: string): void {
        if (changeProc.running)
            return;
        changeProc.command = ["olimpo", "tarea", estado === "en_curso" ? "empezar" : "hecha", id];
        changeProc.running = true;
    }

    function marcarHecha(t): void {
        root.cambiarEstadoId(t.id, "hecha");
    }

    function setWidgetTransparente(v: bool): void {
        root.widgetTransparente = v;
        root._guardar("transparente", v);
    }

    function setWidgetExpandido(v: bool): void {
        root.widgetExpandido = v;
        root._guardar("expandido", v);
    }

    function _guardar(clave: string, valor): void {
        if (!root._stateLoaded)
            return;
        let cur = {};
        try {
            const parsed = JSON.parse(stateView.text());
            if (parsed && typeof parsed === "object" && !Array.isArray(parsed))
                cur = parsed;
        } catch (e) {}
        cur[clave] = valor;
        stateView.setText(JSON.stringify(cur, null, 2) + "\n");
    }

    Process {
        id: hoyProc

        command: ["olimpo", "--json", "hoy"]
        environment: ({ OLIMPO_TOKEN_FILE: root.tokenFile })
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.hoy = JSON.parse(text);
                    root.loaded = true;
                    root.failed = false;
                } catch (e) {
                    root.failed = true;
                    console.warn("Tasks: JSON inválido de olimpo hoy:", e);
                }
            }
        }
    }

    Process {
        id: changeProc

        environment: ({ OLIMPO_TOKEN_FILE: root.tokenFile })
        onExited: root.refresh()
    }

    FileView {
        id: stateView

        path: `${Quickshell.env("HOME")}/.config/caelestia/tasks-widget.json`
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const d = JSON.parse(text());
                if (typeof d.transparente === "boolean")
                    root.widgetTransparente = d.transparente;
                if (typeof d.expandido === "boolean")
                    root.widgetExpandido = d.expandido;
            } catch (e) {
                console.warn("Tasks: tasks-widget.json inválido:", e);
            }
            root._stateLoaded = true;
        }
        onLoadFailed: root._stateLoaded = true
    }

    Timer {
        interval: 120000
        running: !PowerSaving.active
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
