# Auditoría de batería y modo ahorro — 2026-12-10

Hecha por un agente de solo lectura (no cambió nada). Mediciones con el cargador puesto, salvo el consumo de partida. Es el punto de partida del plan de batería; los ahorros estimados están **sin medir en batería**.

## Partida (medido)

- 10:00–11:25 del 2026-12-10, en batería y con el ahorro activo (`caelestia-power-root on` a las 10:00:24): **19–28 W, unos 24 W de media** (historial de upower, `/var/lib/upower/history-rate-*.dat`).
- Es lo mismo que el «antes» del plan `2026-09-27-extreme-battery-saving` (24,4 W). Objetivo de ese plan: 9–12 W.

## Hallazgos por impacto

1. **La NVIDIA no se suspende nunca** (3–10 W). `runtime_suspended_time = 0` desde el arranque. `~/.config/uwsm/env:6` tiene `AQ_DRM_DEVICES=/dev/dri/card2:/dev/dri/card1`, así que Hyprland abre la NVIDIA. Quickshell tiene 9 descriptores en `/dev/nvidia0` y `nvidia-uvm`; OpenRGB y Ollama también la abren. `nvidia_hide` solo afecta a los procesos nuevos. Arreglo: quitar `card1` de `AQ_DRM_DEVICES` y lanzar Quickshell solo con Mesa/Intel. **Riesgo:** comprobar antes qué salidas (HDMI de la Tele) dependen de la NVIDIA.
2. **El paquete del procesador nunca pasa de PC3** (2–6 W). `pmc_core/package_cstate_show` da PC6–PC10 = 0. Hay ASPM apagado en la NVIDIA, en 00:1c.0 y en la Realtek `enp8s0`. Tienen `power/control=on` SATA, los dos NVMe, la red por cable, el wifi, SMBus y LPC. `pcie_aspm/policy=default`. Arreglo en `caelestia-power-root on/off`: `auto`, `l1_aspm` y `powersupersave` en batería, y devolverlo todo al enchufar.
3. **El ahorro del wifi se pierde** (0,5–1,5 W). `/etc/NetworkManager/conf.d/wifi-powersave.conf` fija `wifi.powersave = 2`, que pisa el `iw` en cada reconexión. Arreglo: gestionarlo por NetworkManager según el cargador.
4. **Docker y el supabase de krakount arrancan siempre** (1–3 W, además de impedir el reposo profundo). Son 11 contenedores con `unless-stopped`; logflare y realtime gastan CPU continuamente. **Alberto ha pedido unas 10 veces dejarlo bajo demanda y no se ha hecho.**
5. **Sondeos del shell sin gatear** (0,3–1 W, por despertares). `HookshotWarmup.qml:57` lanza un Python cada 1,5 s; `ElysiumService.qml:43` consulta systemctl cada 2,5 s; `LauraService.qml:184` lanza systemctl y journalctl cada 3 s; `Tasks.qml:140` ejecuta `tasks-index scan` cada 30 s y es obsoleto.
6. **`SolarSystemModel.qml` trabaja con la vista descargada.** Sus temporizadores (291, 303, 423, 448) y la referencia a cava (285) solo dependen de `enabled`. Arreglo: una sola propiedad que diga si la vista está viva y que la usen todos.
7. **Estados al enchufar y desenchufar.** `caelestia-power-tweaks off` arranca Laura, openrgb y argb-wave sin mirar cómo estaban (contradice `PowerSaving.qml:98-104` y b00c204). Además hay una carrera entre el script y la función que para Laura al desenchufar.
8. **El brillo no cambia en batería** (2–3,5 W). Estaba al 40 % y el plan de septiembre no se implementó. El apagado de pantalla por inactividad tampoco cambia.
9. **Menores.** `disco-externo-automount.timer` cada 30 s (mejor una regla udev). `cast-helper`, `gamepad-watch` (bucle de 1 s), `battery-lighting` (cada 15 s) y `captive-portal` siguen activos en batería. karere gasta 2–15 % de CPU y MathWorks ServiceHost arranca con la sesión.

## Sin medir

Consumo real por arreglo (upower o `intel-rapl energy_uj`), sueño de la NVIDIA (`runtime_status`), PC-states antes y después, y wakeups por proceso (`powertop` y `turbostat` no están instalados).
