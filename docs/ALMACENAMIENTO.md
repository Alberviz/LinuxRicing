# Almacenamiento

Cómo están repartidos los dos discos, qué se limpia solo y cómo diagnosticar cuando se llenan.

## Discos

| Disco | Partición btrfs | Contenido |
| --- | --- | --- |
| Force MP510 (224 GB) | `/dev/nvme0n1p2` | Sistema y `/home`; `/boot` aparte (4 GB) |
| Micron (512 GB) | `/dev/nvme1n1p5`, etiqueta `datos` (200 GB) | `proyectos`, `Games`, `apps`, `.cache`, flatpak de usuario, `.espressif`, Visual Paradigm |

El resto del Micron es Windows.

## Qué no se toca

- **Swap de 16 GB** (`/swap/swapfile`): la usa la hibernación (`suspend-then-hibernate` y batería crítica).
- **Longshot** (`~/Games/Longshot`), **MATLAB** (`/usr/local/MATLAB`), grabaciones y voces de `~/.omnivoice`.

## Fotos del sistema (snapper)

Solo cubren `/`, no `/home`. Se conservan 5 (`NUMBER_LIMIT=5`, `NUMBER_LIMIT_IMPORTANT=2`). Una foto retiene
todo lo que luego se borra o se actualiza, así que lo que cambia mucho no puede vivir dentro de `/`.

`/var/lib/docker` y `/var/lib/containerd` son subvolúmenes propios (`@docker`, `@containerd`, montados en
`/etc/fstab`) para que las imágenes no entren en las fotos.

## Mantenimiento automático

| Qué | Cuándo |
| --- | --- |
| `limpieza-disco.timer` (usuario) | Semanal |
| `paccache.timer` (deja 1 versión de cada paquete) | Semanal |
| `fstrim.timer` | Semanal |
| `btrfs-scrub@-.timer`, `btrfs-scrub@mnt-datos.timer` | Mensual |
| `snapper-cleanup.timer` | Cada hora |

### limpieza-disco

`widgets/limpieza-disco`, instalado en `~/.local/bin`. Borra solo lo que se regenera sin conexión o es caché sin uso:

- `.next` de proyectos sin cambios en 14 días; si el proyecto está activo y pasa de 5 GB, solo su caché.
- Compilaciones de Rust sin cambios en 14 días (conserva `bundle` y los binarios).
- `pnpm store prune`, `uv cache prune`, caché de npm si pasa de 2 GB, caché de build de Docker (si está arrancado).
- Temporales viejos de Chromium headless, `yay` y audio decodificado de earshot.

Se salta cualquier proyecto con un proceso abierto dentro. No borra `node_modules` ni entornos de Python (volver a
bajarlos gasta datos). Avisa con una notificación si un disco pasa del 85 %.

```bash
limpieza-disco --simular
journalctl --user -u limpieza-disco
```

## Si vuelve a llenarse

```bash
df -h / /mnt/datos
sudo du -xh --max-depth=2 /var /usr | sort -rh | head
du -xh --max-depth=2 ~ | sort -rh | head -30
du -h --max-depth=3 /mnt/datos | sort -rh | head -30
btrfs filesystem du -s <carpeta>
sudo snapper -c root list
```

`du` cuenta varias veces lo que btrfs comparte entre copias (cachés de `uv`, entornos de Python); la columna
`Exclusive` de `btrfs filesystem du` es lo que se libera de verdad. Los modelos de HuggingFace guardan los ficheros
grandes en `hub/blobs`: borrar solo la carpeta del modelo no libera nada.
