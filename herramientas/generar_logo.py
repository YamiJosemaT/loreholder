"""Dibuja el logo del proyecto para CurseForge (400x400, PNG).

CurseForge no admite imágenes con copyright en el logo, así que es un dibujo original hecho con
código, sin arte de Blizzard. Misma estética que el de «Druid: Fang Form» (marco y medallón
dorados, nombre en una placa): un libro abierto del que sale luz, con una estrella encima.

Se dibuja a 4 veces el tamaño y se reduce al final, para que los bordes salgan suaves.

Resultado: arte/logo.png
Uso (con el .venv del proyecto: Pillow y numpy):
  .venv\\Scripts\\python herramientas\\generar_logo.py
"""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

PROYECTO = Path(__file__).resolve().parent.parent
DESTINO = PROYECTO / "arte" / "logo.png"
FUENTE = Path("C:/Windows/Fonts/CASTELAR.TTF")
TAMANO = 400
E = 4  # escala de trabajo
S = TAMANO * E

rng = np.random.default_rng(60)  # fijo: siempre sale igual

YY, XX = np.mgrid[0:S, 0:S].astype(np.float32) / E  # coordenadas de diseño (0-400)


# ------------------------------------------------------------------------------------------
# Utilidades
# ------------------------------------------------------------------------------------------

def p(x, y):
    return (x * E, y * E)


def mascara(dibujar) -> np.ndarray:
    """Máscara 0-1 a partir de una función que dibuja en blanco sobre un ImageDraw."""
    imagen = Image.new("L", (S, S), 0)
    dibujar(ImageDraw.Draw(imagen))
    return np.asarray(imagen, dtype=np.float32) / 255


def desenfocar(a: np.ndarray, sigma: float) -> np.ndarray:
    """Desenfoque gaussiano aproximado (tres pasadas de caja), sigma en unidades de diseño."""
    sigma *= E
    if sigma < 0.5:
        return a
    r = max(1, int(round(((4 * sigma * sigma + 1) ** 0.5 - 1) / 2)))
    for eje in (0, 1):
        a = np.moveaxis(a, eje, 0)
        for _ in range(3):
            relleno = [(r + 1, r)] + [(0, 0)] * (a.ndim - 1)
            c = np.cumsum(np.pad(a, relleno, mode="edge"), axis=0)
            a = (c[2 * r + 1:] - c[:-2 * r - 1]) / (2 * r + 1)
        a = np.moveaxis(a, 0, eje)
    return a


def mapa(valores: np.ndarray, paradas, colores) -> np.ndarray:
    """Pasa valores 0-1 a colores RGB interpolando entre paradas."""
    colores = np.asarray(colores, dtype=np.float32) / 255
    return np.stack([np.interp(valores, paradas, colores[:, c]) for c in range(3)], axis=-1)


def pintar(lienzo, m, color):
    m = m[..., None]
    return lienzo * (1 - m) + np.asarray(color, dtype=np.float32) * m


def sumar_luz(lienzo, luz):
    """Mezcla «screen»: aclara sin quemar."""
    return 1 - (1 - lienzo) * (1 - np.clip(luz, 0, 1))


def relieve(m: np.ndarray, radio: float, fuerza: float = 1.0) -> np.ndarray:
    """Sombreado de relieve (luz desde arriba a la izquierda), de -1 a 1 aprox."""
    altura = desenfocar(m, radio)
    gy, gx = np.gradient(altura)
    luz = (-gx - gy) * (E * radio * 2.2) * fuerza
    return np.clip(luz, -1, 1)


ORO = ([0, 0.3, 0.55, 0.8, 1], [(40, 22, 6), (122, 74, 20), (205, 150, 52), (250, 214, 120), (255, 246, 210)])
PERGAMINO = ([0, 0.4, 0.75, 1], [(92, 62, 34), (186, 150, 100), (238, 216, 170), (255, 248, 226)])


def material(m, paleta, radio, base=0.5, fuerza=1.0, brillo_vertical=0.0, y0=0, y1=400):
    """Relleno con volumen: tono base + relieve (+ un degradado de arriba abajo)."""
    t = base + 0.42 * relieve(m, radio, fuerza)
    if brillo_vertical:
        t = t + brillo_vertical * (0.5 - np.clip((YY - y0) / (y1 - y0), 0, 1))
    return mapa(np.clip(t, 0, 1), *paleta)


def borde(m: np.ndarray, grosor: float) -> np.ndarray:
    """Anillo exterior de una máscara (para marcos y contornos)."""
    # Se erosiona con un desenfoque y un umbral (más rápido que MinFilter); fuera de la imagen
    # cuenta como vacío, para que también haya borde junto a los límites del lienzo.
    g = int(grosor * E) + 4
    ampliada = np.pad(m, g)
    dentro = desenfocar(ampliada, grosor / 2)[g:-g, g:-g]
    dentro = np.clip((dentro - 0.97) * 40, 0, 1)
    return np.clip(m - dentro, 0, 1)


def curva(p0, p1, p2, pasos=60):
    t = np.linspace(0, 1, pasos)[:, None]
    return (1 - t) ** 2 * np.array(p0) + 2 * (1 - t) * t * np.array(p1) + t ** 2 * np.array(p2)


def pagina(lado, sube=0.0, margen=0.0):
    """Contorno de una página del libro abierto. lado: -1 izquierda, 1 derecha."""
    x = lambda d: 200 + lado * d
    arriba = curva((x(margen), 158 - sube), (x(48), 128 - sube), (x(98 - margen), 146 - sube))
    abajo = curva((x(98 - margen), 224 - sube), (x(48), 206 - sube), (x(margen), 238 - sube))
    return [p(*q) for q in np.concatenate([arriba, abajo])]


# ------------------------------------------------------------------------------------------
# Dibujo
# ------------------------------------------------------------------------------------------

def poner(lienzo, m, relleno):
    return lienzo * (1 - m[..., None]) + relleno * m[..., None]


def main() -> None:
    # --- Fondo granate, oscuro en los bordes, con manchas como de pintura ---
    distancia = np.hypot(XX - 200, (YY - 175) * 1.1) / 260
    base = mapa(np.clip(distancia, 0, 1), [0, 0.45, 1], [(112, 34, 30), (58, 16, 18), (16, 5, 8)])
    ruido = desenfocar(rng.standard_normal((S, S)).astype(np.float32), 18)
    ruido = ruido / (np.abs(ruido).max() + 1e-6)
    lienzo = np.clip(base * (1 + 0.35 * ruido)[..., None], 0, 1)

    # --- Medallón azul noche con rayos de luz que salen del libro ---
    cx, cy, radio = 200, 172, 134
    rho = np.hypot(XX - cx, YY - cy)
    dentro = np.clip(radio - rho + 0.5, 0, 1)
    interior = mapa(np.clip(rho / radio, 0, 1), [0, 1], [(28, 52, 104), (6, 10, 32)])
    rho_l = np.hypot(XX - 200, YY - 190)
    angulo = np.arctan2(YY - 190, XX - 200)
    rayos = (0.5 + 0.5 * np.cos(14 * angulo)) ** 2 * np.exp(-rho_l / 95) * (YY < 200)
    luz = 0.75 * np.exp(-((rho_l / 70) ** 2)) + 0.8 * rayos
    interior = sumar_luz(interior, luz[..., None] * np.array([1.0, 0.78, 0.36]))
    lienzo = poner(lienzo, dentro, interior)
    anillo = np.clip(radio + 13 - rho, 0, 1) * np.clip(rho - radio + 0.5, 0, 1)
    lienzo = pintar(lienzo, desenfocar(anillo, 4) * 0.8, (0, 0, 0))
    lienzo = poner(lienzo, anillo, material(anillo, ORO, 3, base=0.62))

    # --- Libro: tapas, canto de las hojas y páginas ---
    def ambos(**kw):
        return mascara(lambda d: [d.polygon(pagina(lado, **kw), fill=255) for lado in (-1, 1)])

    tapa = mascara(lambda d: [
        d.polygon([(200 * E + (x - 200 * E) * 1.09, (y - 190 * E) * 1.07 + 199 * E) for x, y in pagina(lado)],
                  fill=255) for lado in (-1, 1)])
    lienzo = pintar(lienzo, desenfocar(tapa, 6) * 0.8, (0, 0, 0))
    cuero = ([0, 0.5, 1], [(40, 6, 8), (134, 28, 26), (230, 120, 90)])
    lienzo = poner(lienzo, tapa, material(tapa, cuero, 3, base=0.45))
    filo = borde(tapa, 2.5)
    lienzo = poner(lienzo, filo, material(filo, ORO, 1.2, base=0.6))
    for sube, tono in ((-5, 0.38), (-2.5, 0.5)):
        hojas = ambos(sube=sube)
        lienzo = poner(lienzo, hojas, material(hojas, PERGAMINO, 1.5, base=tono))
    paginas = ambos()
    papel = material(paginas, PERGAMINO, 5, base=0.72, fuerza=0.8)
    lomo = np.exp(-(((XX - 200) / 11) ** 2))[..., None]
    lienzo = poner(lienzo, paginas, papel * (1 - 0.55 * lomo))

    # Renglones, y una inicial dorada en la página izquierda.
    def renglones(d):
        for lado in (-1, 1):
            for n in range(6):
                y = 160 + n * 10.5
                desde = 40 if lado == -1 and n < 2 else 16
                hasta = 84 if n != 5 else 54
                a, b = (desde, hasta) if lado == 1 else (100 - hasta, 100 - desde)
                puntos = [(200 + lado * x, y - 20 * np.sin(np.pi * min(x, 90) / 98) * 0.75 + 4)
                          for x in np.linspace(a, b, 24)]
                d.line([p(*q) for q in puntos], fill=255, width=int(2.4 * E))

    lienzo = pintar(lienzo, mascara(renglones) * paginas * 0.62, (0.36, 0.2, 0.1))

    # --- Estrella dorada sobre el libro ---
    def estrella(cx, cy, largo, corto):
        puntos = []
        for k in range(8):
            r = (largo if k % 2 == 0 else corto)
            a = np.pi / 4 * k - np.pi / 2
            puntos.append(p(cx + r * np.cos(a), cy + r * np.sin(a)))
        return puntos

    astro = mascara(lambda d: d.polygon(estrella(200, 96, 36, 11), fill=255))
    lienzo = sumar_luz(lienzo, desenfocar(astro, 9)[..., None] * np.array([1.0, 0.8, 0.4]) * 1.3)
    lienzo = pintar(lienzo, desenfocar(astro, 2) * 0.5, (0.2, 0.1, 0))
    lienzo = poner(lienzo, astro, material(astro, ORO, 4, base=0.75, fuerza=1.3))

    # --- Placa con el nombre ---
    placa = mascara(lambda d: d.polygon([p(16, 306), p(46, 268), p(354, 268), p(384, 306), p(354, 344), p(46, 344)], fill=255))
    lienzo = pintar(lienzo, desenfocar(placa, 5) * 0.9, (0, 0, 0))
    lienzo = poner(lienzo, placa, mapa(np.clip((YY - 268) / 76, 0, 1), [0, 1], [(24, 40, 78), (6, 10, 28)]))
    marco_placa = borde(placa, 5)
    lienzo = poner(lienzo, marco_placa, material(marco_placa, ORO, 2.5, base=0.6))
    fuente = ImageFont.truetype(str(FUENTE), int(36 * E))
    letras = mascara(lambda d: d.text(p(200, 306), "LOREHOLDER", font=fuente, anchor="mm", fill=255))
    contorno = mascara(lambda d: d.text(p(200, 306), "LOREHOLDER", font=fuente, anchor="mm", fill=255,
                                        stroke_width=int(2.4 * E), stroke_fill=255))
    lienzo = pintar(lienzo, desenfocar(contorno, 2.5) * 0.9, (0, 0, 0))
    lienzo = pintar(lienzo, contorno, (0.06, 0.03, 0.0))
    lienzo = poner(lienzo, letras, material(letras, ORO, 1.2, base=0.66, brillo_vertical=0.5, y0=290, y1=322))

    # --- Marco exterior dorado con joyas en las esquinas ---
    exterior = mascara(lambda d: d.rounded_rectangle([*p(0, 0), *p(399.75, 399.75)], radius=22 * E, fill=255))
    marco = borde(exterior, 13)
    lienzo = pintar(lienzo, desenfocar(borde(exterior, 20), 4) * 0.8, (0, 0, 0))
    lienzo = poner(lienzo, marco, material(marco, ORO, 4, base=0.58))
    zafiro = ([0, 0.5, 1], [(8, 20, 70), (50, 110, 220), (210, 235, 255)])
    for tx, ty in ((24, 24), (376, 24), (24, 376), (376, 376)):
        joya = mascara(lambda d, tx=tx, ty=ty: d.ellipse([*p(tx - 9, ty - 9), *p(tx + 9, ty + 9)], fill=255))
        lienzo = pintar(lienzo, desenfocar(joya, 2.5) * 0.8, (0, 0, 0))
        lienzo = poner(lienzo, joya, material(joya, zafiro, 3, base=0.55, fuerza=1.4))
        aro = borde(joya, 2.2)
        lienzo = poner(lienzo, aro, material(aro, ORO, 1, base=0.65))

    # Fuera de las esquinas redondeadas: transparente.
    rgba = np.dstack([np.clip(lienzo, 0, 1), exterior])
    imagen = Image.fromarray((rgba * 255).round().astype(np.uint8), "RGBA")
    imagen = imagen.resize((TAMANO, TAMANO), Image.Resampling.LANCZOS)
    imagen = imagen.filter(ImageFilter.UnsharpMask(radius=1.2, percent=60, threshold=2))
    DESTINO.parent.mkdir(parents=True, exist_ok=True)
    imagen.save(DESTINO, format="PNG")
    print(f"Logo guardado: {DESTINO.relative_to(PROYECTO)} ({TAMANO}x{TAMANO})")


if __name__ == "__main__":
    main()
