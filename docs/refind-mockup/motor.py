import importlib.util
import subprocess
import sys
from importlib.machinery import SourceFileLoader
from pathlib import Path

import numpy as np
from PIL import Image

REPO = Path(__file__).resolve().parents[2]
_c = SourceFileLoader("tema", str(REPO / "tools/refind-tema.py"))
tema = importlib.util.module_from_spec(importlib.util.spec_from_loader("tema", _c))
_c.exec_module(tema)
color, a_srgb, rampa, desenfoque, ruido, svg, GLIFOS = (tema.color, tema.a_srgb, tema.rampa, tema.desenfoque,
                                                         tema.ruido, tema.svg, tema.GLIFOS)
W, H = 1920, 1080
CENTROS = (384, 768, 1152, 1536)
NOMBRES = ("CachyOS", "Juegos EAC", "Windows", "Rescate")
SIMBOLOS = ("cachyos", "mando", "windows", "rescate")
TINTA = color("#f7e9d4")
BRASA = [color(c) for c in ("#120402", "#4a1708", "#b9541f", "#f0a068", "#ffdcb8", "#fff5ea")]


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


class Camara:
    def __init__(self, cx, cy, sombra, elevacion, giro=0, D=1000.0, ss=1):
        self.cx, self.cy, self.el, self.giro, self.D, self.ss = cx, cy, np.radians(elevacion), np.radians(giro), D, ss
        self.f = sombra / np.tan(np.arcsin(tema.B_CRITICO / D * np.sqrt(1 - 2 / D)))
        Y, X = np.mgrid[0:H * ss, 0:W * ss] + 0.5
        X, Y = X / ss - cx, cy - Y / ss
        self.x = X * np.cos(self.giro) - Y * np.sin(self.giro)
        self.y = X * np.sin(self.giro) + Y * np.cos(self.giro)

    def tabla(self, n=7000, paso=0.0045):
        rad = np.hypot(self.x, self.y).max() / self.f * 1.01
        crit = np.arcsin(tema.B_CRITICO / self.D * np.sqrt(1 - 2 / self.D))
        psi = np.unique(np.concatenate([np.linspace(1e-6, np.arctan(rad), n),
                                        crit * (1 + np.geomspace(1e-6, .3, 1500)), crit * (1 - np.geomspace(1e-6, .3, 800))]))
        pasos = int(2 * np.pi / paso) + 2
        u = np.full(psi.size, 1 / self.D)
        v = np.cos(psi) / np.sin(psi) * np.sqrt(1 - 2 / self.D) / self.D
        t = np.empty((pasos, psi.size), np.float32)
        t[0] = u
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
            t[i] = np.where(vivo, u, np.nan)
        return psi, t, paso

    def cruces(self):
        psi, t, paso = self.tabla()
        rho = np.maximum(np.hypot(self.x, self.y), 1e-6)
        ang_rayo = np.arctan(rho / self.f)
        ex, ey = self.x / rho, self.y / rho
        base = np.arctan2(-np.sin(self.el), np.cos(self.el) * ey) % np.pi
        for orden in range(2):
            phi = base + orden * np.pi
            with np.errstate(invalid="ignore"):
                u = tema.consulta(psi, t, paso, ang_rayo, phi)
            r = np.where(np.isfinite(u) & (u > 1e-4), 1 / np.maximum(np.nan_to_num(u), 1e-4), 0)
            px = r * np.sin(phi) * ex
            pz = r * (np.cos(phi) * np.cos(self.el) - np.sin(phi) * ey * np.sin(self.el))
            yield orden, r, np.arctan2(px, pz)


def gas(r, ang, ri, re, semilla, caida=8.0, brillo=.4, cola=.05, contraste=1.25, calor=1.0, doppler=.4):
    rng = np.random.default_rng(semilla)
    t = np.clip((r - ri) / (re - ri), 0, 1)
    giro = (ang / (2 * np.pi) + 2.2 * np.log(np.maximum(r, .1) / ri)) % 1
    v = np.zeros_like(r)
    for fr, vu, p in ((11, 7, .27), (31, 11, .26), (84, 17, .25), (210, 23, .22)):
        v += p * ruido(np.log(np.maximum(r, .1)) * fr + 40, giro * vu, rng, vu)
    v = np.clip((v - .5) * 2.3 + .5, 0, 1)
    bi, be = np.clip((r - ri) / .35, 0, 1), np.clip((1 - t) / .6, 0, 1) ** 1.5
    e = (brillo * np.exp(-caida * t) + cola * (1 - t)) * bi * be * (.30 + contraste * v)
    e = e * (1 - doppler * 2 * np.sin(ang) / np.sqrt(np.maximum(r, 1))) ** 2.2
    op = bi * np.clip(be * 1.5, 0, 1) * (.5 + .5 * v)
    c = np.clip(1.06 - 1.05 * t ** .62 + .42 * (v - .5), 0, 1) * calor
    return e, op, c, v


def disco(cam, ri=4.6, re=15.5, semilla=11, modifica=None, **k):
    luz = np.zeros(cam.x.shape + (3,))
    paso = np.ones(cam.x.shape)
    primero = None
    for orden, r, ang in cam.cruces():
        m = (r > ri) & (r < re)
        e, op, c, v = gas(r[m], ang[m], ri, re, semilla, **k)
        col = rampa(c, BRASA)
        if modifica and orden == 0:
            e, op, col = modifica(r[m], ang[m], e, op, col, v)
        luz[m] += (paso[m] * e)[:, None] * col * 2.3
        paso[m] *= 1 - op
        if orden == 0:
            primero = (np.where(m, r, 0), ang)
    return luz, paso, primero


def baja(x, ss):
    if ss == 1:
        return x
    return x.reshape(x.shape[0] // ss, ss, x.shape[1] // ss, ss, *x.shape[2:]).mean(axis=(1, 3))


def estrellas(luz, libre, semilla=4, n=330, fuerza=.5):
    rng = np.random.default_rng(semilla)
    for x, y, v, f in zip(rng.integers(3, W - 3, n), rng.integers(3, H - 3, n), rng.random(n) ** 5, rng.random(n)):
        if not libre[y, x]:
            continue
        c = (TINTA if f < .6 else color("#b9cdf5")) * (v * fuerza + .015)
        luz[y, x] += c
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            luz[y + dy, x + dx] += c * .22
    return luz


def revela(luz, expo=.95, halo=(.16, .13, .07)):
    x = luz + halo[0] * desenfoque(luz, 7) + halo[1] * desenfoque(luz, 34) + halo[2] * desenfoque(luz, 120)
    x = np.maximum(x, 0) * expo
    return a_srgb(x * (2.51 * x + .03) / (x * (2.43 * x + .59) + .14) + color("#050304"))


def glifo(nombre, tam, cx, cy, ancho=W, alto=H):
    m = svg(GLIFOS[nombre], int(tam), int(tam), "0 0 100 100")
    out = np.zeros((alto, ancho))
    x0, y0 = round(cx - tam / 2), round(cy - tam / 2)
    out[y0:y0 + m.shape[0], x0:x0 + m.shape[1]] = m
    return out


def texto(items, tam, peso=650, ancho=W, alto=H, espaciado=-.012, fuente="Geist"):
    c = "".join(f'<text x="{x}" y="{y}" text-anchor="middle" font-family="{fuente}" font-weight="{peso}" '
                f'font-size="{tam}" letter-spacing="{espaciado * tam}" {extra}>{t}</text>' for t, x, y, extra in items)
    return svg(c, ancho, alto)


def ventana(i, lado=334, borde=26):
    x, y = np.arange(W) + .5, np.arange(H) + .5
    f = lambda d: suave(0, borde, lado / 2 - np.abs(d))
    return f(y - 540)[:, None] * f(x - CENTROS[i])[None, :]


def herramientas(img, casilla=64, fuerza=.85):
    paso, y = casilla + 8, 744 + casilla / 2
    for s, x in zip(("firmware", "reiniciar", "apagar"), (960 - paso, 960, 960 + paso)):
        m = glifo(s, 30, x, y)
        img = img * (1 - .7 * np.clip(2.2 * desenfoque(m, 8), 0, 1))[..., None]
        m = m[..., None] * fuerza
        img = img * (1 - m) + np.array([247, 233, 212]) / 255 * m
    return img


CALIENTE = np.array([255, 243, 226]) / 255


def entrega(nombre, base, mascaras, destino, caliente=CALIENTE):
    destino.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(1)
    grano = (rng.random((H, W, 1)) - .5) / 255
    Image.fromarray(((np.clip(base + grano, 0, 1)) * 255).round().astype(np.uint8)).save(destino / f"{nombre}.webp", quality=95)
    for i, m in enumerate(mascaras):
        m = np.clip(m, 0, 1) * ventana(i)
        x0, y0 = CENTROS[i] - 167, 540 - 167
        rgb = np.broadcast_to((np.asarray(caliente) * 255).astype(np.uint8), (334, 334, 3))
        a = (m[y0:y0 + 334, x0:x0 + 334] * 255).round().astype(np.uint8)
        Image.fromarray(np.dstack([rgb, a]), "RGBA").save(destino / f"{nombre}_{i}.webp", quality=95, lossless=True)
