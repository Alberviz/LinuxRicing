# Exploración del menú de arranque integrado

Punto de retomada, 2026-12-16. Lo instalado en el portátil sigue siendo el tema de `configs/refind/tema`.

## Qué pidió Alberto

- Las esferas no cuadran con el fondo: todo tiene que sentirse uno.
- Mucho brainstorming, varias alternativas y un mockup HTML abierto en su navegador para dar feedback. Una idea suya: otro ángulo de Gargantua y las opciones apoyadas en el disco.

## Conceptos (`conceptos.py`)

| Nombre | Idea |
|---|---|
| surco | Cuatro lunas abren surco en el disco y proyectan sombra |
| escrito | Los nombres están escritos en el gas del disco |
| monolitos | Cuatro losas de pie sobre el disco, a contraluz |
| eclipses | Los símbolos tapan la luz del disco |
| trazo | Solo el anillo de fotones, con cuatro perlas de luz |
| marea | Los símbolos sobre el horizonte de un mar que refleja Gargantua |

## Límites de rEFInd

- Imágenes fijas, sin animación.
- Opciones en una fila: centros en x = 384, 768, 1152 y 1536, y = 540. Cada una solo puede encender su cuadro de 334 px.
- Herramientas centradas en y = 744 + casilla / 2, separadas casilla + 8.
- Encendido distinto por opción: el icono lleva una copia opaca del fondo con transparencia donde debe verse la luz, y la imagen de selección es de un solo color cálido. Deducido del código fuente de rEFInd 0.14.2, sin probar en la VM.

## Cómo seguir

1. `python3 conceptos.py --fino` genera `img/` (fondo y cuatro luces por concepto). Sin `--fino` es más rápido.
2. La segunda ronda está renderizada en `img/` y vista en miniatura. Los más integrados: surco, eclipses y monolitos. Por pulir: en marea el reflejo sigue irregular y las herramientas lo pisan; en monolitos las herramientas quedan muy separadas.
3. Falta el visor HTML: pantalla completa, flechas para moverse por las opciones y teclas 1-6 para cambiar de concepto. Abrirlo en el navegador de Alberto.
4. Con su elección, llevarlo a `tools/refind-tema.py`, probarlo en la VM e instalarlo.
