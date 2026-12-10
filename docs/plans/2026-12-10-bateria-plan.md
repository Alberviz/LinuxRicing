# Plan de batería a fondo — 2026-12-10

Parte de `2026-12-10-auditoria-bateria.md` y de mediciones reales en batería tomadas hoy con
`tools/medir-bateria` (consumo medio de BAT1 + turbostat: vatios del paquete, PC-states, gráfica ocupada).

## Mediciones de partida (batería, ahorro activo)

| Estado | Batería | Paquete CPU | Gráfica Intel ocupada | PC-state más profundo |
|---|---|---|---|---|
| Partida | 26,9 W | 10,7 W | 43 % | PC2 |
| Sin Docker | 25,3 W | 10,3 W | 43 % | PC2 |
| + shell sin sondeo de vídeo NVIDIA | 18,6 W | 7,5 W | 21 % | PC2 (NVIDIA suspendida) |
| + shell apagado (solo referencia) | 15,7 W | 6,6 W | 10 % | PC2 |

## Hallazgos nuevos (además de la auditoría)

1. **La causa real de la NVIDIA despierta era el shell, no Hyprland.** El módulo multimedia de Qt (FFmpeg) sondea
   decodificadores por hardware al arrancar y carga `libcuda`, `libnvcuvid` y `nvidia_drv_video.so`; como
   `renderD128` es la NVIDIA, VA-API también la elige. Con eso corregido la NVIDIA se suspende en batería **aunque
   Hyprland la tenga abierta**: el HDMI de la Tele se conserva. Medido: −6,7 W.
2. **El paquete nunca baja de PC2** ni sin shell (6,6 W de paquete con 4 % de CPU ocupada): ASPM apagado en 4 enlaces,
   SATA en `max_performance`, runtime PM en `on` en SATA/NVMe/red/LPC/SMBus/ITE.
3. **El shell redibuja sin parar en reposo:** gráfica Intel al 21 % y Hyprland al 18 % de CPU con animaciones apagadas.
4. **Docker no se queda bajo demanda** porque `docker.service` está habilitado en el arranque desde el 7 de octubre y
   los 11 contenedores de supabase llevan `unless-stopped`: cualquier arranque del demonio los resucita. Los agentes
   anteriores lo preguntaban y no lo ejecutaban.

## Fases (rama `feat/bateria-a-fondo`, subagentes Sonnet 5.5, revisión mía y medición antes/después de cada fase)

0. **Medidor en el repo** (`tools/medir-bateria`) para que cada fase se mida igual.
1. **NVIDIA dormida de verdad:** variables de sesión (`LIBVA_DRIVER_NAME=iHD`, `QT_FFMPEG_*_HW_DEVICE_TYPES=vaapi`) en
   la configuración de sesión versionada; comprobar que ningún proceso de la sesión abre `/dev/nvidia*` en batería;
   decidir con medición si sobran los parches anteriores (montajes que ocultan la NVIDIA, `set_gpu_env`) y quitarlos.
   Medir `nvidia-powerd` en batería.
2. **Reposo profundo del paquete:** en `caelestia-power-root on`: ASPM `powersupersave`, runtime PM `auto` en todos
   los dispositivos PCI, SATA `med_power_with_dipm`, autosuspend USB del controlador RGB ITE; `off` lo devuelve todo.
   Objetivo: PC6–PC10 visibles en turbostat.
3. **Shell en reposo de verdad:** localizar qué superficie redibuja (contador de commits por capa) y gatearlo; gatear
   los sondeos (Hookshot 1,5 s, Elysium 2,5 s, Laura 3 s; quitar `tasks-index` cada 30 s, obsoleto).
   **Fuera de alcance:** widgets de escritorio e interruptor del sistema solar (otra sesión): si el culpable está ahí,
   se documenta y se le pasa a esa sesión.
4. **Docker bajo demanda:** `docker.service`/`containerd` deshabilitados, `docker.socket` habilitado; los
   contenedores de supabase no reviven al arrancar el demonio; verificado tras reiniciar.
5. **Servicios según el cargador y estado correcto al volver:** lo que se pare en batería vuelve al enchufar **solo si
   estaba en marcha** (arregla que `off` arranque Laura/openrgb/argb-wave a ciegas y la carrera con el shell). Wifi:
   ahorro gestionado por NetworkManager según el cargador.
6. **Pantalla:** brillo y apagado por inactividad en batería (según lo que elijas); al enchufar vuelve lo de antes.
7. **Menores:** `disco-externo-automount.timer` (30 s) → regla udev; MathWorks ServiceHost; temporizadores de usuario.
8. **Cierre:** medición final en batería vs 26,9 W de partida, reinicio y comprobación (Docker, NVIDIA, ahorro),
   documentación y aporte en Olimpo.
