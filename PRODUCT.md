# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

Superficie real: escritorio Linux (Hyprland + Quickshell, config «caelestia», QML). Los mockups se hacen en HTML y luego se portan a QML.

## Users
Un único usuario: Alberto, estudiante en Cracovia (AGH) y desarrollador, que usa este portátil a diario. Ve el escritorio de pasada al cambiar a un workspace vacío y, sobre todo, nada más abrir el portátil: ahí decide con qué ponerse.

## Product Purpose
LinuxRicing es el entorno de escritorio personal de Alberto: shell, fondo, widgets, iluminación RGB, asistentes (Laura) y herramientas. La capa de escritorio tiene que decirle de un vistazo qué toca ahora, mostrar el estado de la máquina y la música, y quitarse de en medio cuando no hace falta.

## Positioning
Todo está conectado con Olimpo, la app personal de Alberto en la Pi: tareas, foco del día, agenda, tiempo, vida, dinero, avisos y uso de IA. Los «dioses» de Olimpo (Hipnos, Asclepio, Deméter, Heracles, Pluto, Las Horas) son su vocabulario. El fondo «Cosmos» es un shader de un sistema solar binario con un agujero negro (Gargantua) en el que cuerpos celestes representan datos vivos.

## Operating Context
- Portátil de 1920×1080 (eDP-2); a veces hay una tele por HDMI.
- Tres modos de escritorio con el cargador puesto: **Cosmos** (shader), **Escritorio** (fondo plano con widgets) y **Limpio** (fondo plano sin nada). Desenchufado hay un solo modo de ultra ahorro: nada visual, solo el wallpaper estático.
- El modo se cambia desde el panel de batería de la barra y con un atajo de teclado.
- Los colores del shell salen de la paleta Material 3 dinámica del wallpaper (Colours.palette).

## Capabilities and Constraints
- Datos disponibles: Olimpo CLI (`olimpo --json hoy|agenda|tiempo|foco|uso|vida`), batería de los periféricos MCHOSE (`mchose-battery --json`), CPU/GPU, tira LED MagicHome, agentes de IA activos y música (MPRIS + cava).
- Contenido elegido por Alberto para los widgets: el día (Olimpo), la máquina y la música. La vida (los dioses) queda fuera de los widgets.
- Sin decidir: qué es el protagonista del primer segundo; se elige viendo variantes en el mockup.
- Rendimiento: nada de animaciones en bucle sin gatear y nada de Canvas con shadowBlur; en batería no se ejecuta nada.

## Brand Commitments
- Cero apariencia de plantilla o de AI slop; nivel de portfolio.
- Gusto visual confirmado (cribado de fondos del 2026-12-10): minimalismo con mucho espacio vacío, monocromo o paleta corta, ilustración de línea, cosmos y noche. Sin anime con personajes.

## Evidence on Hand
Datos reales del día en Olimpo (agenda, foco, tiempo en Cracovia, cuota de IA). No hay que inventar cifras: en los mockups los valores son ilustrativos, salvo los copiados de Olimpo el 2026-12-10.

## Product Principles
1. Un vistazo de 2 segundos: lo primero que se lee responde «con qué me pongo».
2. Restar antes que sumar: cada dato en un solo sitio.
3. Las acciones solo aparecen en hover; en reposo es un cuadro, no un panel.
4. La batería manda: desenchufado no queda nada vivo.

> Inferido y sin confirmar (Alberto dijo que trabajara en autónomo): la redacción de Positioning y de Product Principles.
