import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

from motor import *

SALIDA = Path(__file__).resolve().parent / "img"
SS = 2 if "--fino" in sys.argv else 1


def halo(m, *capas):
    return sum(p * desenfoque(m, s) for s, p in capas)


def surco():
    cam = Camara(1290, 250, 168, 24, 9, ss=SS)
    M = 168 / tema.B_CRITICO
    r0 = 16.2
    puestos = []
    for x in CENTROS:
        mejor = None
        for a in np.linspace(-1.5, 1.5, 3001):
            px, py = r0 * np.sin(a) * M, -r0 * np.cos(a) * np.sin(cam.el) * M
            X = px * np.cos(cam.giro) + py * np.sin(cam.giro)
            Y = -px * np.sin(cam.giro) + py * np.cos(cam.giro)
            d = abs(cam.cx + X - x)
            if mejor is None or d < mejor[0]:
                mejor = (d, a, cam.cx + X, cam.cy - Y)
        puestos.append(mejor[1:])
    return cam, M, r0, puestos


def c1():
    cam = Camara(960, 196, 178, 23, 0, ss=SS)
    M = 178 / tema.B_CRITICO
    r0 = 22.5
    angs = [np.arcsin((x - 960) / (r0 * M)) for x in CENTROS]
    radios = (54, 46, 50, 42)

    def mod(r, ang, e, op, col, v):
        ancho = np.full_like(r, .62)
        onda = np.zeros_like(r)
        for a in angs:
            d = (ang - a) * r0
            onda += .34 * np.sin(d * 2.1) * np.exp(-np.abs(d) / 5.5) * suave(0, .8, np.abs(d))
            ancho += 1.35 * np.exp(-(d / 2.6) ** 2)
        dist = np.abs(r - r0 - onda * np.sign(r - r0))
        hueco = suave(ancho * .72, ancho, dist)
        canto = np.exp(-((dist - ancho * 1.06) / .16) ** 2)
        e = e * hueco * (1 + 1.6 * canto)
        for a, R in zip(angs, radios):
            s = R / M
            fuera = r - r0
            lado = np.abs((ang - a) * r)
            som = suave(s * 1.05, s * .7, lado) * suave(0, .4, fuera) * np.exp(-np.maximum(fuera, 0) / 5)
            e = e * (1 - .93 * som)
        return e, op * (.15 + .85 * hueco), col

    luz, paso, _ = disco(cam, 4.6, 50, 7, mod, caida=7.0, brillo=.34, cola=.15, contraste=1.35, doppler=.3)
    luz, paso = baja(luz, SS), baja(paso, SS)
    luz = estrellas(luz, (paso > .97) & (np.hypot(*np.meshgrid(np.arange(W) - 960, np.arange(H) - 196)) > 330))
    img = revela(luz)
    Y, X = np.mgrid[0:H, 0:W] + .5
    masc = []
    for i, (a, R) in enumerate(zip(angs, radios)):
        cx, cy = CENTROS[i], 196 + r0 * M * np.cos(a) * np.sin(cam.el)
        x, y = (X - cx) / R, (Y - cy) / R
        d = np.hypot(x, y)
        dentro = np.clip((1 - d) * R + .5, 0, 1)
        z = np.sqrt(np.clip(1 - d * d, 0, 1))
        rng = np.random.default_rng(30 + i)
        rel = sum(p * ruido(x * f * (1.4 - .4 * z) + 50, y * f * (1.4 - .4 * z) + 50 + x * i, rng)
                  for f, p in ((1.3, .50), (3.1, .28), (7, .15), (17, .07)))
        gx, gy = np.gradient(rel, axis=1) * R, np.gradient(rel, axis=0) * R
        lx, ly = 960 - cx, 196 - cy
        n = np.hypot(lx, ly)
        lx, ly, lz = lx / n * .93, ly / n * .93, -.12
        dif = np.clip((x - gx * .07) * lx + (y - gy * .07) * ly + z * lz, 0, 1) ** .8
        suelo = np.clip(y * .6 + .25, 0, 1) * .05
        lum = (dif * (.35 + .9 * rel))[..., None] * color("#ffc796") * 1.5 + (suelo * (.4 + rel))[..., None] * color("#c25a1c")
        x1 = np.maximum(lum, 0)
        sup = a_srgb(x1 * (2.51 * x1 + .03) / (x1 * (2.43 * x1 + .59) + .14) + color("#050304"))
        img = img * (1 - dentro[..., None]) + sup * dentro[..., None]
        borde = np.clip((x * lx + y * ly) / np.maximum(d, 1e-6), 0, 1)
        aro = np.exp(-((d - 1) * R / 2.6) ** 2) * (.15 + .85 * borde)
        luzl = halo(aro, (1, 1.0), (7, 1.2), (24, 1.6)) * (1 - .55 * dentro)
        estela = np.exp(-np.abs(np.hypot((X - 960) / M, (Y - 196) / M / np.sin(cam.el)) - r0) / .22) * np.exp(-np.abs(X - cx) / 80) * (1 - dentro)
        masc.append(luzl + .75 * estela)
    t = [(n, x, 196 + r0 * M * np.cos(a) * np.sin(cam.el) + R + 46, "") for n, x, a, R in zip(NOMBRES, CENTROS, angs, radios)]
    letra = texto(t, 27)
    img = img * (1 - .72 * np.clip(halo(letra, (9, 2.4)), 0, 1))[..., None]
    img = img * (1 - letra[..., None]) + np.array([240, 222, 198]) / 255 * letra[..., None] 
    entrega("surco", herramientas(img), masc, SALIDA)


def c2():
    cam = Camara(960, 178, 196, 25, 0, ss=SS)
    M = 196 / tema.B_CRITICO
    r0, S = 22.4, 46
    ancho, alto = int(2 * 1.3 * r0 * S), int(9 * S)
    angs = [np.arcsin((x - 960) / (r0 * M)) for x in CENTROS]
    estira = 2.5
    tam = 1.56 * S
    partes = []
    for n, a in zip(NOMBRES, angs):
        e = 1.04
        partes.append((n, 0, 0, f'transform="translate({ancho / 2 + a * r0 * S},{alto * .5 + tam * .36 * estira}) scale({e},{estira})"'))
    letras = texto(partes, tam, 700, ancho, alto, .02)
    solo = [texto([p], tam, 700, ancho, alto, .02) for p in partes]
    guardado = {}

    def mod(r, ang, e, op, col, v):
        u = ancho / 2 + ang * r0 * S
        w = alto / 2 + (r - r0) * S
        m = muestra(letras, u, w)
        carril = suave(3.5, 2.9, np.abs(r - r0))
        canto = np.exp(-((np.abs(r - r0) - 3.5) / .14) ** 2)
        e2 = e * (1 - .95 * carril) * (1 + 1.2 * canto)
        tinta = m * (.16 + .20 * v)
        col = col * (1 - m[:, None]) + BRASA[4] * m[:, None]
        return e2 + tinta, op, col

    luz, paso, (r, ang) = disco(cam, 4.6, 36, 3, mod, caida=5.5, brillo=.36, cola=.20, contraste=1.35, doppler=.25)
    rr, aa = r, ang
    u, w = ancho / 2 + aa * r0 * S, alto / 2 + (rr - r0) * S
    masc = []
    for s in solo:
        m = baja(np.where((rr > r0 - 4) & (rr < r0 + 4), muestra(s, u, w), 0), SS)
        masc.append(m * .97 + halo(m, (5, .5), (18, .75)) * (1 - m))
    luz, paso = baja(luz, SS), baja(paso, SS)
    luz = estrellas(luz, (paso > .97) & (np.hypot(*np.meshgrid(np.arange(W) - 960, np.arange(H) - 178)) > 360))
    entrega("escrito", herramientas(revela(luz)), masc, SALIDA)


def c3():
    D, el = 34.0, 7.0
    cam = Camara(960, 318, 232, el, 0, D=D, ss=SS)
    luz, paso, _ = disco(cam, 4.6, 33.2, 19, None, caida=7.5, brillo=.46, cola=.085, contraste=1.5, doppler=.25)
    luz = baja(luz, SS)
    Y, X = np.mgrid[0:H, 0:W] + .5
    e, f = np.radians(el), cam.f
    h = D * np.sin(e)
    up = (318 - Y) / f
    s = (h * np.cos(e) + up * h * np.sin(e)) / np.maximum(np.sin(e) - up * np.cos(e), 1e-4)
    s = np.where(up < np.tan(e), s, 1e3)
    prof = s * np.cos(e) + h * np.sin(e)
    q = (X - 960) / f * prof
    s0 = 12.9
    prof0 = s0 * np.cos(e) + h * np.sin(e)
    alto_l, an, gr = 2.25, 1.36, .42
    Ls, Lh = D * np.cos(e), 6.4

    def proy(ss_, qq, hh):
        dp = ss_ * np.cos(e) + (h - hh) * np.sin(e)
        return 960 + f * qq / dp, 318 - f * (ss_ * np.sin(e) - (h - hh) * np.cos(e)) / dp

    suelo = suave(1.0, 1.06, np.where(s < 900, 1.1, 0))
    qs = [(x - 960) / f * prof0 for x in CENTROS]
    sombra, luces = np.zeros((H, W)), []
    tex = [svg(GLIFOS[g], 600, 600, "0 0 100 100") for g in SIMBOLOS]
    k = (s0 - s) / np.maximum(Ls - s, 1e-3)
    for q0, t in zip(qs, tex):
        qp = q + (0 - q) * k
        hp = Lh * k
        dentro = suave(an / 2 + .03, an / 2 - .03, np.abs(qp - q0)) * suave(alto_l + .03, alto_l - .05, hp) * (s < s0) * (hp >= 0)
        sombra = np.maximum(sombra, dentro)
        g = muestra(t, ((qp - q0) / 1.0 + .5) * 600, (.5 - (hp - 1.28) / 1.0) * 600) * (s < s0)
        luces.append(g)
    gl_suelo = np.maximum.reduce(luces)
    luz = luz * (1 - .90 * sombra[..., None] * suelo[..., None])
    lejos = np.exp(-(s0 - np.minimum(s, s0)) / 1.5)
    luz += (desenfoque(gl_suelo, 9) * lejos * .10)[..., None] * BRASA[3]
    fondo = luz.copy()
    cara = np.zeros((H, W))
    def poli(pts):
        return svg('<polygon points="' + " ".join(f"{a:.2f},{b:.2f}" for a, b in pts) + '"/>', W, H)
    masc = []
    for i, (q0, t) in enumerate(zip(qs, tex)):
        lado = -np.sign(q0)
        c = [proy(s0, q0 + a * an / 2, b * alto_l) for a, b in ((-1, 0), (1, 0), (1, 1), (-1, 1))]
        frente = poli(c)
        costado = poli([proy(s0, q0 + lado * an / 2, 0), proy(s0 + gr, q0 + lado * an / 2, 0),
                        proy(s0 + gr, q0 + lado * an / 2, alto_l), proy(s0, q0 + lado * an / 2, alto_l)])
        dp = f / prof0
        hh = (proy(s0, q0, 0)[1] - Y) / dp
        qq = (X - proy(s0, q0, 0)[0]) / dp
        g = muestra(t, (qq / 1.0 + .5) * 600, (.5 - (hh - 1.28) / 1.0) * 600) * frente
        rng = np.random.default_rng(60 + i)
        vet = ruido(hh * 34 + 20, qq * 3 + 20, rng) * .6 + ruido(hh * 120 + 9, qq * 9 + 9, rng) * .4
        piedra = (.0035 + .006 * vet * suave(1.4, 0, hh))[..., None] * BRASA[3]
        canto = np.clip(desenfoque(1 - frente, 1.3) * frente * 2, 0, 1)
        piedra = piedra + (canto * suave(-.2, 2.2, hh) * .05)[..., None] * BRASA[3]
        luz = luz * (1 - frente[..., None]) + piedra * frente[..., None]
        sol = (.07 + .13 * suave(0, 2.2, hh) + .03 * vet)[..., None] * BRASA[3]
        cs = costado * (1 - frente)
        luz = luz * (1 - cs[..., None]) + sol * cs[..., None]
        brillo = .13 + .10 * suave(0, 2, hh)
        luz = luz * (1 - g[..., None]) + (g * brillo)[..., None] * BRASA[3]
        m = g * .98 + halo(g, (4, .55), (16, .7), (40, .5)) * (1 - g)
        haz = desenfoque(luces[i], 9) * np.exp(-(s0 - np.minimum(s, s0)) / 1.8) * .9
        masc.append(np.clip(m, 0, 1) + haz * (1 - frente))
    luz = estrellas(luz, (paso if SS == 1 else baja(paso, SS)) > .995) if False else luz
    img = revela(luz, 1.0, (.14, .10, .05))
    t = texto([(n, x, 736, "") for n, x in zip(NOMBRES, CENTROS)], 27)
    img = img * (1 - .7 * np.clip(halo(t, (9, 2.2)), 0, 1))[..., None]
    img = img * (1 - t[..., None]) + np.array([240, 222, 198]) / 255 * t[..., None]
    entrega("monolitos", herramientas(img, 128), masc, SALIDA)


def c4():
    cam = Camara(960, 408, 384, 9.5, 0, ss=SS)
    luz, paso, _ = disco(cam, 4.6, 24, 23, None, caida=3.3, brillo=.36, cola=.10, contraste=1.2, doppler=.2)
    luz, paso = baja(luz, SS), baja(paso, SS)
    luz = estrellas(luz, (paso > .97) & (np.hypot(*np.meshgrid(np.arange(W) - 960, np.arange(H) - 408)) > 760))
    tam, cy = 124, 538
    g = [glifo(s, tam, x, cy) for s, x in zip(SIMBOLOS, CENTROS)]
    todo = np.maximum.reduce(g)
    disc = np.zeros((H, W))
    Y, X = np.mgrid[0:H, 0:W] + .5
    contra = np.clip(halo(todo, (3, 1.1), (10, .7)) * (1 - todo), 0, 1)
    luz = luz * (1 + 2.6 * contra[..., None]) + (contra * .16)[..., None] * BRASA[3]
    borde = np.clip(desenfoque(1 - todo, 1.4) * todo * 2, 0, 1)
    luz = luz * (1 - todo[..., None]) + (borde * .10)[..., None] * BRASA[3]
    img = revela(luz, .95, (.10, .10, .06))
    img = img * (1 - .94 * todo[..., None]) + np.array([7, 3, 2]) / 255 * .94 * todo[..., None]
    masc = []
    for gi, x in zip(g, CENTROS):
        masc.append(halo(gi, (3, 1.5), (12, 1.1), (30, 1.0)) * (1 - gi))
    t = texto([(n, x, 690, "") for n, x in zip(NOMBRES, CENTROS)], 27)
    img = img * (1 - .7 * np.clip(halo(t, (9, 2.2)), 0, 1))[..., None]
    img = img * (1 - t[..., None]) + np.array([247, 233, 212]) / 255 * t[..., None]
    entrega("eclipses", herramientas(img), masc, SALIDA)


def c5():
    Y, X = np.mgrid[0:H, 0:W] + .5
    R, cx, cy = 1650., 960., 2110.
    d = np.hypot(X - cx, Y - cy) - R
    th = np.arctan2(X - cx, cy - Y)
    rng = np.random.default_rng(5)
    vari = ruido(th * 60 + 90, np.zeros_like(th) + 3, rng) * .5 + ruido(th * 260 + 90, np.zeros_like(th) + 9, rng) * .5
    punta = np.exp(-(th / .33) ** 4)
    linea = np.exp(-(d / 1.15) ** 2) * (.45 + .75 * vari) * punta * 1.5
    linea += np.exp(-((d - 9) / 1.0) ** 2) * .16 * (.3 + vari) * punta + np.exp(-((d - 15.5) / .8) ** 2) * .05 * punta
    velo = np.where(d > 0, np.exp(-d / 95) * .030 + np.exp(-d / 320) * .010, np.exp(d / 12) * .012) * punta
    pelo = ruido(np.clip(d, 0, 900) ** .72 * 1.4 + 20, th * 30 + 50, rng)
    luz = (linea[..., None] * BRASA[4] + (velo * (.45 + 1.1 * pelo))[..., None] * BRASA[3] * 1.5)
    ang = [np.arcsin((x - cx) / R) for x in CENTROS]
    masc = []
    for x, a in zip(CENTROS, ang):
        y = cy - R * np.cos(a)
        dl = (X - x) * np.cos(a) + (Y - y) * np.sin(a)
        dn = np.hypot(X - x, Y - y)
        perla = np.exp(-(dn / 5.5) ** 2) * 1.5
        luz += perla[..., None] * BRASA[5] + (np.exp(-dn / 13) * .10)[..., None] * BRASA[3]
        arco = np.exp(-(np.abs(d) / 2.4) ** 1.6) * np.exp(-(dl / 105) ** 2)
        punto = np.exp(-(dn / 13) ** 2) * 1.6 + np.exp(-dn / 20) * .8 + suave(150, 0, dn) ** 2 * .12
        masc.append(arco + punto)
    libre = d > 30
    luz = estrellas(luz, libre, 9, 420, .6)
    img = revela(luz, 1.0)
    items = [(n, x, cy - R * np.cos(a) + 78, "") for n, x, a in zip(NOMBRES, CENTROS, ang)]
    t = texto(items, 33, 600)
    img = img * (1 - t[..., None]) + np.array([240, 226, 206]) / 255 * t[..., None]
    entrega("trazo", herramientas(img), masc, SALIDA)


def c6():
    hor = 596
    cam = Camara(960, 208, 150, 5.5, -11, ss=SS)
    luz, paso, _ = disco(cam, 4.6, 17, 31, None, caida=8, brillo=.42, cola=.05, contraste=1.35, doppler=.35)
    luz, paso = baja(luz, SS), baja(paso, SS)
    rad = np.hypot(*np.meshgrid(np.arange(W) - 960, np.arange(H) - 208))
    luz = estrellas(luz, (paso > .97) & (rad > 330), 12, 420)
    Y, X = np.mgrid[0:H, 0:W] + .5
    bruma = np.exp(-np.abs(hor - Y) / 70) * np.exp(-((X - 960) / 620) ** 2) * .055 + np.exp(-np.abs(hor - Y) / 16) * np.exp(-((X - 960) / 760) ** 2) * .05
    luz += bruma[..., None] * BRASA[3]
    tam = 104
    base = hor - 8
    g = [glifo(s, tam, x, base - tam / 2) for s, x in zip(SIMBOLOS, CENTROS)]
    todo = np.maximum.reduce(g)
    luz = luz * (1 - todo[..., None]) + (todo * .34)[..., None] * BRASA[4]
    rng = np.random.default_rng(77)
    z = 1 / np.maximum(Y - hor, .6)
    px, pz = (X - 960) * z * 34, z * 5200
    ola = sum(p * (ruido(px * f + 400, pz * f * .55 + 30, rng) - .5) for f, p in ((.10, 1.0), (.26, .5), (.7, .2)))
    prox = np.clip((Y - hor) / (H - hor), 0, 1)
    dy = ola * (9 + 62 * prox)
    dx = ola * (3 + 10 * prox)

    def refleja(img):
        ys = np.clip(hor - (Y - hor) * 1.0 + dy, 0, hor - 1)
        xs = np.clip(X + dx, 0, W - 2)
        if img.ndim == 2:
            r = muestra(img, xs, ys)
        else:
            r = np.dstack([muestra(img[..., c], xs, ys) for c in range(3)])
        return r
    agua = Y >= hor
    fres = (.80 - .42 * prox) * (.62 + .9 * np.clip(ola + .45, 0, 1))
    suav = luz * .6 + .4 * np.dstack([desenfoque(luz[..., c], 5) for c in range(3)])
    luz = np.where(agua[..., None], refleja(suav) * fres[..., None], luz)
    img = revela(luz, 1.0, (.15, .12, .07))
    masc = []
    for gi in g:
        m = gi * .98 + halo(gi, (4, .6), (16, .7), (44, .55)) * (1 - gi)
        re = refleja(np.clip(gi + halo(gi, (6, .5), (20, .4)), 0, 1)) * fres * 1.15
        masc.append(np.where(agua, re, m))
    t = texto([(n, x, 742, "") for n, x in zip(NOMBRES, CENTROS)], 27)
    img = img * (1 - .75 * np.clip(halo(t, (10, 2.4)), 0, 1))[..., None]
    img = img * (1 - t[..., None]) + np.array([247, 233, 212]) / 255 * t[..., None]
    entrega("marea", herramientas(img), masc, SALIDA)


TODOS = {"surco": c1, "escrito": c2, "monolitos": c3, "eclipses": c4, "trazo": c5, "marea": c6}


def corre(n):
    TODOS[n]()
    return n


if __name__ == "__main__":
    pedidos = [a for a in sys.argv[1:] if a in TODOS] or list(TODOS)
    with ProcessPoolExecutor(2) as ex:
        for n in ex.map(corre, pedidos):
            print("listo", n)
