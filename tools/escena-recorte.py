#!/usr/bin/env python3
import argparse
import numpy as np
from PIL import Image, ImageFilter, ImageOps

W, H = 1920, 1080


def cargar(ruta):
    im = Image.open(ruta).convert("RGB")
    return ImageOps.fit(im, (W, H), Image.LANCZOS)


def borde_por_columna(lum, fila, umbral, ventana, sentido):
    borde = np.full(W, H, dtype=np.float32)
    vivo = np.ones(W, dtype=bool)
    for y in range(fila + ventana, H):
        previas = lum[y - ventana:y]
        oscuro = previas.min(axis=0) - lum[y] > umbral
        claro = lum[y] - previas.max(axis=0) > umbral
        salto = {"oscuro": oscuro, "claro": claro, "ambos": oscuro | claro}[sentido]
        golpe = vivo & salto
        borde[golpe] = y - ventana / 2
        vivo &= ~golpe
        if not vivo.any():
            break
    return borde


def suavizar(borde, ancho):
    if ancho <= 1:
        return borde
    pad = ancho // 2
    p = np.pad(borde, pad, mode="edge")
    ventanas = np.lib.stride_tricks.sliding_window_view(p, ancho)
    mediana = np.median(ventanas, axis=1)
    k = np.exp(-0.5 * (np.arange(-pad, pad + 1) / (ancho / 4)) ** 2)
    k /= k.sum()
    return np.convolve(np.pad(mediana, pad, mode="edge"), k, mode="valid")


def main():
    ap = argparse.ArgumentParser(description="Genera la capa de primer plano (PNG con transparencia) de un fondo para las escenas del escritorio.")
    ap.add_argument("fondo")
    ap.add_argument("salida")
    ap.add_argument("--fila", type=int, required=True, help="fila (px, lienzo 1920x1080) donde empieza el cielo en cada columna")
    ap.add_argument("--umbral", type=float, default=14.0, help="caída de luminancia (0-255) respecto al cielo a partir de la cual empieza el primer plano")
    ap.add_argument("--x0", type=int, default=0, help="primera columna con primer plano")
    ap.add_argument("--x1", type=int, default=W, help="columna final (exclusiva)")
    ap.add_argument("--sentido", choices=["oscuro", "claro", "ambos"], default="oscuro", help="si el primer plano es más oscuro que el cielo, más claro, o ambos (una cumbre nevada con laderas en sombra); con un solo sentido se ignoran los brillos del contrario, como un aro de neón")
    ap.add_argument("--ventana", type=int, default=8, help="filas hacia arriba con las que se compara cada píxel (un degradado lento del cielo no cuenta como borde)")
    ap.add_argument("--suavizado", type=int, default=9, help="ancho (columnas) del suavizado del borde")
    ap.add_argument("--difuminado", type=float, default=1.0, help="radio del desenfoque final del borde")
    a = ap.parse_args()

    img = cargar(a.fondo)
    lum = np.asarray(img.convert("L")).astype(np.float32)
    borde = suavizar(borde_por_columna(lum, a.fila, a.umbral, a.ventana, a.sentido), a.suavizado)
    filas = np.arange(H, dtype=np.float32)[:, None]
    alfa = np.clip(filas - borde[None, :] + 0.5, 0, 1)
    alfa[:, : max(a.x0, 0)] = 0
    alfa[:, min(a.x1, W):] = 0
    mascara = Image.fromarray((alfa * 255).astype(np.uint8))
    if a.difuminado > 0:
        mascara = mascara.filter(ImageFilter.GaussianBlur(a.difuminado))
    img.putalpha(mascara)
    img.save(a.salida)
    cubierto = float((np.asarray(mascara) > 127).mean())
    print(f"{a.salida}: {cubierto:.1%} del lienzo es primer plano")


if __name__ == "__main__":
    main()
