# Arranque: rEFInd con el tema Gargantua

rEFInd es el menú de arranque del portátil desde el 2026-12-16. Limine sigue instalado, actualizado y firmado: es el
respaldo y el menú de «Rescate».

![Menú](../configs/refind/vista.webp)

## Las entradas

| Mundo | Qué hace | Por qué así |
|---|---|---|
| **CachyOS** | Arranca `linux-cachyos` directamente. Con `Tab` salen LTS y «mostrando mensajes» | Es el de por defecto, a los 8 s |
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
```

Si el portátil no llegara a Linux: en el menú de arranque del firmware (F12 en Lenovo) sigue la entrada «Limine».

## Piezas

- `configs/refind/tema.json`: los datos del tema (paleta, geometría, mundos, herramientas, espera).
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

## Cambiar el tema

1. Edita `tema.json`.
2. `python3 tools/refind-tema.py --maqueta /tmp/vista.png` regenera todo y monta una vista previa con la misma
   colocación que usa rEFInd. `--solo interfaz` evita recalcular el fondo; `--rapido` baja su calidad.
3. `bash configs/refind/instalar.sh`.

rEFInd centra la fila de iconos en la pantalla: cada casilla mide 9/8 del icono, con 8 px entre casillas, y las
herramientas van 16 px por debajo. El agujero está colocado para que todo eso caiga dentro de la sombra. Los nombres van
dibujados en los iconos porque las etiquetas de rEFInd no se pueden traducir.

## Rarezas de rEFInd 0.14.2

- `showtools` no borra la lista de fábrica en el binario empaquetado: sobran iconos si no se llenan los 12 huecos. Se
  rellenan con `gdisk`, que no se dibuja si no existe.
- Las entradas `firmware_bootnum` pintan siempre la insignia `vol_efi`, aunque se oculten las insignias:
  `vol_efi.png` es transparente a propósito.
- El submenú (`Tab`) conserva textos en inglés y la fuente solo admite ASCII.

## Verificado

El 2026-12-16 en QEMU con OVMF y Secure Boot, con los certificados y los ficheros reales: menú, submenú, arranque
automático, CachyOS hasta esperar el disco raíz, EAC por el firmware y Limine desde Rescate. Windows no se puede probar en la
máquina virtual.
