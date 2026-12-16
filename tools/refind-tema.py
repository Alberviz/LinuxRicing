#!/usr/bin/env python3
import argparse
import json
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

REPO = Path(__file__).resolve().parent.parent
BASE = REPO / "configs" / "refind"
B_CRITICO = 3 * np.sqrt(3)


def color(h):
    s = np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    return np.where(s <= 0.04045, s / 12.92, ((s + 0.055) / 1.055) ** 2.4)


def a_srgb(x):
    x = np.clip(x, 0, 1)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - 0.055)


def rampa(t, paradas):
    t = np.clip(t, 0, 1) * (len(paradas) - 1)
    i = np.minimum(t.astype(int), len(paradas) - 2)
    f = (t - i)[..., None]
    p = np.array(paradas)
    return p[i] * (1 - f) + p[i + 1] * f


def desenfoque(img, sigma):
    n = int(min(sigma, 400) * 3)
    k = np.exp(-0.5 * (np.arange(-n, n + 1) / sigma) ** 2)
    k /= k.sum()
    for eje in (0, 1):
        largo = img.shape[eje] + 2 * n
        fk = np.fft.rfft(k, largo)
        forma = [1] * img.ndim
        forma[eje] = -1
        s = np.fft.irfft(np.fft.rfft(img, largo, axis=eje) * fk.reshape(forma), largo, axis=eje)
        img = np.take(s, range(n, n + img.shape[eje]), axis=eje)
    return img


def ruido(x, y, rng, periodo_y=None, celdas=256):
    g = rng.random((celdas, celdas))
    xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    py = periodo_y or celdas
    a = g[xi % celdas, yi % py % celdas]
    b = g[(xi + 1) % celdas, yi % py % celdas]
    c = g[xi % celdas, (yi + 1) % py % celdas]
    d = g[(xi + 1) % celdas, (yi + 1) % py % celdas]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def tabla_orbitas(bmax, nb=9000, nphi=2400):
    cerca = B_CRITICO + np.concatenate([-np.geomspace(1e-6, 1.2, 1500)[::-1], np.geomspace(1e-6, 1.5, 2500)])
    bs = np.unique(np.concatenate([np.linspace(0.02, bmax, nb), cerca]))
    h = 3 * np.pi / nphi
    u, v = np.zeros_like(bs), 1 / bs
    tabla = np.empty((nphi + 1, bs.size), np.float32)
    tabla[0] = 0
    vivo = np.ones(bs.size, bool)
    f = lambda a: -a + 3 * a * a
    for i in range(1, nphi + 1):
        k1u, k1v = v, f(u)
        k2u, k2v = v + h / 2 * k1v, f(u + h / 2 * k1u)
        k3u, k3v = v + h / 2 * k2v, f(u + h / 2 * k2u)
        k4u, k4v = v + h * k3v, f(u + h * k3u)
        u = np.where(vivo, u + h / 6 * (k1u + 2 * k2u + 2 * k3u + k4u), u)
        v = np.where(vivo, v + h / 6 * (k1v + 2 * k2v + 2 * k3v + k4v), v)
        vivo &= (u < 0.5) & (u > -1e-3)
        tabla[i] = np.where(vivo, u, np.nan)
    return bs, tabla, h


def consulta(bs, tabla, h, b, phi):
    j = np.clip(np.searchsorted(bs, b) - 1, 0, bs.size - 2)
    fb = np.clip((b - bs[j]) / (bs[j + 1] - bs[j]), 0, 1)
    p = np.clip(phi / h, 0, tabla.shape[0] - 1.001)
    i = p.astype(int)
    fp = p - i
    return ((tabla[i, j] * (1 - fb) + tabla[i, j + 1] * fb) * (1 - fp)
            + (tabla[i + 1, j] * (1 - fb) + tabla[i + 1, j + 1] * fb) * fp)


def disco(r, ang, cfg, rng_semilla, orden):
    ri, re = cfg["disco_interior"], cfg["disco_exterior"]
    rng = np.random.default_rng(rng_semilla)
    t = np.clip((r - ri) / (re - ri), 0, 1)
    giro = ang / (2 * np.pi) + 2.2 * np.log(r / ri)
    vetas = np.zeros_like(r)
    for frec, vueltas, peso in ((5, 7, .30), (14, 11, .28), (38, 17, .24), (95, 23, .18)):
        vetas += peso * ruido(np.log(r) * frec * 2.2 + 40, (giro % 1) * vueltas, rng, vueltas)
    vetas = np.clip((vetas - 0.5) * 2.3 + 0.5, 0, 1)
    borde_int = np.clip((r - ri) / 0.35, 0, 1)
    borde_ext = np.clip((re - r) / (re - ri) / 0.62, 0, 1) ** 1.5
    emision = (cfg["brillo"] * np.exp(-9.5 * t) + 0.045 * (1 - t)) * borde_int * borde_ext
    emision *= 0.30 + 1.25 * vetas
    opacidad = borde_int * np.clip(borde_ext * 1.5, 0, 1) * (0.50 + 0.5 * vetas)
    doppler = (1 - 0.42 * np.sin(ang) * np.sqrt(1 / r) * 2.0) ** 2.2
    calor = np.clip(1.06 - 1.05 * t ** 0.62 + 0.42 * (vetas - 0.5), 0, 1)
    if orden:
        emision = emision * 1.15
    return emision * doppler, opacidad, calor


def fondo(cfg, ss=2):
    ancho, alto = cfg["pantalla"]
    a = cfg["agujero"]
    esc = B_CRITICO / a["sombra"]
    paradas = [color(c) for c in cfg["paleta"]["rampa"]]
    xs = (np.arange(ancho * ss) + 0.5) / ss - a["cx"]
    ys = a["cy"] - (np.arange(alto * ss) + 0.5) / ss
    bmax = np.hypot(max(a["cx"], ancho - a["cx"]), max(a["cy"], alto - a["cy"])) * esc * 1.02
    bs, tabla, h = tabla_orbitas(bmax)
    el, inc = np.radians(a["elevacion"]), np.radians(a["giro"])
    salida = np.empty((alto, ancho, 3))
    for f0 in range(0, alto, 60):
        f1 = min(alto, f0 + 60)
        X, Y = np.meshgrid(xs, ys[f0 * ss:f1 * ss])
        x = (X * np.cos(inc) - Y * np.sin(inc)) * esc
        y = (X * np.sin(inc) + Y * np.cos(inc)) * esc
        b = np.hypot(x, y)
        luz = np.zeros(b.shape + (3,))
        paso = np.ones(b.shape)
        phi0 = np.arctan2(-np.sin(el), np.cos(el) * y / b) % np.pi
        for orden in range(2):
            phi = phi0 + orden * np.pi
            u = consulta(bs, tabla, h, b, phi)
            r = np.where(np.isfinite(u) & (u > 1e-4), 1 / np.maximum(u, 1e-4), 0)
            m = (r > a["disco_interior"]) & (r < a["disco_exterior"])
            if not m.any():
                continue
            rr, pp = r[m], phi[m]
            px = rr * np.sin(pp) * (x / b)[m]
            pz = rr * (np.cos(pp) * np.cos(el) - np.sin(pp) * (y / b)[m] * np.sin(el))
            ang = np.arctan2(px, pz)
            e, o, c = disco(rr, ang, a, a["semilla"], orden)
            luz[m] += (paso[m] * e)[:, None] * rampa(c, paradas) * 2.3
            paso[m] *= 1 - o
        bloque = luz.reshape(f1 - f0, ss, ancho, ss, 3).mean(axis=(1, 3))
        salida[f0:f1] = bloque
    return salida


def estrellas(cfg, luz):
    ancho, alto = cfg["pantalla"]
    a = cfg["agujero"]
    rng = np.random.default_rng(a["semilla"] + 100)
    n = 260
    ex, ey = rng.integers(3, ancho - 3, n), rng.integers(3, alto - 3, n)
    brillo = rng.random(n) ** 5 * 0.55 + 0.018
    tinta = color(cfg["paleta"]["tinta"])
    frio = color("#b9cdf5")
    for x, y, v in zip(ex, ey, brillo):
        d = np.hypot(x - a["cx"], y - a["cy"])
        if d < a["sombra"] * 1.75 or luz[y, x].max() > 0.004:
            continue
        c = tinta if rng.random() < 0.6 else frio
        luz[y, x] += c * v
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            luz[y + dy, x + dx] += c * v * 0.22
    return luz


def revelado(luz, cfg, semilla=5):
    mezcla = luz + 0.16 * desenfoque(luz, 7) + 0.13 * desenfoque(luz, 34) + 0.07 * desenfoque(luz, 120)
    a = cfg["agujero"]
    ancho, alto = cfg["pantalla"]
    Y, X = np.mgrid[0:alto, 0:ancho]
    d = np.hypot(X - a["cx"], Y - a["cy"]) / a["sombra"]
    delante = np.clip((Y - (a["cy"] + 20)) / 60, 0, 1)
    sombra = np.clip((1.0 - d) / 0.10, 0, 1) * (1 - delante)
    velo = mezcla - luz
    mezcla = luz + velo * (1 - 0.72 * sombra)[..., None]
    x = mezcla * 0.95
    x = x * (2.51 * x + 0.03) / (x * (2.43 * x + 0.59) + 0.14)
    x = a_srgb(x + color(cfg["paleta"]["espacio"]))
    rng = np.random.default_rng(semilla)
    return np.clip(x * 255 + rng.random(x.shape[:2])[..., None] - 0.5 + 0.0, 0, 255).round().astype(np.uint8)


def pintar_fondo(cfg, destino, ss):
    luz = estrellas(cfg, fondo(cfg, ss))
    img = revelado(luz, cfg)
    Image.fromarray(img).save(destino / "fondo.png", optimize=True)


GLIFOS = {
    "windows": '<path d="M10 22.5 45 17.6V48H10zM49 17 90 11.2V48H49zM10 52H45V82.4L10 77.5zM49 52H90V88.8L49 83z"/>',
    "mando": '<path fill-rule="evenodd" d="M31 24h38c12.5 0 19.5 8 21.6 20.4l4 23.4C96.400 79 89 86 80.500 86c-6.200 0-10.300-3-13.600-8l-4.700-7.200H37.800L33.100 78c-3.300 5-7.400 8-13.600 8C11 86 3.600 79 5.400 67.800l4-23.400C11.500 32 18.500 24 31 24zM29 37v7h-7v8h7v7h8v-7h7v-8h-7v-7zM64.500 49.500a5.500 5.500 0 1 0 0 11 5.500 5.500 0 0 0 0-11zM75 37a5.500 5.500 0 1 0 0 11 5.500 5.500 0 0 0 0-11z"/>',
    "rescate": '<path fill-rule="evenodd" d="M50 8a42 42 0 1 0 0 84 42 42 0 0 0 0-84zm0 26a16 16 0 1 1 0 32 16 16 0 0 1 0-32zM41.500 18.200l3.700 9.400a23 23 0 0 0-17.600 17.600l-9.400-3.700a33 33 0 0 1 23.300-23.300zm17 0a33 33 0 0 1 23.300 23.300l-9.400 3.700a23 23 0 0 0-17.600-17.600zM18.200 58.500l9.400-3.700a23 23 0 0 0 17.600 17.600l-3.700 9.400a33 33 0 0 1-23.300-23.300zm63.600 0a33 33 0 0 1-23.300 23.300l-3.700-9.400a23 23 0 0 0 17.600-17.600z"/>',
    "cachyos": '<path d="M23 15H67L56.500 33.500H33.200L23.700 50 33.200 67H78.500L67.500 86.200H23.700L2.700 50z"/><circle cx="79" cy="23.500" r="3.600"/><circle cx="71.500" cy="44.700" r="6"/><circle cx="90" cy="60" r="7.800"/>',
    "firmware": '<g fill="none" stroke="#fff" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"><rect x="26" y="26" width="48" height="48" rx="8"/><path d="M40 12v14M60 12v14M40 74v14M60 74v14M12 40h14M12 60h14M74 40h14M74 60h14"/></g><rect x="42" y="42" width="16" height="16" rx="3"/>',
    "reiniciar": '<g fill="none" stroke="#fff" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"><path d="M82 50a32 32 0 1 1-9.400-22.600L82 36.500"/><path d="M83 15v22H61"/></g>',
    "apagar": '<g fill="none" stroke="#fff" stroke-width="8" stroke-linecap="round"><path d="M30.200 27.500a32 32 0 1 0 39.600 0"/><path d="M50 12v36"/></g>',
}


def svg(cuerpo, ancho, alto, vista=None):
    vista = vista or f"0 0 {ancho} {alto}"
    doc = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{ancho}" height="{alto}" '
           f'viewBox="{vista}" fill="#fff">{cuerpo}</svg>')
    with tempfile.TemporaryDirectory() as d:
        e, s = Path(d) / "e.svg", Path(d) / "s.png"
        e.write_text(doc)
        subprocess.run(["rsvg-convert", "-w", str(ancho), "-h", str(alto), "-o", str(s), str(e)], check=True)
        return np.asarray(Image.open(s).convert("RGBA"), float)[..., 3] / 255


def encajar(mascara, lienzo, cx, cy):
    h, w = mascara.shape
    x0, y0 = round(cx - w / 2), round(cy - h / 2)
    fuera = np.zeros((lienzo, lienzo))
    fuera[y0:y0 + h, x0:x0 + w] = mascara
    return fuera


def guardar_rgba(rgb_lineal, alfa, destino, ss):
    n, m = alfa.shape[0] // ss, alfa.shape[1] // ss
    alfa = np.clip(alfa, 0, 1)
    a = alfa.reshape(n, ss, m, ss).mean(axis=(1, 3))
    pre = (rgb_lineal * alfa[..., None]).reshape(n, ss, m, ss, 3).mean(axis=(1, 3))
    c = a_srgb(pre / np.maximum(a, 1e-5)[..., None])
    Image.fromarray(np.dstack([c, a]).__mul__(255).round().clip(0, 255).astype(np.uint8), "RGBA").save(destino, optimize=True)


def mundo(m, cfg, destino, ss=4):
    lado = cfg["iconos"]["grande"]
    g = cfg["mundos_geometria"]
    n = lado * ss
    Y, X = np.mgrid[0:n, 0:n] + 0.5
    cx, cy, R = n / 2, g["cy"] * ss, g["radio"] * ss
    x, y = (X - cx) / R, (Y - cy) / R
    d = np.hypot(x, y)
    dentro = np.clip((1 - d) * R / ss * 1.2 + 0.5, 0, 1)
    z = np.sqrt(np.clip(1 - d * d, 0, 1))
    rng = np.random.default_rng(m["semilla"])
    lat, lon = y * 0.94 + x * 0.34, x * 0.94 - y * 0.34
    esc = 1 / np.maximum(0.35 + z * 0.65, 0.2)
    relieve = np.zeros_like(x)
    for f, p in ((2.2, .45), (5, .28), (11, .17), (24, .10)):
        relieve += p * ruido(lon * esc * f * m.get("bandas", 1) + 60, lat * esc * f + 60, rng)
    relieve = np.clip((relieve - 0.5) * 2.6 + 0.5, 0, 1)
    atm, tinta = color(m["atmosfera"]), color(cfg["paleta"]["tinta"])
    calido = color(cfg["paleta"]["rampa"][3])
    luz_abajo = np.clip(y * 0.93 - z * 0.20, 0, 1) ** 1.25
    luz_arriba = np.clip(-y * 0.55 - x * 0.35 + 0.15 - z * 0.25, 0, 1) ** 1.5
    borde = np.clip(1 - z, 0, 1) ** 3.2
    suelo = atm * 0.010 + atm * 0.034 * relieve[..., None] * (0.35 + 0.65 * z)[..., None]
    rgb = suelo
    rgb = rgb + (calido * 0.75 + atm * 0.35) * (luz_abajo * (0.12 + 0.95 * relieve))[..., None] * 1.15
    rgb = rgb + atm * (luz_arriba * 0.16 + borde * (0.30 + 0.55 * np.clip(y, 0, 1)))[..., None]
    tam = round(g["glifo"] * ss)
    gl = encajar(svg(GLIFOS[m["glifo"]], tam, tam, "0 0 100 100"), n, cx, cy)
    rgb = rgb * (1 - 0.35 * desenfoque(gl, 5 * ss)[..., None]) + atm * 0.16 * desenfoque(gl, 4 * ss)[..., None]
    rgb = rgb * (1 - gl[..., None]) + (tinta * 0.93 + atm * 0.07) * gl[..., None]
    halo = np.exp(-np.clip(d - 1, 0, 9) * R / ss / 3.2) * (0.16 + 0.30 * np.clip(y / np.maximum(d, 1e-6), 0, 1))
    rgb = rgb * dentro[..., None] + atm * (1 - dentro)[..., None]
    alfa = dentro + (1 - dentro) * halo
    t = cfg["tipografia"]
    letra = svg(f'<text x="{n / 2}" y="{g["base_texto"] * ss}" text-anchor="middle" font-family="{t["etiqueta"]}" '
                f'font-weight="{t["peso"]}" font-size="{t["cuerpo"] * ss}" letter-spacing="{-0.012 * t["cuerpo"] * ss}">'
                f'{m["nombre"]}</text>', n, n)
    rgb = rgb * (1 - letra[..., None]) + tinta * letra[..., None]
    alfa = alfa * (1 - letra) + letra
    guardar_rgba(rgb, alfa, destino / f"mundo_{m['id']}.png", ss)


def anillo(lado, cy, radio, grosor, cfg, fichero, brillo=1.0, ss=4):
    n = lado * ss
    Y, X = np.mgrid[0:n, 0:n] + 0.5
    dx, dy = X - n / 2, Y - cy * ss
    d = np.hypot(dx, dy) / ss
    abajo = 0.5 + 0.5 * dy / np.maximum(np.hypot(dx, dy), 1e-6)
    tinta, calido = color(cfg["paleta"]["rampa"][5]), color(cfg["paleta"]["rampa"][3])
    ancho = grosor * (0.62 + 0.55 * abajo)
    linea = np.clip((ancho / 2 - np.abs(d - radio)) * 1.0 + 0.5, 0, 1)
    fino = np.clip(0.5 * 1.1 - np.abs(d - radio - grosor * 1.7) + 0.5, 0, 1) * 0.34 * abajo
    resplandor = (0.50 * np.exp(-np.abs(d - radio) / (grosor * 1.6)) + 0.11 * np.exp(-np.abs(d - radio) / (grosor * 4.6)))
    resplandor *= (0.45 + 0.55 * abajo) * brillo
    margen = np.minimum.reduce([X, Y, n - X, n - Y]) / ss
    resplandor *= np.clip(margen / (lado * 0.07), 0, 1) ** 1.5
    trazo = np.clip(linea + fino * (1 - linea), 0, 1)
    alfa = trazo + (1 - trazo) * resplandor
    peso = (trazo / np.maximum(alfa, 1e-6))[..., None]
    guardar_rgba(tinta * peso + calido * (1 - peso), alfa, fichero, ss)


def herramienta(h, cfg, destino, ss=4):
    lado = cfg["iconos"]["pequeno"]
    n = lado * ss
    tam = round(lado * 0.62 * ss)
    g = encajar(svg(GLIFOS[h["glifo"]], tam, tam, "0 0 100 100"), n, n / 2, n / 2)
    rgb = np.broadcast_to(color(cfg["paleta"]["tinta"]), (n, n, 3))
    guardar_rgba(rgb, g * 0.86, destino / f"{h['fichero']}.png", ss)


def fuente(cfg, destino, ss=4):
    t = cfg["tipografia"]
    cuerpo = t["mono_cuerpo"]
    ancho, alto = round(cuerpo * 0.6), round(cuerpo * 1.36)
    glifos = [chr(c) for c in range(32, 127)] + ["□"]
    esc = {"&": "&amp;", "<": "&lt;", ">": "&gt;", " ": ""}
    cuerpo_svg = "".join(
        f'<text x="{(i + 0.5) * ancho * ss}" y="{cuerpo * 1.02 * ss}" text-anchor="middle" font-family="{t["mono"]}" '
        f'font-weight="{t["mono_peso"]}" font-size="{cuerpo * ss}">{esc.get(g, g)}</text>' for i, g in enumerate(glifos))
    m = svg(cuerpo_svg, ancho * ss * len(glifos), alto * ss)
    tinta = 255 - np.array([int(cfg["paleta"]["tinta"][i:i + 2], 16) for i in (1, 3, 5)])
    a = m.reshape(alto, ss, ancho * len(glifos), ss).mean(axis=(1, 3))
    rgb = np.broadcast_to(tinta, a.shape + (3,))
    Image.fromarray(np.dstack([rgb, a * 255]).round().astype(np.uint8), "RGBA").save(destino / "fuente.png", optimize=True)


def maqueta(cfg, destino, elegido, salida):
    lona = Image.open(destino / "fondo.png").convert("RGBA")
    ancho, alto = cfg["pantalla"]
    gr, pe = cfg["iconos"]["grande"], cfg["iconos"]["pequeno"]
    t0, t1 = gr * 9 // 8, pe * 4 // 3
    y0 = alto // 2 - t0 // 2
    filas = [([f"mundo_{m['id']}" for m in cfg["mundos"]], t0, gr, y0, "seleccion_grande"),
             ([h["fichero"] for h in cfg["herramientas"]], t1, pe, y0 + t0 + 16, "seleccion_pequena")]
    i = 0
    for nombres, t, tam, y, sel in filas:
        x = (ancho + 8 - (t + 8) * len(nombres)) >> 1
        for nombre in nombres:
            if i == elegido:
                lona.alpha_composite(Image.open(destino / f"{sel}.png").convert("RGBA").resize((t, t)), (x, y))
            lona.alpha_composite(Image.open(destino / f"{nombre}.png"), (x + (t - tam) // 2, y + (t - tam) // 2))
            x += t + 8
            i += 1
    lona.convert("RGB").save(salida)


def pintar_interfaz(cfg, destino):
    gr, pe = cfg["iconos"]["grande"], cfg["iconos"]["pequeno"]
    g = cfg["mundos_geometria"]
    for m in cfg["mundos"]:
        mundo(m, cfg, destino)
    t0, t1 = gr * 9 // 8, pe * 4 // 3
    anillo(t0, g["cy"] + (t0 - gr) // 2, g["anillo"], g["grosor_anillo"], cfg, destino / "seleccion_grande.png")
    anillo(t1, t1 / 2, t1 * 0.41, 2.2, cfg, destino / "seleccion_pequena.png", 0.7)
    for h in cfg["herramientas"]:
        herramienta(h, cfg, destino)
    fuente(cfg, destino)
    Image.new("RGBA", (gr // 4, gr // 4)).save(destino / "vol_efi.png")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--rapido", action="store_true")
    p.add_argument("--solo", choices=["fondo", "interfaz"])
    p.add_argument("--maqueta", type=Path)
    p.add_argument("--elegido", type=int, default=0)
    p.add_argument("--tema", type=Path, default=BASE / "tema.json")
    p.add_argument("--destino", type=Path, default=BASE / "tema")
    args = p.parse_args()
    cfg = json.loads(args.tema.read_text())
    args.destino.mkdir(parents=True, exist_ok=True)
    if args.solo != "interfaz":
        pintar_fondo(cfg, args.destino, 1 if args.rapido else 3)
    if args.solo != "fondo":
        pintar_interfaz(cfg, args.destino)
    if args.maqueta:
        maqueta(cfg, args.destino, args.elegido, args.maqueta)
