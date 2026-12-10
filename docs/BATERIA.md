# Batería y modo ahorro

Fuente de verdad del ahorro de energía del portátil (Lenovo LOQ: Intel iGPU + NVIDIA RTX 4050). Historia y mediciones en
`docs/plans/2026-12-10-auditoria-bateria.md` y `docs/plans/2026-12-10-bateria-plan.md`. Medidor: `tools/medir-bateria`.

## Piezas

| Pieza | Dónde vive | Qué hace |
|---|---|---|
| `PowerSaving.qml` | `configs/quickshell/caelestia/services/` | Decide `active` (batería, perfil power-saver o batería baja, salvo anulación manual) y lanza el script |
| `caelestia-power-tweaks` | `widgets/` (enlazado en `~/.local/bin`) | Parte de usuario: refresco, Bluetooth, LEDs, unidades de usuario, brillo |
| `caelestia-power-root` | `configs/system/` (copiado a `/usr/local/bin`) | Parte privilegiada vía sudo: sysfs y unidades de sistema |
| `configs/uwsm/env` | `~/.config/uwsm/env` | Variables de la sesión |

## Sesión sin NVIDIA para vídeo

El módulo multimedia de Qt (FFmpeg) sondea decodificadores por hardware al arrancar: carga `libcuda`, `libnvcuvid` y
`nvidia_drv_video.so`, y VA-API elige `/dev/dri/renderD128`, que en este equipo es la NVIDIA. Eso despertaba la
gráfica dedicada aunque nadie la usara. `configs/uwsm/env` fija en la sesión:

- `LIBVA_DRIVER_NAME=iHD`: VA-API usa el driver de Intel.
- `QT_FFMPEG_DECODING_HW_DEVICE_TYPES=vaapi` y `QT_FFMPEG_ENCODING_HW_DEVICE_TYPES=vaapi`: Qt no prueba CUDA/NVDEC.

`AQ_DRM_DEVICES` no se toca: Hyprland sigue abriendo `card1` y el HDMI de la Tele (`HDMI-A-1`, cableado a la NVIDIA)
funciona. Medido: la NVIDIA queda suspendida (−6,7 W). Las variables solo llegan a procesos nuevos: hace falta cerrar
sesión y volver a entrar. `install.sh` copia el fichero solo en portátil, con copia de seguridad si difiere.

Los montajes que ocultan los ICD de Vulkan/EGL (`nvidia_hide`) y `set_gpu_env` se conservan: cubren Vulkan/EGL
(Electron, navegadores, juegos), que estas variables no tocan. Quitarlos exige medir en batería.
