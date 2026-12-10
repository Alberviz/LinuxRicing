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

**Colocación** (todas las entradas): `x` o `right` (distancia al borde derecho), `y` o `bottom` (distancia al borde
inferior), `w` (ancho). El resto de claves se pasan tal cual como propiedades del componente.

| `type` | Qué es | Propiedades útiles |
|---|---|---|
| `clock` | Hora con dos puntos que parpadean | `size`, `family`, `weight`, `tracking`, `blink`, `color` |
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
5. **Captura y revisa** (`grim -o eDP-2 captura.png` con un workspace vacío delante): nada tapando la figura, nada
   cortado, ningún trazo de la imagen cruzando texto. Ajusta el JSON y el cambio se ve al momento.

## Componentes

Todos en `configs/quickshell/caelestia/modules/background/`: `DesktopScene`, `SceneBlock`, `SceneTheme`, `SceneStack`,
`SceneSpace`, `SceneLine`, `SceneLabel`, `SceneSegments`, `SceneClock`, `SceneDate`, `SceneNext`, `SceneCountdown`,
`SceneDayList`, `SceneFocusList`, `SceneGauge`, `SceneGaugeList`, `SceneMusic`, `SceneLink`. Para un tipo de bloque
nuevo: crea `Scene<Algo>.qml` con `required property SceneTheme theme`, regístralo en el mapa `files` de
`SceneBlock.qml` y documéntalo en la tabla de arriba. Toda animación ligada a `visible` (regla de CLAUDE.md).
