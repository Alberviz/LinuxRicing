#!/usr/bin/env python3
import argparse
import json
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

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


GLIFOS = {
    "windows": '<path d="M8 8H46V46H8zM54 8H92V46H54zM8 54H46V92H8zM54 54H92V92H54z"/>',
    "mando": '<path fill-rule="evenodd" d="M31 24h38c12.5 0 19.5 8 21.6 20.4l4 23.4C96.400 79 89 86 80.500 86c-6.200 0-10.300-3-13.600-8l-4.700-7.200H37.800L33.100 78c-3.300 5-7.400 8-13.600 8C11 86 3.600 79 5.400 67.800l4-23.400C11.500 32 18.500 24 31 24zM29 37v7h-7v8h7v7h8v-7h7v-8h-7v-7zM64.500 49.500a5.500 5.500 0 1 0 0 11 5.500 5.500 0 0 0 0-11zM75 37a5.500 5.500 0 1 0 0 11 5.500 5.500 0 0 0 0-11z"/>',
    "rescate": '<path fill-rule="evenodd" d="M50 8a42 42 0 1 0 0 84 42 42 0 0 0 0-84zm0 26a16 16 0 1 1 0 32 16 16 0 0 1 0-32zM41.500 18.200l3.700 9.400a23 23 0 0 0-17.600 17.600l-9.400-3.700a33 33 0 0 1 23.300-23.300zm17 0a33 33 0 0 1 23.300 23.300l-9.400 3.700a23 23 0 0 0-17.600-17.600zM18.200 58.500l9.400-3.700a23 23 0 0 0 17.600 17.600l-3.700 9.400a33 33 0 0 1-23.300-23.300zm63.600 0a33 33 0 0 1-23.300 23.300l-3.700-9.400a23 23 0 0 0 17.600-17.600z"/>',
    "cachyos": '<path d="M23 15H67L56.500 33.500H33.200L23.700 50 33.200 67H78.500L67.500 86.200H23.700L2.700 50z"/><circle cx="79" cy="23.500" r="3.600"/><circle cx="71.500" cy="44.700" r="6"/><circle cx="90" cy="60" r="7.800"/>',
    "rendimiento": '<path d="M18.180 88.820A45 45 0 1 1 81.820 88.820L72.630 79.630A32 32 0 1 0 27.370 79.630z"/><path d="M66.970 40.030 54.600 61.600 45.400 52.400z"/><circle cx="50" cy="57" r="10"/>',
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


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def muestra(tex, x, y):
    h, w = tex.shape
    dentro = (x >= 0) & (x < w - 1) & (y >= 0) & (y < h - 1)
    x, y = np.where(dentro, x, 0), np.where(dentro, y, 0)
    i, j = x.astype(int), y.astype(int)
    fx, fy = x - i, y - j
    v = (tex[j, i] * (1 - fx) + tex[j, i + 1] * fx) * (1 - fy) + (tex[j + 1, i] * (1 - fx) + tex[j + 1, i + 1] * fx) * fy
    return np.where(dentro, v, 0)


def halo(m, *capas):
    return sum(p * desenfoque(m, s) for s, p in capas)


class Casillas:
    def __init__(self, cfg):
        self.ancho, self.alto = cfg["pantalla"]
        self.gr, self.pe = cfg["iconos"]["grande"], cfg["iconos"]["pequeno"]
        self.t0, self.t1 = self.gr * 9 // 8, self.pe * 4 // 3
        y0 = self.alto // 2 - self.t0 // 2
        self.grandes = self.fila(len(cfg["mundos"]), self.t0, self.gr, y0)
        self.pequenas = self.fila(len(cfg["herramientas"]), self.t1, self.pe, y0 + self.t0 + 16)

    def fila(self, n, casilla, icono, y):
        x = (self.ancho + 8 - (casilla + 8) * n) >> 1
        m = (casilla - icono) // 2
        return [(x + i * (casilla + 8) + m, y + m) for i in range(n)]


def curvas(cam_d, foco, radio_max, n=7000, paso=0.0045):
    critico = np.arcsin(B_CRITICO / cam_d * np.sqrt(1 - 2 / cam_d))
    psi = np.unique(np.concatenate([np.linspace(1e-6, np.arctan(radio_max / foco * 1.01), n),
                                    critico * (1 + np.geomspace(1e-6, .3, 1500)), critico * (1 - np.geomspace(1e-6, .3, 800))]))
    pasos = int(2 * np.pi / paso) + 2
    u = np.full(psi.size, 1 / cam_d)
    v = np.cos(psi) / np.sin(psi) * np.sqrt(1 - 2 / cam_d) / cam_d
    tabla = np.empty((pasos, psi.size), np.float32)
    tabla[0] = u
    vivo = np.ones(psi.size, bool)
    g = lambda a: 3 * a * a - a
    for i in range(1, pasos):
        k1u, k1v = v, g(u)
        k2u, k2v = v + paso / 2 * k1v, g(u + paso / 2 * k1u)
        k3u, k3v = v + paso / 2 * k2v, g(u + paso / 2 * k2u)
        k4u, k4v = v + paso * k3v, g(u + paso * k3u)
        u = np.where(vivo, u + paso / 6 * (k1u + 2 * k2u + 2 * k3u + k4u), u)
        v = np.where(vivo, v + paso / 6 * (k1v + 2 * k2v + 2 * k3v + k4v), v)
        vivo &= (u < 0.5) & (u > 0)
        tabla[i] = np.where(vivo, u, np.nan)
    return psi, tabla, paso


def consulta(bs, tabla, h, b, phi):
    j = np.clip(np.searchsorted(bs, b) - 1, 0, bs.size - 2)
    fb = np.clip((b - bs[j]) / (bs[j + 1] - bs[j]), 0, 1)
    p = np.clip(phi / h, 0, tabla.shape[0] - 1.001)
    i = p.astype(int)
    fp = p - i
    return ((tabla[i, j] * (1 - fb) + tabla[i, j + 1] * fb) * (1 - fp)
            + (tabla[i + 1, j] * (1 - fb) + tabla[i + 1, j + 1] * fb) * fp)


def gas(r, ang, a):
    ri, re = a["disco_interior"], a["disco_exterior"]
    rng = np.random.default_rng(a["semilla"])
    t = np.clip((r - ri) / (re - ri), 0, 1)
    giro = (ang / (2 * np.pi) + 2.2 * np.log(np.maximum(r, .1) / ri)) % 1
    v = np.zeros_like(r)
    for fr, vu, p in ((11, 7, .27), (31, 11, .26), (84, 17, .25), (210, 23, .22)):
        v += p * ruido(np.log(np.maximum(r, .1)) * fr + 40, giro * vu, rng, vu)
    v = np.clip((v - .5) * 2.3 + .5, 0, 1)
    dentro, fuera = np.clip((r - ri) / .35, 0, 1), np.clip((1 - t) / .6, 0, 1) ** 1.5
    e = (a["brillo"] * np.exp(-a["caida"] * t) + a["cola"] * (1 - t)) * dentro * fuera * (.30 + a["contraste"] * v)
    e = e * (1 - a["doppler"] * 2 * np.sin(ang) / np.sqrt(np.maximum(r, 1))) ** 2.2
    return e, dentro * np.clip(fuera * 1.5, 0, 1) * (.5 + .5 * v), np.clip(1.06 - 1.05 * t ** .62 + .42 * (v - .5), 0, 1)


def agujero(cfg, ss):
    ancho, alto = cfg["pantalla"]
    a = cfg["agujero"]
    paradas = [color(c) for c in cfg["paleta"]["rampa"]]
    el, giro, d = np.radians(a["elevacion"]), np.radians(a["giro"]), a["distancia"]
    foco = a["sombra"] / np.tan(np.arcsin(B_CRITICO / d * np.sqrt(1 - 2 / d)))
    Y, X = (np.mgrid[0:alto * ss, 0:ancho * ss] + .5) / ss
    X, Y = X - a["cx"], a["cy"] - Y
    x, y = X * np.cos(giro) - Y * np.sin(giro), X * np.sin(giro) + Y * np.cos(giro)
    rho = np.maximum(np.hypot(x, y), 1e-6)
    psi, tabla, paso = curvas(d, foco, rho.max())
    base = np.arctan2(-np.sin(el), np.cos(el) * y / rho) % np.pi
    luz, libre = np.zeros(x.shape + (3,)), np.ones(x.shape)
    for orden in range(2):
        phi = base + orden * np.pi
        u = consulta(psi, tabla, paso, np.arctan(rho / foco), phi)
        r = np.where(np.isfinite(u) & (u > 1e-4), 1 / np.maximum(np.nan_to_num(u), 1e-4), 0)
        m = (r > a["disco_interior"]) & (r < a["disco_exterior"])
        rm, pm = r[m], phi[m]
        ang = np.arctan2(rm * np.sin(pm) * (x / rho)[m],
                         rm * (np.cos(pm) * np.cos(el) - np.sin(pm) * (y / rho)[m] * np.sin(el)))
        e, o, c = gas(rm, ang, a)
        luz[m] += (libre[m] * e)[:, None] * rampa(c, paradas) * 2.3
        libre[m] *= 1 - o
    reduce = lambda q: q.reshape(alto, ss, ancho, ss, *q.shape[2:]).mean(axis=(1, 3))
    return reduce(luz), reduce(libre)


def estrellas(cfg, luz, libre):
    e = cfg["estrellas"]
    ancho, alto = cfg["pantalla"]
    rng = np.random.default_rng(e["semilla"])
    n = e["cantidad"]
    tinta, fria = color(cfg["paleta"]["tinta"]), color(cfg["paleta"]["estrella_fria"])
    luz = luz.copy()
    for x, y, v, f in zip(rng.integers(3, ancho - 3, n), rng.integers(3, alto - 3, n), rng.random(n) ** 5, rng.random(n)):
        if libre[y, x]:
            c = (tinta if f < .6 else fria) * (v * .5 + .015)
            luz[y, x] += c
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                luz[y + dy, x + dx] += c * .22
    return luz


class Mar:
    def __init__(self, cfg, X, Y, n=56):
        s = cfg["mar"]
        self.hor, self.f = s["horizonte"], s["foco"]
        self.x, self.y = X[self.hor:], Y[self.hor:]
        self.cuantiles = np.sort(np.random.default_rng(2).normal(size=40001))[500::1000]
        self.espejo = .92 * (.02 + .98 * (1 - np.sin(np.arctan((self.y - self.hor) / self.f))) ** 3.4)
        self.olas(cfg["pantalla"][0] / 2, s["oleaje"], np.random.default_rng(s["semilla"]), n)

    def olas(self, centro, oleaje, rng, n):
        z = self.f / np.maximum(self.y - self.hor, .5)
        x = (self.x - centro) / self.f * z
        largo = np.geomspace(.035, 2.6, n)
        giro = rng.normal(0, .55, n)
        peso = largo ** .22
        peso *= oleaje * np.sqrt(2) / np.sqrt((peso ** 2).sum())
        self.sx, self.sz, oculta = np.zeros_like(x), np.zeros_like(x), np.zeros_like(x)
        for k, g, p, fase in zip(2 * np.pi / largo, giro, peso, rng.random(n) * 2 * np.pi):
            kx, kz = k * np.sin(g), k * np.cos(g)
            visto = np.exp(-.5 * ((kz * z * z / self.f * .55) ** 2 + (kx * z / self.f * .55) ** 2))
            o = np.sin(kx * x + kz * z + fase) * visto * p
            self.sx += o * np.sin(g)
            self.sz += o * np.cos(g)
            oculta += p * p / 2 * (1 - visto ** 2)
        self.oculta = np.sqrt(oculta)

    def refleja(self, img, eje=None):
        cerca = eje is not None
        eje = eje if cerca else self.hor
        lejos = np.clip((self.y - eje) / np.maximum(self.y - self.hor, 1), 0, 1) if cerca else 1
        xs = np.clip(self.x + 2 * self.sx * (self.y - self.hor) * lejos - .5, 0, img.shape[1] - 2)
        capas = [img] if img.ndim == 2 else [img[..., c] for c in range(3)]

        def capa(tex):
            total = np.zeros_like(xs)
            for q in self.cuantiles:
                ys = 2 * eje - self.y + 2 * self.f * (self.sz + q * self.oculta) * lejos - .5
                total += muestra(tex, xs, np.clip(ys, 0, eje - 1.001))
            return total / len(self.cuantiles)
        with ThreadPoolExecutor(2) as hilos:
            hechas = list(hilos.map(capa, capas))
        return hechas[0] * (self.y >= eje) if img.ndim == 2 else np.dstack(hechas)


def revelado(luz, cfg):
    x = luz + halo(luz, (7, .15), (34, .12), (120, .07))
    x = np.maximum(x, 0)
    return a_srgb(x * (2.51 * x + .03) / (x * (2.43 * x + .59) + .14) + color(cfg["paleta"]["espacio"]))


def glifo(nombre, tam, cx, cy, ancho, alto):
    m = svg(GLIFOS[nombre], tam, tam, "0 0 100 100")
    out = np.zeros((alto, ancho))
    x0, y0 = round(cx - tam / 2), round(cy - tam / 2)
    out[y0:y0 + tam, x0:x0 + tam] = m
    return out


def huecos(m):
    img = Image.fromarray(((m > .5) * 255).astype(np.uint8)).copy()
    ImageDraw.floodfill(img, (0, 0), 128)
    return desenfoque((np.asarray(img) == 0).astype(float), 1.2)


def srgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255


def escena(cfg, ss):
    ancho, alto = cfg["pantalla"]
    s, cas, rampa_c = cfg["simbolos"], Casillas(cfg), [color(c) for c in cfg["paleta"]["rampa"]]
    Y, X = np.mgrid[0:alto, 0:ancho] + .5
    mar = Mar(cfg, X, Y)
    hor, orilla, tam = mar.hor, cfg["mar"]["orilla"], s["tamano"]
    centros = [x + cas.gr / 2 for x, _ in cas.grandes]

    cielo, libre = agujero(cfg, ss)
    lateral = np.abs(X - ancho / 2)
    bruma = (np.exp(-np.abs(hor - Y) / 70) * np.exp(-(lateral / 620) ** 2) * .055
             + np.exp(-np.abs(hor - Y) / 14) * np.exp(-(lateral / 720) ** 2) * .06)
    cielo += bruma[..., None] * rampa_c[3]
    a = cfg["agujero"]
    lejos = np.hypot(X - a["cx"], Y - a["cy"]) > a["sombra"] * 2.7
    luz = estrellas(cfg, cielo, (libre > .97) & lejos & (Y < hor - 30))

    simbolos = []
    for m, x in zip(cfg["mundos"], centros):
        g = glifo(m["glifo"], tam, x, orilla - tam / 2, ancho, alto)
        pie = np.flatnonzero(g.max(1) > .5)[-1] + 1
        simbolos.append(np.roll(g, orilla - pie, 0))
    todos = np.maximum.reduce(simbolos)
    cara = .20 + .20 * suave(orilla, orilla - tam, Y)
    tapa = np.clip(mar.refleja(todos, orilla), 0, 1)
    reflejo = mar.refleja(cielo)
    vacia = luz.copy()
    vacia[hor:] = reflejo * mar.espejo[..., None]
    agua = reflejo * (1 - tapa[..., None]) + mar.refleja(todos * cara, orilla)[..., None] * cfg["mar"]["reflejo"] * rampa_c[4]
    luz[hor:] = agua * mar.espejo[..., None]
    luz = luz * (1 - todos[..., None]) + (todos * cara)[..., None] * rampa_c[4]
    sin, con = revelado(vacia, cfg), revelado(luz, cfg)

    encendidos = []
    for g in simbolos:
        fuera = halo(g, (4, .6), (16, .7), (44, .45)) * (1 - g) * (1 - .8 * huecos(g))
        arriba = np.clip(g + fuera, 0, 1) * (Y < orilla)
        m = arriba.copy()
        m[hor:] += mar.refleja(arriba, orilla) * mar.espejo * cfg["mar"]["reflejo_encendido"] * (1 - g[hor:])
        encendidos.append(np.where(g > 0, np.maximum(m, g * .98), m))

    t = cfg["tipografia"]
    letras = svg("".join(f'<text x="{x}" y="{s["base_texto"]}" text-anchor="middle" font-family="{t["etiqueta"]}" '
                         f'font-weight="{t["peso"]}" font-size="{t["cuerpo"]}" letter-spacing="{-.012 * t["cuerpo"]}">'
                         f'{m["nombre"]}</text>' for m, x in zip(cfg["mundos"], centros)), ancho, alto)
    tinta = srgb(cfg["paleta"]["tinta"])
    sombra = 1 - .6 * np.clip(halo(letras, (10, 2.2)), 0, 1)[..., None]
    sin, con = ((img * sombra) * (1 - letras[..., None]) + tinta * letras[..., None] for img in (sin, con))

    utiles = []
    for h, (x, y) in zip(cfg["herramientas"], cas.pequenas):
        g = glifo(h["glifo"], s["herramienta"], x + cas.pe / 2, y + cas.pe / 2, ancho, alto)
        sombra = 1 - .7 * np.clip(halo(g, (8, 2.2)), 0, 1)[..., None]
        sin, con = sin * sombra, con * sombra
        con = con * (1 - .62 * g[..., None]) + tinta * .62 * g[..., None]
        utiles.append(np.clip(g + halo(g, (2.5, .5), (7, .8)) * (1 - g), 0, 1))
    grano = (np.random.default_rng(1).random((alto, ancho, 1)) - .5) / 255
    return np.clip(sin + grano, 0, 1) * 255, np.clip(con + grano, 0, 1) * 255, encendidos, utiles


MARGEN_GRANDE = (38, 58, 38, 12)
MARGEN_PEQUENO = (3, 3, 3, 3)


def rampa_borde(lado, margen, desde, hasta):
    p = np.arange(lado) + .5
    izq, arr, der, aba = margen
    f = lambda m, d: suave(m * desde[0] + desde[1], m * hasta[0] + hasta[1], d)
    return (f(arr, p) * f(aba, lado - p))[:, None] * (f(izq, p) * f(der, lado - p))[None, :]


def recorte(sin, con, luz, x, y, lado, margen, suavizado, tono):
    caja = np.s_[y:y + lado, x:x + lado]
    b, u, w = sin[caja].round(), con[caja], srgb(tono) * 255
    m = np.clip(luz[caja], 0, 1) * rampa_borde(lado, margen, (1, 1), (1, 1 + suavizado))
    a = 1 - m * (w - u).mean(-1) / np.maximum((w - b).mean(-1), 1)
    a = np.maximum(a, ((u - b) / (255 - b)).max(-1)).clip(0, 1)
    c = np.where(a[..., None] > .01, (u - b * (1 - a[..., None])) / np.maximum(a[..., None], .01), u)
    a = a * rampa_borde(lado, margen, (0, 0), (1, 0))
    return Image.fromarray(np.dstack([c, a * 255]).round().clip(0, 255).astype(np.uint8), "RGBA")


def seleccion(casilla, icono, margen, tono):
    lona = Image.new("RGBA", (casilla, casilla))
    m = (casilla - icono) // 2
    izq, arr, der, aba = margen
    lona.paste(Image.new("RGBA", (icono - izq - der, icono - arr - aba), tono), (m + izq, m + arr))
    return lona


def pintar_escena(cfg, destino, ss):
    cas = Casillas(cfg)
    sin, con, encendidos, utiles = escena(cfg, ss)
    tono = cfg["paleta"]["encendido"]
    Image.fromarray(sin.round().astype(np.uint8)).save(destino / "fondo.png", optimize=True)
    for m, luz, (x, y) in zip(cfg["mundos"], encendidos, cas.grandes):
        recorte(sin, con, luz, x, y, cas.gr, MARGEN_GRANDE, 24, tono).save(destino / f"mundo_{m['id']}.png", optimize=True)
    for h, luz, (x, y) in zip(cfg["herramientas"], utiles, cas.pequenas):
        recorte(sin, con, luz, x, y, cas.pe, MARGEN_PEQUENO, 6, tono).save(destino / f"{h['fichero']}.png", optimize=True)
    seleccion(cas.t0, cas.gr, MARGEN_GRANDE, tono).save(destino / "seleccion_grande.png", optimize=True)
    seleccion(cas.t1, cas.pe, MARGEN_PEQUENO, tono).save(destino / "seleccion_pequena.png", optimize=True)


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
    cas = Casillas(cfg)
    lona = Image.open(destino / "fondo.png").convert("RGBA")
    piezas = [(f"mundo_{m['id']}", p, cas.t0, cas.gr, "seleccion_grande") for m, p in zip(cfg["mundos"], cas.grandes)]
    piezas += [(h["fichero"], p, cas.t1, cas.pe, "seleccion_pequena") for h, p in zip(cfg["herramientas"], cas.pequenas)]
    for i, (nombre, (x, y), casilla, icono, sel) in enumerate(piezas):
        if i == elegido:
            m = (casilla - icono) // 2
            lona.alpha_composite(Image.open(destino / f"{sel}.png"), (x - m, y - m))
        lona.alpha_composite(Image.open(destino / f"{nombre}.png"), (x, y))
    lona.convert("RGB").save(salida)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description="Genera el tema de rEFInd. Ver docs/REFIND.md")
    p.add_argument("--rapido", action="store_true")
    p.add_argument("--solo", choices=["escena", "fuente", "maqueta"])
    p.add_argument("--maqueta", type=Path)
    p.add_argument("--elegido", type=int, default=0)
    p.add_argument("--tema", type=Path, default=BASE / "tema.json")
    p.add_argument("--destino", type=Path, default=BASE / "tema")
    args = p.parse_args()
    cfg = json.loads(args.tema.read_text())
    args.destino.mkdir(parents=True, exist_ok=True)
    if args.solo in (None, "escena"):
        pintar_escena(cfg, args.destino, 1 if args.rapido else 3)
    if args.solo in (None, "fuente"):
        fuente(cfg, args.destino)
        lado = cfg["iconos"]["grande"] // 4
        Image.new("RGBA", (lado, lado)).save(args.destino / "vol_efi.png")
    if args.maqueta:
        maqueta(cfg, args.destino, args.elegido, args.maqueta)
