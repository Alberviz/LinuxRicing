# Modos del escritorio

El fondo del escritorio tiene tres modos. Solo se puede elegir con el cargador puesto:

| Modo | Qué se ve |
|---|---|
| **Cosmos** | El shader del sistema solar (SolarSystemLayer) y el reloj. |
| **Escritorio** | El wallpaper con el reloj y los widgets; si el fondo tiene escena, la escena ([ESCRITORIO-ESCENAS.md](ESCRITORIO-ESCENAS.md)). |
| **Limpio** | Solo el wallpaper. |

En **modo ahorro** (`PowerSaving.active`: en batería o con el perfil power-saver) y en **modo juego** no se elige nada: solo queda el wallpaper estático, sin shader, sin reloj, sin widgets y sin los sondeos del modelo del sistema solar. Al salir del ahorro vuelve el modo elegido.

## Dónde vive

- `services/DesktopMode.qml` es la única fuente del modo. Expone `mode`, `cosmosActive`, `widgetsActive`, `clockActive`, `suspended` y `saving`. Persiste en `~/.config/caelestia/desktop-mode.json` (`{"mode": "cosmos"}`).
- `SolarSystemModel.enabled` se deriva de `DesktopMode.cosmosActive`. Todos sus temporizadores, sondeos y la referencia a cava dependen de él, así que con el shader apagado el modelo no hace nada.
- `Background.qml` muestra el wallpaper cuando Cosmos no está activo, el reloj con `clockActive` y los widgets con `widgetsActive`.
- El selector está en el popout de batería de la barra (`modules/bar/popouts/Battery.qml`, fila «Escritorio»). En ahorro o en modo juego se desactiva y explica por qué.

## Control

- IPC: `qs -c caelestia ipc call desktop getMode|setMode <cosmos|escritorio|limpio>|cycle`.
- Atajo: **Super + Alt + D** cicla los modos. Está en `~/.config/caelestia/hypr-user.lua`, que no está versionado en este repo; si se reinstala, hay que volver a añadir:
  `hl.bind("SUPER + ALT + D", hl.dsp.exec_cmd("qs -c caelestia ipc call desktop cycle"))`
  (Super + D ya es el workspace de comunicación.)

## Historia

Sustituye al antiguo interruptor «Sistema solar» (`SolarSystemModel.toggle` / `solarSystemEnabled` / `showWallpaper` en `desktop-state.json`), que solo encendía o apagaba el shader y dejaba los widgets por su cuenta. El rediseño de los widgets está en curso: el mockup y las variantes están en `docs/superpowers/mockups/escritorio-widgets/`.
