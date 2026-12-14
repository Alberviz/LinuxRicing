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

## Reposo profundo del paquete (`caelestia-power-root on/off`)

El paquete del procesador no bajaba de PC2/PC3 por ASPM apagado, SATA en `max_performance` y runtime PM en `on`. Con `on`:

- `/sys/module/pcie_aspm/parameters/policy` pasa a `powersupersave`.
- `power/control=auto` en todos los dispositivos PCI (la NVIDIA ya estaba en `auto`).
- `link_power_management_policy=med_power_with_dipm` en los hosts SATA y `power/control=auto` en sus puertos `ata*` (no hay discos SATA:
  el controlador puede dormir). `host0`–`host3` no admiten el cambio y avisan; es inofensivo.
- `vm.dirty_writeback_centisecs=1500`: el disco se despierta para escribir cada 15 s en vez de cada 5 s.
- `power/control=auto` del controlador RGB ITE `048d:c996` (OpenRGB está parado en batería).
- Turbo apagado, ahorro de audio y teclado retroiluminado a 0 (como antes).

Cada valor previo se guarda en `/run/caelestia-power/settings` (una línea `ruta<TAB>valor`) solo la primera vez: un segundo
`on` no pisa lo guardado. `off` escribe cada ruta con su valor original y borra el fichero, así que el estado vuelve exactamente
a como estaba (también el turbo, el audio y el teclado, que antes se restauraban a valores fijos).

## Servicios según el cargador

Un solo mecanismo, en los scripts (`PowerSaving.qml` ya no para ni arranca nada por su cuenta). La primera vez que llega `on`
(sin marca `active`), cada script apunta qué unidades de su lista estaban activas y las para; `off` arranca **solo** las apuntadas y
borra la lista. Un `on` repetido (recarga de Hyprland, cambio de perfil) no vuelve a apuntar ni a parar. Una unidad que ya estaba
parada (Laura apagada a mano, p. ej.) sigue parada al enchufar.

| Quién | Lista (orden de arranque; se paran al revés) | Estado |
|---|---|---|
| `caelestia-power-tweaks` (usuario) | `openrgb`, `argb-wave`, `laura`, `minecraft-telegram-bot`, servicio de MATLAB (`app-mathworks\x2dservice\x2dhost@autostart`) | `$XDG_RUNTIME_DIR/caelestia-power/{active,units}` |
| `caelestia-power-root` (sistema) | `ollama`, `httpd`, `cloudflared-web`, `playit`, `nvidia-powerd` (Dynamic Boost: solo sirve con cargador) | `/run/caelestia-power/{active,units}` |

Orden: en `on` se paran las unidades de usuario y después se llama al helper; en `off` el helper arranca primero Ollama y luego
las unidades de usuario (Laura lo necesita). Bluetooth: solo se vuelve a encender si el ahorro lo apagó. Se siguen ejecutando en
batería `cast-helper`, `olimpo-uso`, `olimpo-puente`, `musica-marco`, `tele-watch`, Tailscale y SSH. `gamepad-watch` y lo de
Elysium no son unidades (los lanza el shell): su parada está en `docs/plans/parches-pendientes/`.

El reintento de Ollama y el drop-in `ollama.service.d/ac-power.conf` (`ConditionACPower=true`) desaparecen: la condición era la
causa de la carrera al enchufar (el kernel aún no marcaba el cargador como online). `install.sh` borra el drop-in desplegado.

## Pantalla

- **Refresco:** `caelestia-power-tweaks on` baja el panel interno a 60 Hz nada más crear la marca `active` (antes de los pasos
  lentos de LEDs y sudo); `off` vuelve a 144 Hz. Como cualquier recarga de Hyprland reaplica las reglas de monitor (y HyprMod
  recarga Hyprland al abrirse, con `eDP-2` a 144 Hz en `~/.config/hypr/hyprland-gui.lua`), el final de `hyprland.lua` vuelve a
  fijar `eDP-2` a 60 Hz mientras exista `$XDG_RUNTIME_DIR/caelestia-power/active`. Ese bloque tiene que quedar **después** del
  `require("hyprland-gui")` para ganar a la regla de HyprMod.
- **Brillo:** la primera vez que llega `on`, `caelestia-power-tweaks` guarda el brillo bruto de `nvidia_wmi_ec_backlight`
  (`brightnessctl`, sin root vía logind) en `$XDG_RUNTIME_DIR/caelestia-power/brightness` y lo baja al 25 % (`BATTERY_BRIGHTNESS_PCT`);
  si ya estaba por debajo no lo sube. `off` lo devuelve al valor guardado aunque se haya tocado a mano mientras tanto.
- **Apagado por inactividad:** lo gestiona `modules/IdleMonitors.qml` con `general.idle.timeouts` de `~/.config/caelestia/shell.json`
  (600 s, `dpms off`). Con `PowerSaving.active`, los temporizadores con `idleAction: "dpms off"` usan
  `min(timeout, PowerSaving.batteryDpmsTimeout)` (180 s). El JSON del usuario no se toca; al enchufar manda otra vez su valor.

## Disco externo (a mano)

`/media/DiscoExterno` es un recurso CIFS de otra máquina por Tailscale (`100.82.69.90`), no un disco USB. Se usa casi nunca, así que
`disco-externo-automount.timer` (un ping cada 30 s) está deshabilitado (Alberto, 2026-12-14). Montar a voluntad: en Nautilus aparece
«DiscoExterno» (la línea de `/etc/fstab` lleva `user` y `x-gvfs-show`) y se monta al pulsarlo, sin contraseña; o `mount-disco`.

## Wifi

`/etc/NetworkManager/conf.d/wifi-powersave.conf` fijaba `wifi.powersave = 2` (desactivado) y NetworkManager lo reimponía en cada
reconexión, pisando el `iw ... power_save on` del helper. Ahora la conf versionada (`configs/system/wifi-powersave.conf`) dice
`wifi.powersave = 1` (NetworkManager no toca el ahorro) y el dispatcher `configs/system/90-caelestia-wifi-powersave`
(`/etc/NetworkManager/dispatcher.d/`) lo fija en cada evento `up`: `on` si existe `/run/caelestia-power/active`, `off` si no.
`caelestia-power-root on/off` crea o borra esa marca y vuelve a llamar al dispatcher para las interfaces wifi ya conectadas.
La política vive solo en el dispatcher; el helper ya no lleva `iw` ni el nombre `wlan0`.

## Shell en reposo (qué puede despertar al shell)

Regla: nada del shell corre en reposo en batería. Toda animación infinita, `FrameAnimation`, temporizador repetitivo o sondeo
lleva `running` atado a visibilidad real y a `!PowerSaving.active`; los sondeos se sustituyen por eventos cuando se puede.

- **Aviso de calentamiento de Hookshot** (`HookshotWarmup.qml`): el sondeo Python buscaba el juego con `pgrep -f /Games/Longshot/bin/longshot`,
  y ese patrón aparece en la línea de órdenes del propio Python, así que siempre «encontraba» el juego y el aviso quedaba activo para
  siempre: una ventana overlay con una barra indeterminada animada sin fin (la ventana que más CPU de render gastaba) y un proceso Python
  cada 1,5 s. Se arregla con el truco del corchete (`[/]Games/...`) y se para del todo con `PowerSaving.active`.
  Parche pendiente: `docs/plans/parches-pendientes/hookshot-warmup.diff`.
- **Laura** (`LauraService.qml`): el estado del servicio ya no se sondea cada 3 s con `systemctl` + `journalctl`. Una única lectura
  inicial al arrancar el shell y, después, un `journalctl -f` permanente de `laura.service` en JSON (identificadores de mensaje de systemd:
  arrancado, parado, fallo) más las líneas de progreso del propio demonio. `Laura.qml` solo mantiene el socket (y su reciclado cada 9 s sin
  tráfico) mientras el servicio no está apagado.
- **Tareas** (`Tasks.qml`): el escaneo de `tasks-index` cada 30 s se para en modo ahorro. No se puede quitar de raíz mientras el widget de
  tareas del sistema solar (`modules/background/solarsystem/Tasks*.qml`) lo siga consumiendo.
- **Transiciones**: `Anim` y `CAnim` valen 0 ms con `PowerSaving.active`. Toda duración que lea `Tokens.anim.durations` por su cuenta
  (popouts de la barra, ripple de `StateLayer`, la bola de workspace activo, interruptores, deslizadores, listas…) y toda duración fija
  (`duration: 300`) lleva `PowerSaving.active ? 0 : …`. `tools/check-anim-ahorro` falla si aparece una nueva sin ese corte y
  `tools/check-anim-ahorro --arreglar` la corta sola. Los bucles infinitos no se ponen a 0 (girarían sin pausa): se paran con `running`.
- **Barra**: el pulso del contador de agentes, el borde de actividad oculta, el parpadeo del Bluetooth al conectar y el reloj de los orbes
  de Laura se paran en modo ahorro (`PowerSaving.active`).
- **Elysium / mando** (parches pendientes en `docs/plans/parches-pendientes/`): `gamepad-watch` y el sondeo de actualización de Hookshot
  (`systemctl` cada 2,5 s, ahora solo mientras la actualización está en curso) se paran en modo ahorro.

## Docker y el supabase de krakount bajo demanda

**Por qué nunca se quedaba:** `docker.service` estaba habilitado en el arranque (desde el 2026-10-07) y la CLI de
supabase crea sus 11 contenedores con `restart: unless-stopped`. Cada arranque del demonio resucitaba supabase entero,
y aunque se pusiera la activación por socket, el primer `docker` que se ejecutase lo volvería a levantar.

**Cómo queda:**
- `docker.service` y `containerd.service` deshabilitados; `docker.socket` habilitado. El demonio arranca solo cuando
  algo usa `/run/docker.sock` (`docker …`, `supabase start`).
- Drop-in `configs/system/docker-bajo-demanda.conf` → `/etc/systemd/system/docker.service.d/bajo-demanda.conf`: al
  parar el demonio (apagado, reinicio) para antes los contenedores con la etiqueta `com.supabase.cli.project`. Un
  contenedor parado así cuenta como parado a mano, y `unless-stopped` no lo revive.
- Uso: `cd ~/proyectos/krakount && supabase start` cuando haga falta; `supabase stop` o reiniciar para quitarlo.

## Spotify en reposo

`spotify-reposo` (`widgets/`, unidad `systemd/spotify-reposo.service`) sigue el estado de Spotify por MPRIS (`playerctl --follow`,
sin sondeo) y lo cierra cuando lleva 60 s en pausa o parado (`SPOTIFY_REPOSO_S`). Solo en batería: `caelestia-power-tweaks on` arranca la
unidad y `off` la para (no está habilitada al arranque). Spotify gastaba ~20 % de CPU abierto en batería. Nada lo abre solo:
`spotify-sync-youtube` solo actúa `--si-abierto`. Para escuchar gastando poco: `ncspot` (cliente de terminal en Rust, paquete `ncspot`).

## WhatsApp (Karere)

Karere (cliente GTK con CEF) tenía `gpu-rendering false` en gsettings (`io.github.tobagin.karere`): pintaba WhatsApp Web por CPU,
~90 % de un núcleo, incluso escondido en `special:whatsapp`. Ahora `gpu-rendering true` y `reduce-motion true` (la iGPU, por
`karere-wrapper`): ~55 %. Sigue alto porque CEF no se entera de que la ventana está oculta y no frena la página, así que en batería
`karere-congelar` (`widgets/`, unidad `systemd/karere-congelar.service`, arrancada y parada por `caelestia-power-tweaks on/off`)
escucha los eventos de Hyprland (`socket2`) y congela con `SIGSTOP` los subprocesos de CEF de Karere (render, GPU, red) mientras
ninguna de sus ventanas está en un workspace visible. El proceso principal (GTK) no se congela: es el que contesta a los pings de
Wayland, y congelarlo hacía saltar el aviso de Hyprland «Karere no responde»; al mostrarla (o al parar la unidad, o al enchufar) manda `SIGCONT`. Escondido gasta ~0 %.
Mientras está congelado no llegan avisos de WhatsApp (decisión de Alberto, 2026-12-14).

## Procesos de fondo sin sondeo

- `cast-helper` ya no comprueba cada 10 s los Chromecast (conexión TCP a cada uno) ni las pantallas (`gpu-screen-recorder
  --list-monitors`): la tarjeta de Chromecast y el diálogo de proyectar piden `devices` al abrirse, y el diálogo pide las pantallas.
- `musica-marco` (`~/proyectos/web-laura/scripts/musica-portatil.sh`) espera a Spotify con `playerctl --follow` en vez de preguntar cada
  10 s, y mata su seguidor de `playerctl` al cerrar cada sesión (antes se quedaba huérfano y se acumulaban decenas).

## Medir

`tools/medir-bateria <etiqueta> [segundos]` (solo en batería): media de `BAT1/power_now` + turbostat (vatios del
paquete, PC-states, gráfica Intel ocupada) + estado de la NVIDIA. Registro en `~/.local/state/medir-bateria/`.
No usar `nvidia-smi` para medir: despierta la NVIDIA.

## Mediciones (2026-12-10, en batería con el ahorro activo, `tools/medir-bateria`)

| Paso | Batería | Paquete CPU | Gráfica Intel ocupada |
|---|---|---|---|
| Partida | 26,9 W | 10,7 W | 43 % |
| Docker bajo demanda | 25,3 W | 10,3 W | 43 % |
| Sesión sin vídeo NVIDIA (la NVIDIA se suspende) | 16,5 W | 7,6 W | 16 % |
| Shell en reposo (Hookshot, pulsos, sondeos) | 15,7 W | 5,4 W | 1 % |
| Reposo profundo del paquete, servicios, brillo 25 % | 13,0 W | 4,4 W | 10 % |
| Tras reiniciar (sesión limpia) | **12,5 W** | 4,5 W | 15 % |
