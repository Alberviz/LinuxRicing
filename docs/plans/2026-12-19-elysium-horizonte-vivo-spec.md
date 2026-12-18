# Elysium · Horizonte Vivo — Especificación de diseño e implementación (Handoff Figma → QML)

Fecha: 2026-12-19  
Rama base: `fix/cast-tele-audit`  
Live shell: `~/.config/quickshell/caelestia/modules/elysium/` ⇔ `configs/quickshell/caelestia/modules/elysium/`

## Mockups de referencia (fuente visual)

- **Estado final aprobado (layout, botones sólidos, animación sin saltos, Cava y MusicHud):**  
  `/home/alberviz/.gemini/antigravity-cli/brain/f3e85694-4eee-4fe8-9722-d3e35f8bfbc0/scratch/elysium-horizonte-v3.html`
- **Referencia de pantallas interiores (Más información editorial + Dentro de Playlist):**  
  `/home/alberviz/.gemini/antigravity-cli/brain/f3e85694-4eee-4fe8-9722-d3e35f8bfbc0/scratch/elysium-horizonte-v2.html`

> Nota: al implementar en QML se combinan ambas: **el lenguaje visual, botones sólidos, animaciones y MusicHud de `v3`** + **las vistas completas de `Más información` y `Dentro de Playlist` de `v2`**.

---

## 1. Lo que YA está hecho y funcionando en vivo (no rehacer)

1. **Selector de salida de audio PipeWire sin pisar preferencias:**
   - `Elysium.qml`: eliminados `sinkProc` y `audioOffHdmi()` automáticos de `tvSetup()`, `tvTeardown()` y `enter()`.
   - Enumeración real con `pactl -f json list sinks`, persistencia de `preferredSink` en `~/.local/state/caelestia/elysium.json` y cambio seguro de default sink + `sink-inputs`.
   - Componente reutilizable `AudioOutputMenu.qml` (IPC: `audioMenu`, `setSink`).
2. **Calidad de iconos en QML:**
   - `PadGlyph.qml` unificado (eliminado `Glyph` duplicado de `ElysiumConsole.qml`) con `Text.CurveRendering`.
   - `MaterialIcon` en Elysium con `Text.CurveRendering` y `sourceSize` escalado al `devicePixelRatio` (`640×640` en portadas de playlist).
3. **Spotify (`widgets/spotify-tele` + `SpotifyLibrary.qml`):**
   - `myPlaylists()` resuelve carátulas reales (`https://...`, `spotify:image:...` → `i.scdn.co/image/...`, `spotify:mosaic:...` → `mosaic.scdn.co/640/...`), `canciones_total` y propietario (`de`).
   - `playPlaylist(pl, shuffle)` soporta `--aleatorio` / `--en-orden` (y `spotify-tele poner` ya soporta `--desde-inicio` para reproducir desde la primera canción sin aleatorio).
   - Eliminadas de la cuenta de Spotify las 6 playlists de prueba (`test_add_start_sleep`, `test_add_start`, `test_batch_order`, `test_order_debug`, `Cyberpunk Focus Test`, `Test Antigravity Temp`).
   - Documentación actualizada en `docs/ELYSIUM-SPOTIFY.md`.

---

## 2. Sistema de diseño unificado

### Filosofía
- **100 % gamepad-first** (`LB/RB` cambian de mundo, `D-Pad` navega, `A` confirma, `B` vuelve/cierra, `X` e `Y` son acciones contextuales únicas por zona). Ratón y teclado funcionan igual de bien.
- **3 mundos completamente separados** en un carrusel horizontal continuo (`translateX` con parallax de estrellas y planeta): **Juegos → Música → Sistema**.
- **Una sola barra inferior de pistas** es la fuente de verdad por pantalla/zona (nunca duplicar el mismo atajo arriba y abajo).

### Paleta y atmósfera dinámica (`--world-rgb` / `--world-hex`)
- Fondo base: `#04050b`
- Texto primario: `#f7f5fa`
- Texto secundario (alto contraste): `#c6c2ce`
- Texto terciario / captions: `#9e99a8` (nunca `rgba` por debajo de `~0.62`; mínimo `12.5–13px` para evitar aspecto de baja resolución)
- Tinte dinámico según el mundo / juego seleccionado:
  - Zelda Ocarina of Time · Longshot: `#5ee09a` (`94, 224, 154`)
  - Música (Spotify): `#f5b963` (`245, 185, 99`)
  - Sistema: `#9ebaff` (`158, 186, 255`)
  - Juegos futuros: propiedad `accent` en cada entrada del catálogo.

### Material «Liquid Glass» (equivalente en QML)
- En web: `linear-gradient(160deg, rgba(255,255,255,0.095), rgba(255,255,255,0.03), rgba(world, 0.06))` + `backdrop-filter: blur(28px) saturate(185%)` + `border: 1px solid rgba(255,255,255,0.14)` + `inset 0 1px 0 rgba(255,255,255,0.22)`.
- En **QML** (Elysium consola propia): usar `Rectangle` semitransparente con gradiente vertical sutil, borde `1px` `Qt.alpha("white", 0.14)` + línea especular superior `1px` (`Qt.alpha("white", 0.22)`), y `MultiEffect` solo sobre el fondo de la propia consola.
- En **`MusicHud` (sobre juegos Vulkan)**: evitar `blur` costoso encima del frame del juego; usar fondo oscuro semitransparente (`rgba(14,16,24,0.90)`) + borde especular fino.

### Botones de mando (`PadGlyph` v2 — teclas sólidas)
- **No** usar círculos finos huecos con contorno `1.5px` (se ven descentrados y frágiles junto a texto en negrita).
- Usar **cápsulas sólidas rellenas**:
  - Sobre botón primario claro (`Jugar`): fondo `Qt.rgba(0.03, 0.04, 0.04, 0.22)`, texto `#070a08`.
  - Sobre botón oscuro/cristal y barra inferior: fondo `Qt.rgba(1, 1, 1, 0.16)`, texto `#ffffff`.
  - `LB` / `RB` / `↑↓`: esquinas `7px` (`key` cap).
  - Flechas direccionales (`<> Navegar`): **icono o trazado vectorial (`Shape`/`MaterialIcon`)**, nunca flechas Unicode finas.
  - Tipografía: `Space Grotesk` / `Tokens.font.label` Bold, `renderType: Text.CurveRendering`, centrado con `anchors.centerIn: parent`.

### Reglas de movimiento (sin saltos)
- **Nunca cambiar `width`, `height` o `margin` al seleccionar una tarjeta** (eso causó el salto entre Zelda ↔ Outer Wilds ↔ Hollow Knight en el prototipo).
- Fijar `gap: 28px` constante y animar **únicamente** `transform` (`y: -16`, `scale: 1.08`), `opacity` y `border.color`.
- **Píldora deslizante superior** (`LB [ Juegos · Música · Sistema ] RB`): un único `Rectangle` que anima `x` y `width` con `OutCubic` (`~340ms`) al cambiar de mundo.
- **Fundido del héroe al cambiar de juego:** `opacity: 0 → 1` + `y: 12 → 0` en `~220ms OutCubic`, sin destruir los delegates del carrusel.
- **Todas las animaciones gateadas** con `running: shown && !PowerSaving.active`.

---

## 3. Mapa completo de pantallas y transiciones (flujo Figma)

```mermaid
flowchart LR
    Enter["Entrar a Elysium (Home / aviso mando)"] --> Juegos["MUNDO 0 · Juegos (inicio instantáneo)"]
    Juegos -- "RB" --> Musica["MUNDO 1 · Música (Spotify)"]
    Musica -- "LB" --> Juegos
    Musica -- "RB" --> Sistema["MUNDO 2 · Sistema"]
    Sistema -- "LB" --> Musica

    Juegos -- "A" --> Launch["Lanzar juego"]
    Juegos -- "Y" --> Info["Más información (fullscreen)"]
    Info -- "B / Y" --> Juegos
    Info -- "A en Actualización" --> Update["UpdateView (progreso)"]

    Musica -- "A en Playlist" --> Detail["Dentro de Playlist (canciones)"]
    Detail -- "B" --> Musica
    Detail -- "X" --> PlayStart["Reproducir --desde-inicio"]
    Detail -- "Y" --> PlayShuf["Reproducir --aleatorio"]

    Sistema -- "A en Audio" --> AudioMenu["AudioOutputMenu (PipeWire)"]
    AudioMenu -- "B / A" --> Sistema

    Launch -- "LB + ↓ durante juego" --> Hud["MusicHud (overlay con Cava)"]
    Hud -- "B / 6s" --> Launch
```

---

## 4. Detalle pantalla por pantalla

### A. Barra superior persistente (en Juegos / Música / Sistema)
- Izquierda: icono `stadia_controller` (color `--world-hex`) + `ELYSIUM` con tracking amplio.
- Centro: selector `LB [ Juegos · Música · Sistema ] RB` con **píldora deslizante real**.
- Derecha:
  - Micro-beacon de Spotify (solo visible fuera de `Música`): 3 barritas de ecualizador + `Título · Artista`. Clic salta a `Música`.
  - Icono de salida de audio activa + batería (si portátil) + reloj.

### B. MUNDO 0 · `Juegos` (pantalla de entrada)
- **Layout desacoplado en columna** (imposible que el botón `Jugar` se solape con el carrusel):
  - Zona superior (`hero`): logo o título grande, subtítulo, **línea de metadatos compacta** (`v4.1.0`, `27 GB`, estado de Laura en este juego) y 3 acciones:
    - **`A` Jugar** (botón primario en `--world-hex`)
    - **`Y` Más información** (abre pantalla D)
    - **`X` Encender/Apagar Laura** (por juego, se guarda en `prefs.lauraOff`)
  - Arte de fondo gigante difuminado a la derecha (`MultiEffect`).
  - Zona inferior (`shelf`): etiqueta `BIBLIOTECA · N TÍTULOS` + carrusel horizontal (`ListView` con `spacing: 28`, sin márgenes dinámicos, desvanecimiento en borde derecho).
- **Escalabilidad:** hoy está `Longshot` (`~/Games/Longshot`); el componente debe leer un array `games` preparado para crecer a 5–30 títulos (cada uno con `name`, `subtitle`, `logo`, `icon`, `accent`, `exec`, `proc`, `wmClass`, `installPath`, `updates`).

### C. Pantalla `Más información` (`Y` desde Juegos)
- Vista a pantalla completa en *Liquid Glass* (sin cajitas anidadas), 100 % navegable con mando (`↑↓`, `A`, `B`).
- **Izquierda:** logo/póster grande del juego + subtítulo + botones `A Jugar` y `B Volver`.
- **Derecha:** un único contenedor translúcido con 5 filas separadas por líneas finas:
  1. **Buscar actualización** (`v4.1.0 · al día`) — `A` lanza `elysium-hookshot check` / abre `UpdateView` si hay versión nueva.
  2. **Espacio en disco** (`27 GB`) — barra segmentada fina (`romfs` 25 GB · binario 712 MB · caché shaders 245 MB), medida real con `du -sh`.
  3. **Laura IA en este juego** (`Activa` / `Apagada · más VRAM`) — `A` alterna y persiste.
  4. **Diagnóstico y errores** — resumen del último `longshot_log.txt` (solo avisos/errores recientes; `A` expande o abre visor).
  5. **Build e instalación** (`source 4f722ba1 · ~/Games/Longshot · última ejecución`).

### D. MUNDO 1 · `Música` (Spotify)
- Separado en **dos zonas de foco claras** (`zone: 'player' | 'playlists'`):
  - **Izquierda — Reproductor:** carátula grande cuadrada, **20 barras reactivas tipo `Cava`** (`Audio.cava` gateado solo cuando `world === 1 && spotifyPlaying`), título/artista/dispositivo, barra de progreso + tiempos y **controles clásicos (`⏮ · ⏯ · ⏭ · 🔀`)** clicables con ratón.
  - **Derecha — Biblioteca de Playlists (cuadrícula 3 columnas):** carátulas reales, nombre y número de canciones.
- **Acciones sin conflictos:**
  - En `player`: `A` Play/Pausa · `X` Aleatorio · `LB/RB` o `→` pasar a `playlists`.
  - En `playlists`: `←→↑↓` moverse · `A` abrir playlist · `X` **Desde el inicio (sin aleatorio)** (`--desde-inicio`) · `Y` **Aleatorio** (`--aleatorio`).

### E. Vista `Dentro de Playlist` (`A` sobre una playlist en Música)
- Sustituye suavemente la cuadrícula derecha manteniendo el reproductor a la izquierda (o cabecera ancha):
  - Carátula `92×92`, nombre de playlist, total de canciones, propietario.
  - Dos botones claros: **`X` Desde el inicio** (sin aleatorio, `--desde-inicio`) y **`Y` Aleatorio** (`--aleatorio`).
  - Lista de canciones (`ListView` con `↑↓`, `LB/RB` salta de 8 en 8, `A` reproduce pista, `B` vuelve a la cuadrícula).

### F. MUNDO 2 · `Sistema` (estética Cabina táctica)
- Cuadrícula **3×2** de módulos con **LED indicador real**:
  1. **Pantalla de juego** (`Tele HDMI-A-1` / `Portátil eDP-2`)
  2. **Salida de audio** (`MCHOSE V9 PRO` → `A` abre `AudioOutputMenu.qml`)
  3. **Modo portátil** (`Apoyo` / `Escritorio` / `Apagada`)
  4. **Laura IA** (`Activa` / `Apagada · VRAM libre`)
  5. **Ambiente Elysium** (`Sonando` / `Silencio`)
  6. **Sonidos de interfaz** (`Activos` / `Silenciados`)
- Fila inferior separada (2 módulos anchos):
  - **Modo juego** (ir al escritorio manteniendo rendimiento)
  - **Salir de Elysium** (restaurar sistema completo, acento de peligro en foco)

### G. `MusicHud` — Mini-reproductor en juego (`LB + ↓`)
- Ventana flotante arriba a la derecha (`width: 410`, `margin: 36/40`, click-through fuera, `padGrab` mientras está abierta, autocierre a los 6 s).
- **Orden compacto vertical** (sin huecos grandes entre Cava y controles):
  1. Cabecera: carátula `64×64` + etiqueta `LB + ↓ · SPOTIFY <DISP> · VOL <N>%` + título + artista.
  2. **Espectro `Cava` compacto** (`height: 22px`, 24 barras, pegado al bloque de transporte).
  3. **Controles clásicos centrados** (`⏮ · ⏯ · ⏭ · 🔀`) — clicables con ratón.
  4. Línea fina de pistas de mando (**sin `X ♥`**):
     - **`A`** Pausa / Reanudar
     - **`LB/RB`** Pista anterior / siguiente
     - **`X`** Aleatorio (on/off)
     - **`↑↓`** Volumen
     - **`B`** Cerrar
  5. Barra de tiempo restante (`2.5px`) al pie.

---

## 5. Tabla maestra de controles de mando (sin duplicidades)

| Pantalla / Zona | `←` / `→` | `↑` / `↓` | `A` | `B` | `X` | `Y` | `LB` / `RB` |
|---|---|---|---|---|---|---|---|
| **Juegos** | Cambiar juego | — | Jugar | Salir (2x) | Laura en juego | Más info | Música / Sistema |
| **Más información** | — | Elegir fila | Ejecutar fila | Cerrar info | — | Cerrar info | — |
| **Música · Reproductor** | `→` a Playlists | — | Play / Pausa | Volver a Juegos | Aleatorio | — | Juegos / Sistema |
| **Música · Playlists** | Mover (izq en col 0 → Reproductor) | Mover fila | Abrir canciones | Volver a Juegos | Desde el inicio | Aleatorio | Juegos / Sistema |
| **Dentro de Playlist** | — | Mover pista | Reproducir pista | Volver a Playlists | Desde el inicio | Aleatorio | Saltar 8 pistas |
| **Sistema** | Mover módulo | Mover fila | Cambiar / Abrir audio | Volver a Juegos | — | — | Juegos / Música |
| **AudioOutputMenu** | — | Elegir salida | Usar y guardar | Cerrar | Actualizar lista | — | — |
| **MusicHud (en juego)** | — | Volumen +/- | Play / Pausa | Cerrar | Aleatorio | — | Pista ant / sig |

---

## 6. Decisiones abiertas antes de escribir QML

1. **Catálogo de juegos:** extraer `games` a `~/.config/elysium/games.json` para añadir juegos sin editar QML.
2. **Orden `X`/`Y` en Playlists:** confirmar si se queda `X` = Desde el inicio / `Y` = Aleatorio (propuesto aquí) o al revés.
3. **Visor de logs en `Más información`:** elegir si al pulsar `A` en *Diagnóstico y errores* se abre un overlay de lectura dentro de Elysium (filtrado a `ERROR`/`WARN`) o un terminal.
4. **`Cava` en `MusicHud`:** confirmar que solo se active durante los 6 s en que el HUD está abierto encima del juego (para no consumir CPU durante la partida).
5. **Pantalla de apoyo (`ElysiumCompanion.qml`):** confirmar si también lleva selector rápido de audio cuando juegas en la tele.

## 7. Archivos QML a tocar en la implementación

- `configs/quickshell/caelestia/modules/elysium/PadGlyph.qml` (versión sólida v2 + flechas vectoriales)
- `configs/quickshell/caelestia/modules/elysium/Elysium.qml` (estado `activeWorld`, `playPlaylistFromStart`, lectura real de tamaño/logs de Longshot, toggle de `shuffle` en `MusicHud`)
- `configs/quickshell/caelestia/modules/elysium/ElysiumConsole.qml` (barra superior con píldora deslizante + carrusel de 3 mundos: `Juegos`, `Música`, `Sistema` + integración de `GameInfoView`)
- `configs/quickshell/caelestia/modules/elysium/GameInfoView.qml` *(nuevo)*
- `configs/quickshell/caelestia/modules/elysium/SpotifyLibrary.qml` (adaptado como contenido del mundo `Música`: reproductor + `Cava` + controles clásicos + cuadrícula 3×3 + vista interior de playlist con `--desde-inicio` y `--aleatorio`)
- `configs/quickshell/caelestia/modules/elysium/MusicHud.qml` (nuevo diseño compacto con `Cava`, transporte clásico y `X` = Aleatorio en lugar de Me gusta)
