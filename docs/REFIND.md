# Arranque: rEFInd con el tema Gargantua

rEFInd es el menú de arranque del portátil desde el 2026-12-16. Limine sigue instalado, actualizado y firmado: es el
respaldo y el menú de «Rescate».

![Menú](../configs/refind/vista.webp)

## Las entradas

| Entrada | Qué hace | Por qué así |
|---|---|---|
| **CachyOS** | Arranca `linux-cachyos` directamente. Con `Tab` salen LTS y «mostrando mensajes» | Es el de por defecto, a los 8 s |
| **Rendimiento** | El mismo kernel que CachyOS con `linuxricing.gpu=nvidia` | La NVIDIA pasa a gráfica principal |
| **Juegos EAC** | Reinicia y entra por la entrada UEFI «CachyOS EAC» | EAC exige una cadena firmada solo por CachyOS; un gestor firmado con la clave propia en medio la invalida |
| **Windows** | Reinicia y entra por la entrada UEFI de Windows | Windows tiene BitLocker: lanzarlo desde otro gestor cambia las medidas del TPM y pide la clave de recuperación |
| **Rescate** | Abre Limine | Ahí están LTS, los fallback y las instantáneas de snapper, que Limine ya mantiene |

Abajo: ajustes de la UEFI, reiniciar y apagar.

## Órdenes

```bash
sudo refind-sync limine     # volver a Limine como primero
sudo refind-sync activar    # volver a rEFInd como primero
sudo refind-sync estado     # orden UEFI y firmas
sudo refind-sync            # regenerar y firmar si algo cambió
sudo refind-sync proxima rendimiento   # próximo arranque directo a Rendimiento (se limpia al arrancar Linux)
sudo refind-sync proxima limpiar       # cancelar arranque puntual
```

Si el portátil no llegara a Linux: en el menú de arranque del firmware (F12 en Lenovo) sigue la entrada «Limine».

## Piezas

- `configs/refind/tema.json`: los datos del tema (paleta, agujero, mar, símbolos, entradas, herramientas, espera).
- `tools/refind-tema.py`: genera las imágenes de `configs/refind/tema/`. El agujero negro sale de integrar geodésicas de
  Schwarzschild; no hay ninguna imagen de terceros. Necesita numpy, Pillow, `rsvg-convert` y la fuente Geist.
- `configs/system/refind-sync` → `/usr/local/bin/`: copia el tema a la ESP, firma rEFInd, genera `refind.conf` y
  gestiona el orden UEFI. Rutas y parámetros del kernel se leen de `/boot/limine.conf`, y los números de EAC y Windows
  de `efibootmgr`: no hay nada que mantener a mano. `/boot/EFI/refind/refind.conf` no se edita, se regenera.
- `configs/refind/instalar.sh`: lo que ejecuta `install.sh` al marcar «Menú de arranque rEFInd».
- `widgets/tests/test_refind_sync.py`: tests de la configuración generada.

## Actualizaciones

- **rEFInd:** el hook de pacman `95-refind-sync.hook` firma la copia nueva, comprueba la firma y solo entonces sustituye
  la anterior.
- **Kernels y parámetros:** `/etc/boot/hooks/post.d/95-refind-sync` se ejecuta cada vez que Limine cambia algo. La ruta
  del kernel no cambia entre versiones y lo firma el hook de sbctl de mkinitcpio.

## Secure Boot

- rEFInd y los kernels `linux-cachyos` y LTS van firmados con la clave de sbctl. No hacen falta drivers de rEFInd: el
  kernel está en la ESP (FAT).
- `sbctl verify` marca con ✗ `linux-cachyos-eac/vmlinuz` y `cachyos-eac/systemd-bootx64.efi`. **Es lo correcto**:
  los firma CachyOS y su certificado está en la `db`. Firmarlos con sbctl rompe Easy Anti-Cheat.

## El tema: Marea

Gargantua sobre un mar en calma. Los símbolos se apoyan en la orilla y el agua los refleja junto al agujero negro. El
elegido se enciende, y su reflejo con él.

- **Todo es una sola imagen.** `fondo.png` es la escena sin símbolos. Cada icono es el trozo de escena con su símbolo.
- **Cómo se enciende cada uno a su manera.** rEFInd solo sabe poner la misma imagen de selección debajo de cualquier
  icono. Aquí esa imagen es un color cálido liso, y la transparencia de cada icono decide por dónde asoma y cuánto.
- **Los bordes del icono se funden a transparente** fuera de la zona que cubre la selección. Por eso, al pulsar `Tab`, el
  icono suelto sobre negro no enseña un recuadro.
- **El agua** suma 56 olas en perspectiva: las que el píxel distingue deforman el reflejo y las demás lo difuminan. Lo
  lejano se refleja respecto al horizonte (`mar.horizonte`) y los símbolos respecto a su base (`mar.orilla`).
  `mar.oleaje` regula cuánto se mueve; `mar.reflejo` y `mar.reflejo_encendido`, cuánto brillan los reflejos.

### Cambiarlo

1. Edita `tema.json`.
2. `python3 tools/refind-tema.py --maqueta /tmp/vista.png --elegido 0` regenera todo (cerca de un minuto) y monta una vista
   previa idéntica a lo que dibuja rEFInd. `--rapido` baja la calidad del agujero; `--solo maqueta` no regenera nada.
3. `bash configs/refind/instalar.sh`.

rEFInd centra la fila de iconos en la pantalla: cada casilla mide 9/8 del icono, con 8 px entre casillas, y las
herramientas van 16 px por debajo. La escena se construye sobre esas posiciones (`Casillas`), así que cambiar el tamaño de
los iconos o el número de entradas obliga a regenerarla. Los nombres van dibujados en el fondo: si una entrada
desaparece, hay que quitarla también de `tema.json` y regenerar. rEFInd no admite animaciones.

## Rarezas de rEFInd 0.14.2

- Los iconos grandes deben cumplir `ancho // ((big_icon_size * 9 // 8) + 8) - 1 >= len(mundos)` (fórmula real del binario rEFInd 0.14.2); con 5 entradas en 1920 px el máximo es `278` y se usa `276` para que salgan todas a la vez.
- `showtools` no borra la lista de fábrica en el binario empaquetado: sobran iconos si no se llenan los 12 huecos. Se
  rellenan con `gdisk`, que no se dibuja si no existe.
- Las entradas `firmware_bootnum` pintan siempre la insignia `vol_efi`, aunque se oculten las insignias:
  `vol_efi.png` es transparente a propósito.
- El submenú (`Tab`) conserva textos en inglés y la fuente solo admite ASCII.
- No declares dos `icon` en una entrada con submenús: rEFInd libera el primero y el submenú lo sigue usando.

## Verificado

El 2026-12-16 en QEMU con OVMF y Secure Boot, con los certificados y los ficheros reales: menú, submenú, arranque
automático, CachyOS hasta esperar el disco raíz, EAC por el firmware y Limine desde Rescate. Windows no se puede probar en la
máquina virtual.

El tema Marea, el mismo día en QEMU (sin Secure Boot, con ficheros de relleno en lugar de los kernels): la captura del menú
es idéntica píxel a píxel a la de `--maqueta`. En el portátil real se ha entrado en Juegos EAC desde el tema anterior.
