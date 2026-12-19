# Actualización de Longshot desde Elysium

## Piezas

- `~/.local/bin/longshot-update` (no está en el repo): descarga el builder nuevo de git.magicbean.dev,
  preserva el lanzador de `~/Games/Longshot` y recompila con
  `longshot build … --prepare-shaders on --jobs <¾ de los hilos> --output text`.
- `widgets/elysium-hookshot` (→ `~/.local/bin/elysium-hookshot`): `check`, `update` (lanza la unidad
  transitoria `elysium-hookshot-update` con `systemd-run --user`), `run` y `cancel`. Lee la salida de
  `longshot-update` y escribe el estado en `~/.cache/elysium/hookshot-update.json`.
- `services/ElysiumService.qml` vigila ese archivo; lo muestran la pantalla `UpdateView`, el indicador
  de la barra superior de la consola, la tarjeta del companion y la píldora `ElysiumPill` de la barra.

## Versión instalada

Longshot v4 compila en la carpeta del perfil, `~/Games/.longshot-builds/<hash>/`, y el lanzador de
`~/Games/Longshot` juega con `longshot play --profile … --builds-dir …`. Por eso `longshot-update` lee la
versión del `longshot_version.txt` más reciente de `~/Games/.longshot-builds/*/` (el de
`~/Games/Longshot` se queda en la última versión compilada a la antigua y ya no cuenta).

## Cómo se lee el progreso (Longshot v4)

Con `--output text` el builder escribe:

| Línea | Qué hace el helper |
|---|---|
| barra de `curl` (`\r… NN.N%`) | etapa `download` |
| `== Reading your game files` | etapa `read` |
| `== Translating the game's code` | etapa `lift` |
| `== Compiling the game` | etapa `compile` |
| `compile: N of M units to build` | `files = [0, N]` |
| `<unidad>   X.X s  Compiled` | `files[0] += 1`, ETA por ritmo medio |
| `== Putting the game folder together` | etapa `finish` |
| `== Preparing the shaders` | etapa `shaders` |
| `   NN%` | progreso de la etapa en curso |
| `✅ … actualizado` | `done` |

Las líneas `[hos host] …` (el juego preparando shaders) no entran en el log del estado. El reparto del
porcentaje total está en `SPAN`; los shaders pesan la mitad porque son la etapa más larga.

El modo `--output json` del builder sería más robusto, pero su esquema de eventos no está documentado
en lo que trae la AppImage; si se documenta, cambiar a él.

Probar la interfaz sin actualizar: `qs -c caelestia ipc call elysium fakeUpdate` (simulación acelerada).

## Volver a la pantalla de progreso

- En la consola: el indicador «Longshot · NN %» de la barra superior, o A sobre la tarjeta de Longshot
  (mientras se actualiza, A abre el progreso en vez de lanzar el juego a medio compilar).
- Fuera de Elysium: clic en la píldora de la barra (`ipc call elysium showUpdate`).
- En la pantalla: B la deja en segundo plano, Y cancela, A cierra cuando ha terminado.

## Por qué tarda

Un salto de versión del builder invalida la caché (el lift y las ~900 unidades se rehacen; con 12 hilos
la compilación ronda 4 min) y después se precompilan ~87 000 pipelines de shaders con la mitad de los
núcleos, que es lo más largo. Las actualizaciones que no cambian el compilador reutilizan casi todo.
