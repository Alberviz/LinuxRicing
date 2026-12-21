#!/usr/bin/env bash
set -euo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SISTEMA="$AQUI/../system"
DATOS=/usr/local/share/refind-gargantua
ACCION=sincronizar
[ -x /usr/local/bin/refind-sync ] || ACCION=activar

sudo pacman -S --needed --noconfirm refind sbctl sbsigntools efibootmgr
sudo install -Dm644 -t "$DATOS/tema" "$AQUI"/tema/*.png
sudo install -Dm644 "$AQUI/tema.json" "$DATOS/tema.json"
sudo install -Dm755 "$SISTEMA/refind-sync" /usr/local/bin/refind-sync
sudo install -Dm644 "$SISTEMA/95-refind-sync.hook" /etc/pacman.d/hooks/95-refind-sync.hook
sudo install -Dm644 "$SISTEMA/refind-proxima-limpiar.service" /etc/systemd/system/refind-proxima-limpiar.service
sudo systemctl enable refind-proxima-limpiar.service
sudo install -d /etc/boot/hooks/post.d
sudo ln -sfn /usr/local/bin/refind-sync /etc/boot/hooks/post.d/95-refind-sync
sudo refind-sync "$ACCION"
