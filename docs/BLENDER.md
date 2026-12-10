# Optimización de Blender en Lenovo LOQ (`83GS`)

Configuración y herramientas para que **Blender 5.3** aproveche la **NVIDIA GeForce RTX 4050 Laptop (6 GB VRAM)** sin que la CPU (**Intel Core i5-12600HX**) se dispare a 150–162 W ni roce los 100 °C.

---

## Diagnóstico inicial

1. **Cycles renderizaba en CPU:** en `~/.config/blender/5.3/config/userpref.blend`, `cycles.compute_device_type` estaba en `NONE`, por lo que Cycles ignoraba la RTX 4050 y usaba el procesador.
2. **VRAM saturada antes de abrir escenas:** `ollama` (`llama-server`, ~3,4 GB) y `laura.service` (~650 MB) ocupaban más de 4 GB de los 6 GB totales de la RTX 4050.
3. **GPU capada y CPU desbocada:**
   - `nvidia-powerd.service` estaba deshabilitado, dejando el límite de la RTX 4050 en **55 W** (su máximo en este chasis es **105 W**).
   - El perfil `performance` sube el techo térmico del portátil, pero permite a la CPU picos de hasta **162 W (PL2)** y **95 W (PL1)**, calentando el disipador compartido hasta ~100 °C y quitándole margen térmico a la GPU.

---

## Cambios aplicados

### 1. Dynamic Boost de NVIDIA (`nvidia-powerd`) y servicios de IA desactivados
Servicio habilitado de forma permanente:
```bash
sudo systemctl enable --now nvidia-powerd
```
Permite que la RTX 4050 escale por encima de 55 W (hasta 105 W) cuando la GPU tiene carga y la CPU no consume el presupuesto térmico.

Además, para liberar de forma permanente los ~4 GB de VRAM que consumían en segundo plano, quedaron deshabilitados y detenidos:
```bash
sudo systemctl disable --now ollama
systemctl --user disable --now laura.service
```

### 2. Blender 5.3 con OptiX por defecto
En `~/.config/blender/5.3/config/userpref.blend`:
- `cycles.compute_device_type = 'OPTIX'`
- Dispositivo activo: `NVIDIA GeForce RTX 4050 Laptop GPU` (OPTIX)
- CPU desmarcada en Cycles (evita que la CPU frene los últimos *tiles* de la GPU).

> **Importante por escena:** en cada archivo `.blend` nuevo o existente, asegúrate de que en *Render Properties* esté seleccionado **Device: GPU Compute**.

### 3. Script `modo-blender`
Ubicado en `widgets/modo-blender` e instalado en `~/.local/bin/modo-blender`.

```bash
modo-blender on      # Libera VRAM (Ollama + Laura), activa performance y capa CPU a 45W/65W
modo-blender off     # Restaura perfil previo, límites RAPL originales y Laura
modo-blender toggle  # Alterna entre on y off
modo-blender status  # Muestra perfil, límites RAPL, nvidia-powerd, VRAM y límite de GPU
```

Qué hace `modo-blender on`:
1. Descarga modelos cargados en `ollama` y detiene temporalmente `laura.service` si estaba activa (~4 GB de VRAM recuperados).
2. Cambia el perfil de energía a `performance` para abrir ventiladores y techo térmico de la GPU.
3. Limita la CPU mediante Intel RAPL (`/sys/class/powercap/intel-rapl:0/`) **después** de activar `performance`:
   - `PL1 = 45 W` sostenidos (`constraint_0_power_limit_uw = 45000000`)
   - `PL2 = 65 W` en picos cortos (`constraint_1_power_limit_uw = 65000000`)

Se pueden ajustar los vatios al vuelo sin editar el script:
```bash
BLENDER_CPU_PL1_W=35 BLENDER_CPU_PL2_W=50 modo-blender on
```

---

## Ajustes recomendados dentro de cada proyecto `.blend`

- **Device:** `GPU Compute` en *Render Properties*.
- **Denoise:** `OptiX` en *Viewport* y `OpenImageDenoise` (o `OptiX` para animaciones rápidas) en *Render*; permite usar 64–256 *samples* con resultado limpio.
- **Simplify** (*Render Properties > Simplify*): activarlo mientras trabajas con `Max Subdivision = 1` o `2` y `Texture Limit = 1024` o `2048` en Viewport para no llenar los 6 GB de VRAM.
- **Persistent Data** (*Render Properties > Performance*): activarlo en animaciones o pruebas repetidas para no reenviar geometría y texturas a la GPU en cada fotograma.
- **Light Paths:** si no hay vidrios complejos o cáusticas, reducir *Max Bounces* a `4–6` y desactivar *Reflective/Refractive Caustics*.
