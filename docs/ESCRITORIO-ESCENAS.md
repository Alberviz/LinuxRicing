# Escenas del escritorio

Una **escena** convierte un fondo de pantalla concreto en un escritorio vivo: reloj, lo siguiente de la agenda, el día,
el foco, la música, la batería de los periféricos y lo que queda de las cuentas de IA, colocados y teñidos para que
parezcan parte de la imagen y no widgets encima.

Solo se ven en el modo **Escritorio** (ver [ESCRITORIO-MODOS.md](ESCRITORIO-MODOS.md)) y solo si el fondo actual tiene
escena. Sin escena, el modo Escritorio muestra los widgets clásicos. En ahorro de batería o modo juego no se carga nada
ni se consultan datos.

## Cómo funciona

- Cada escena es un JSON en `~/.config/caelestia/escenas/<nombre-del-fondo-sin-extensión>.json`
  (fuente en el repo: `configs/caelestia/escenas/`). `Lady.png` → `Lady.json`; `koi-crema.jpg` → `koi-crema.json`.
- `services/DesktopScenes.qml` mira el fondo actual y carga su JSON. **Vigila el fichero:** al guardarlo, la escena se
  repinta en vivo, sin reiniciar el shell. (Cambios en QML sí exigen el reinicio completo de CLAUDE.md.)
- `modules/background/DesktopScene.qml` es el único renderizador: aplica el tema y crea un bloque por entrada de
  `blocks` con `SceneBlock.qml`, que elige el componente según `type`.
- `services/DesktopData.qml` trae los datos (Olimpo: agenda, foco, uso, tiempo; `mchose-battery`; UPower para el
  mando; MPRIS para la música) cada 2 min, solo mientras hay escena visible.
- `widgets/escritorio-accion` hace los clics: abrir Olimpo en una ruta, abrir Google Maps, música.

Lienzo fijo de **1920 × 1080**; en otras resoluciones se escala entero.

## Formato

```json
{
  "wallpaper": "koi-crema.jpg",
  "theme": { "ink": "#4a4337", "accent": "#d9663f", "hot": "#b8432a", "display": "Noto Serif Display" },
  "blocks": [
    { "type": "clock", "x": 540, "y": 40, "size": 180, "weight": 700 },
    { "type": "stack", "x": 130, "y": 440, "w": 470, "spacing": 30, "items": [
      { "type": "next", "titleSize": 56 },
      { "type": "day", "maxRows": 4 }
    ]},
    { "type": "focus", "right": 92, "y": 96, "w": 470 }
  ]
}
```

**Tema** (`theme`): `ink` (texto principal; de él salen el atenuado al 62 % y el tenue al 32 %), `accent` (etiquetas,
cuenta atrás, enlaces al pasar el ratón), `hot` (avisos: batería baja, tareas atrasadas), `sans` / `mono` / `display`
(familias; por defecto Geist, Geist Mono, Geist Mono) y `skew` (inclinación de los segmentos, `-0.325` ≈ 18°).

**Colocación** (todas las entradas): `x`, `right` (distancia al borde derecho) o `cx` (centro horizontal); `y` o
`bottom` (distancia al borde inferior); `w` (ancho). `theme` dentro de un bloque sobrescribe el tema solo para él (útil
en fondos de dos tonos, como el Fuji: tinta oscura en el cielo y clara sobre la falda). `cy` centra en vertical. El resto
de claves se pasan tal cual como propiedades del componente.

**Primer plano:** una escena puede declarar `"foreground": "<fichero.png>"` (relativo a la carpeta de escenas): una imagen
de 1920 × 1080 con transparencia que se pinta encima de los bloques con `"behind": true` y debajo del resto. Así el reloj
queda detrás de las montañas. Se genera con `tools/escena-recorte.py` (ver «Receta»).

| `type` | Qué es | Propiedades útiles |
|---|---|---|
| `clock` | Hora con dos puntos que parpadean | `size`, `family`, `weight`, `tracking`, `blink`, `color`, `glow`, `glowBlur`, `glowOpacity` |
| `ring` | Aro del día: arco recorrido, marcas y etiquetas de los eventos (el siguiente, grande y con «en N min») y punto del ahora | `cx`, `cy`, `r`, `fromHour`, `toHour`, `startAngle`, `endAngle`, `core`, `glow`, `markFill`, `markEdge`, `labelAccent`, `lineWidth`, `labelSize`, `nextSize`, `labelGap` |
| `devices` | Batería en una sola fila («Casco 80 %  Ratón —  Mando 55 %») | `size`, `valueSize`, `gap` |
| `date` | Fecha y tiempo («JUE 10 DIC · 3° NUBLADO») | `size`, `tracking`, `weather`, `upper`, `format`, `color` |
| `next` | Lo siguiente: título, «en 19 min», hora y lugar, barra de cuenta atrás | `label`, `titleSize`, `titleWeight`, `titleFamily`, `upper`, `etaSize`, `etaColor` |
| `countdown` | Solo la barra de cuenta atrás | `count`, `fill` |
| `day` | Eventos de hoy (ventana alrededor del siguiente) | `label`, `maxRows`, `rowHeight`, `size`, `timeWidth`, `upper` |
| `focus` | Tareas del foco con días de retraso | `label`, `rowHeight`, `size`, `indexWidth` |
| `music` | Carátula, canción, progreso | `coverSize`, `showLabel` |
| `battery` | Casco, ratón y mando (apagados en gris) | `label`, `size`, `nameWidth`, `valueWidth`, `barHeight`, `spacing` |
| `ai` | Lo que queda de cada cuenta de IA | igual que `battery` + `showSub` |
| `label` | Rótulo suelto con filete | `text`, `color`, `rule` |
| `line` | Conector horizontal con punto | `dot`: `left` / `right` / `none` |
| `stack` | Columna que apila `items` | `items`, `spacing` |
| `space` | Hueco dentro de un `stack` | `h` |

## Interacción

- **Título de lo siguiente / filas de Hoy** → Olimpo en la agenda.
- **Lugar** → Google Maps con la dirección completa del evento.
- **Tareas del foco** → Olimpo abierto en esa tarea (`#/tarea/<id>`).
- **Música** → clic: reproducir/pausar; si Spotify no está abierto, lo arranca en el workspace especial de música
  sin mostrarlo y reanuda lo último. Clic derecho: siguiente canción.
- Todo lo clicable cambia a `accent` al pasar el ratón.

Abrir Olimpo cuando ya está abierto crea una segunda ventana: la PWA aún no declara `launch_handler`
(`navigate-existing`) en su manifiesto.

## Receta para una escena nueva

1. **Mira el fondo** a 1920 × 1080 (si no tiene esa proporción, recórtalo como lo hace el fondo: centrado, «cover»).
   Marca las **zonas vacías** de verdad: sin trazos, sin caras, sin detalle. Los trazos que cruzan el texto lo
   arruinan aunque haya «hueco».
2. **Paleta de la imagen**: `ink` = el color de la tinta o del elemento más legible del cuadro; `accent` = el color
   protagonista (el coral del koi, el turquesa de Lady); `hot` = una versión más intensa para avisos.
3. **Tipografía con intención**: Geist / Geist Mono para lo técnico o futurista; Noto Serif Display para lo pictórico
   o japonés. Grande y con peso: se tiene que leer de un vistazo.
4. Escribe el JSON en `configs/caelestia/escenas/`, cópialo a `~/.config/caelestia/escenas/`, pon el fondo
   (`caelestia wallpaper -f <ruta>`) y el modo Escritorio (`qs -c caelestia ipc call desktop setMode escritorio`).
5. **Si quieres profundidad** (reloj detrás del paisaje): `tools/escena-recorte.py <fondo> <salida.png> --fila F
   --umbral U [--ventana 8] [--x0 X --x1 X] [--sentido oscuro|claro|ambos] [--suavizado 9]` baja por cada columna desde
   la fila `F` hasta que la luminancia se sale `U` del rango de las `ventana` filas anteriores y deja opaco lo de debajo,
   con el borde suavizado. `--sentido` dice hacia dónde cuenta el salto: `oscuro` (por defecto; los brillos, como un aro
   de neón, no cuentan), `claro`, o `ambos` cuando el primer plano mezcla zonas más claras y más oscuras que el cielo
   (una cumbre nevada con laderas en sombra). Si queda algún pico suelto (una mota en el cielo), sube `--suavizado`.
   Ejemplos: `purple-circle-mountain` usa `--fila 330 --umbral 5 --ventana 8 --x0 560 --x1 1360`; `fuji-monocromo` usa
   `--fila 200 --umbral 6 --sentido ambos --suavizado 31`, con el reloj (`behind`) centrado en la cumbre para que la
   montaña tape un tercio de las cifras. El PNG va junto al JSON.
6. **Captura y revisa** (`grim -o eDP-2 captura.png` con un workspace vacío delante): nada tapando la figura, nada
   cortado, ningún trazo de la imagen cruzando texto. Ajusta el JSON y el cambio se ve al momento.

## Editor visual

`tools/escritorio-editor/` incluye un editor web de escenas (Deno, sin dependencias):

```bash
HOSTS=127.0.0.1 PORT=8780 deno run --allow-net --allow-read --allow-write --allow-run --allow-env tools/escritorio-editor/server.ts
```

Abre `http://127.0.0.1:8780/escenas`. Elige el fondo arriba (los que ya tienen escena lo indican; «Crear escena» parte de
una plantilla mínima). El lienzo de 1920 × 1080 dibuja los bloques con los datos reales (agenda, foco, uso, batería, música),
el tema y las fuentes de la escena.

- **Arrastrar** mueve el bloque (conserva el anclaje `right` / `bottom` si lo usa); el asa del borde cambia `w`. Ajuste a
  8 px y a bordes/centros de otros bloques (Alt lo desactiva). Flechas: 1 px (Mayús: 10 px). Supr borra; Ctrl+Z deshace.
- **Panel derecho:** lista de bloques y botón «Añadir»; propiedades del bloque seleccionado (los campos vacíos usan el valor
  por defecto y se quitan del JSON; en `stack`, los `items` se editan como JSON); tema (`ink`, `accent`, `hot`, familias,
  `skew`) con una paleta sugerida extraída del fondo.
- **Guardado automático** (400 ms después de cada cambio): `PUT /api/escenas/<fondo>` escribe de forma atómica el JSON en
  `~/.config/caelestia/escenas/` y en `configs/caelestia/escenas/` del repo, así que el escritorio real se repinta mientras
  arrastras. `GET /api/escenas` lista las escenas existentes.
- Si no suena ninguna canción, el bloque `music` se dibuja con una canción de ejemplo para poder componer con su altura real.

## Componentes

Todos en `configs/quickshell/caelestia/modules/background/`: `DesktopScene`, `SceneBlock`, `SceneTheme`, `SceneStack`,
`SceneSpace`, `SceneLine`, `SceneLabel`, `SceneSegments`, `SceneClock`, `SceneDate`, `SceneNext`, `SceneCountdown`,
`SceneDayList`, `SceneFocusList`, `SceneGauge`, `SceneGaugeList`, `SceneDevices`, `SceneRing`, `SceneMusic`, `SceneLink`. Para un tipo de bloque
nuevo: crea `Scene<Algo>.qml` con `required property SceneTheme theme`, regístralo en el mapa `files` de
`SceneBlock.qml` y documéntalo en la tabla de arriba. Toda animación ligada a `visible` (regla de CLAUDE.md); los latidos
continuos, con `Timer` a pocos fps y no con animaciones a 60 fps (el del aro a 60 fps costaba ~15 % de CPU; a 10 fps, ~2,5 %).
La zona clicable de la escena es el lienzo entero: está en la capa de debajo de las ventanas, así que no tapa nada.
