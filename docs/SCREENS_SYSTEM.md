# Sistema unificado de Pantallas, Proyección, Tele, Agentes y Chromecast

Documento canónico del backend unificado del Centro de Pantallas (`screens-ctl`) y su coordinación con Hyprland, Quickshell (`ScreensCenter.qml`), Tablet (`caelestia-tablet-display`), Tele (`tele`, `tele-agent`, `tele-window`, `escaparate`), Chromecast (`cast-helper`) y Portales (`drag-watch`, `Portals.qml`).

## Arquitectura y modelo `Destino × Modo`

El sistema separa el **destino físico o virtual** del **modo de uso**, permitiendo tener **múltiples destinos activos simultáneamente** (por ejemplo, `tablet` en modo `personal` mientras `wifi` reproduce contenido en el Chromecast o `hdmi` muestra el workspace de agentes):

| Destino | Salida Hyprland / transporte | Helper subyacente | Descripción |
|---|---|---|---|
| `tablet` | Monitor virtual `Tablet` (`3000x1920@144`, scale `1.6`) + Sunshine | `widgets/caelestia-tablet-display` | Segundo monitor por streaming para Honor MagicPad 2 (Moonlight). |
| `hdmi` | Monitor cableado externo (≠ `eDP-*`, `LVDS-*`, `DSI-*`, virtuales) | `hyprctl` + `widgets/tele` + `widgets/display-mode` | Tele o monitor físico por cable. |
| `wifi` | Monitor virtual `CAST-*` (Cast Streaming) o reproducción nativa Chromecast | `widgets/cast-helper` | Chromecast en red local (ej. `Comedor`). |

Modos disponibles por destino:

- `personal`: monitor extendido de trabajo (workspace libre o par en `hdmi`/`wifi`, workspace dedicado en `tablet`).
- `agents`: entorno aislado para agentes en `name:agents` con regla `no_initial_focus = true` para no robar foco del portátil.
- `gaming`: workspace `name:gaming` preparado para Elysium / juegos. En `wifi` requiere `--wifi` explícito.
- `escaparate`: workspace `name:tele` para proyección de vídeo/web/imágenes a pantalla completa.
- `off`: apaga exclusivamente ese destino y limpia sus reglas, sin afectar a los demás destinos activos.

## CLI de `screens-ctl`

Binario en `widgets/screens-ctl` enlazado en `~/.local/bin/screens-ctl`. Todos los subcomandos actualizan atómicamente `$XDG_RUNTIME_DIR/screens-center/state.json` e imprimen el estado JSON resultante por `stdout`.

```bash
screens-ctl status
screens-ctl scan
screens-ctl mode <tablet|hdmi|wifi> <personal|agents|gaming|escaparate|off> [--wifi]
screens-ctl layout set <tablet|hdmi|wifi> <x> <y> [--transform 0|1|2|3]
screens-ctl layout center <tablet|hdmi|wifi>
screens-ctl interact toggle
screens-ctl send-window <tablet|hdmi>
screens-ctl wifi select <uuid|name>
```

### Detalle de comandos

- `status`: consulta el estado real por socket unix directo de Hyprland, sysfs de energía y los ficheros de estado en `$XDG_RUNTIME_DIR` (~50–60 ms). **Nunca** lanza escaneos de red ni mDNS.
- `scan`: marca `scanning: true` en `state.json`, lanza `cast-helper scan` (descubrimiento mDNS + sondeo TCP bajo demanda), y vuelve a publicar `state.json` con `scanning: false`.
- `mode <dest> <mode> [--wifi]`: activa o cambia el modo de un destino sin apagar los demás. Al encender `tablet` o `hdmi`, restaura su última geometría guardada en `monitors-layout.json` evitando solapamientos.
- `layout set <dest> <x> <y> [--transform N]`: resuelve automáticamente cualquier solapamiento con el portátil y con otros destinos activos, guarda `{x, y, transform}` en `~/.config/caelestia/monitors-layout.json` y, si el destino está activo en Hyprland, lo aplica en vivo mediante `hyprctl keyword monitor` sin parpadeos.
- `layout center <dest>`: centra el destino respecto al portátil (`tablet` a la izquierda, `hdmi` a la derecha, `wifi` arriba), resuelve solapamientos, guarda y aplica en vivo.
- `interact toggle`: alterna la interacción directa con el destino activo (`tele interact toggle` para `hdmi`/`wifi`, o cambio de foco con `Tablet`).
- `send-window <tablet|hdmi>`: envía la ventana activa al destino indicado o la devuelve a su workspace original del portátil si ya estaba allí (`hdmi` delega en `tele-window`).
- `wifi select <uuid|name>`: fija el Chromecast preferido en `modes.json` y en `~/.config/caelestia/tele.json` (`chromecast_name`).

## Esquemas de archivos de estado y configuración

### `$XDG_RUNTIME_DIR/screens-center/state.json`

Escrito de forma atómica (`tmp + replace`) por `screens-ctl` y actualizado también ante eventos de hotplug desde `tele-watch.service`. Lo observa reactivamente `ScreensCenter.qml` vía `FileView`.

```json
{
  "laptop": { "name": "eDP-2", "w": 1920, "h": 1080, "rate": 144, "scale": 1 },
  "power_saving": false,
  "on_battery": false,
  "scanning": false,
  "interacting": false,
  "destinations": {
    "tablet": {
      "available": true,
      "active": false,
      "hypr_name": "Tablet",
      "label": "Tablet",
      "mode": null,
      "w": 1440,
      "h": 960,
      "x": -1440,
      "y": 60,
      "transform": 0
    },
    "hdmi": {
      "available": false,
      "active": false,
      "hypr_name": "HDMI-A-1",
      "label": "SyncMaster",
      "mode": null,
      "w": 1920,
      "h": 1080,
      "x": 1920,
      "y": 0,
      "transform": 0
    },
    "wifi": {
      "available": true,
      "active": false,
      "device_name": "Comedor",
      "device_uuid": "",
      "devices": [],
      "mode": null,
      "casting": false,
      "w": 1920,
      "h": 1080,
      "x": 0,
      "y": -1080,
      "transform": 0
    }
  },
  "ts": 0
}
```

### `~/.config/caelestia/monitors-layout.json`

Geometría persistente por destino (`x`, `y`, `transform` en `0..3`). Lo leen `screens-ctl` y `caelestia-tablet-display`.

```json
{
  "tablet": { "x": -1450, "y": 220, "transform": 0 },
  "hdmi": { "x": 1920, "y": 0, "transform": 0 },
  "wifi": { "x": 0, "y": -1080, "transform": 0 }
}
```

## Política de batería, modo ahorro y reposo (cero polling)

- **Detección rápida de energía:** lectura directa de `/sys/class/power_supply/*/type` + `online` y `/sys/firmware/acpi/platform_profile` (`low-power`/`quiet`), con fallback a `busctl` sobre `net.hadess.PowerProfiles` (< 10 ms).
- **`cast-helper.service` en batería o `power-saver`:**
  - **Cero escaneos mDNS/Zeroconf automáticos** al arrancar y **cero sondeos TCP** en segundo plano.
  - Los dispositivos conocidos se cargan desde caché (`~/.cache/cast-helper/devices.json`).
  - El escaneo ocurre únicamente bajo demanda manual (`screens-ctl scan` / `cast-helper scan`), que levanta Zeroconf durante ~2.5 s, sondea los equipos, actualiza `state.json` y vuelve a cerrar Zeroconf al terminar si el equipo sigue en batería/ahorro.
  - El hilo `ticker()` duerme bloqueado en un `threading.Event` cuando no hay sesión de reproducción activa (**0 wakeups/s en reposo**).
- **`tele-watch.service`:** 100% dirigido por eventos sobre `.socket2.sock` de Hyprland (`monitoradded` / `monitorremoved`). Al cambiar monitores actualiza `tele/state.json` y refresca `screens-ctl status`.
- **`drag-watch.service`:** duerme bloqueado en `select()` sobre `/dev/input/event*` con rescan de dispositivos cada 60 s en reposo (y rescan inmediato ante desconexión `OSError`).

## Relación con el resto de herramientas (compatibilidad)

- **`tele-agent`** (`status|ensure|run|open|screenshot|close|off`): sigue operando sobre `widgets/tele` y el workspace `name:agents` sin cambios de contrato.
- **`tele-window`** (`Super+Shift+T`): sigue moviendo la ventana activa entre el portátil y la tele HDMI; `screens-ctl send-window hdmi` delega en él.
- **`escaparate`** (`Super+Shift+E`): gestiona `name:tele` para vídeo/imagen/web en bucle; compatible con `Portals.qml`.
- **`display-mode` y `display-selector`**: se mantienen para Elysium, `projectdialog` y el tool `selector_pantallas` de Laura.
- **`spotify-tele`**: usado por Elysium y `spotify-sync-youtube.timer` para Spotify Connect en la tele.
- **`Portals.qml`**: sigue usando `drag-watch.sock`, `cast-helper`, `escaparate` y `olimpo` sin cambios.

Ver también [TELE-SOFA.md](TELE-SOFA.md) y [CHROMECAST.md](CHROMECAST.md).
