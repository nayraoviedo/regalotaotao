"""Más accesorios: lentes, audífonos, cuernitos, collares… para los gatitos
grandes, y accesorios chiquitos para los gatitos bebés.

Los de los grandes son capas de 80×104 (×8), una por gatito, como en
generar.py: ropa_<id>_naranja.png y ropa_<id>_blanco.png.

Los de los bebés van sobre el sprite del bebé (10×9, ×8), uno por cuadro
del paseo: ropa_mini_<id>_a.png, _b.png y _zz.png (dormido). Mientras
duermen no se ven los lentes ni lo del cuello.

Cada PNG se puede reemplazar por un dibujo propio con el mismo nombre.

Uso:  python3 assets/dibujos_editables/casita/generar_accesorios.py
"""

from PIL import Image

from generar import (
    AMARILLO, AMARILLO_OSC, AZUL, AZUL_CLARO, AZUL_OSC, BLANCO, CIELO,
    CIELO_CLARO, ESCALA, GATITO_POS, GRIS, GRIS_CLARO, MADERA, MADERA_OSC,
    ROSA, ROSA_OSC, SALIDA, TRAZO, Capa,
)
from generar_cuartos import ROJO, ROJO_OSC
from generar_extras import DORADO

PERLA = (250, 244, 228)
LENTE_OSCURO = (50, 56, 80)
LENTE_BRILLO = (140, 150, 190)
CAFE_GIRASOL = (120, 76, 40)


def _filas(c, x, y, filas, paleta):
    c.sprite(x, y, filas, paleta)


# ================================================================ gatitos grandes
# Los lentes van en (x + 2, y + 5): 16 columnas, los ojos en las columnas
# 2-3 y 12-13 de las filas 1-2.
def lentes_redondos(c, x, y):
    _filas(c, x + 2, y + 5, [
        ".ddd........ddd.",
        "d...dddddddd...d",
        "d...d......d...d",
        ".ddd........ddd.",
    ], {"d": DORADO})


def lentes_corazon(c, x, y):
    _filas(c, x + 2, y + 5, [
        "rr.rr......rr.rr",
        "rpppRRRRRRRRpppr",
        ".rpr........rpr.",
        "..r..........r..",
    ], {"r": ROJO, "R": ROJO_OSC, "p": ROSA})


def lentes_estrella(c, x, y):
    _filas(c, x + 2, y + 4, [
        "..y..........y..",
        "yyyyy......yyyyy",
        "yhhhyooooooyhhhy",
        ".yhy........yhy.",
        "y...y......y...y",
    ], {"y": AMARILLO, "o": AMARILLO_OSC, "h": (252, 236, 170)})


def lentes_pasta(c, x, y):
    _filas(c, x + 2, y + 5, [
        "bbbbb......bbbbb",
        "b...bbbbbbbb...b",
        "b...b......b...b",
        "bbbbb......bbbbb",
    ], {"b": AZUL})


def monoculo(c, x, y):
    _filas(c, x + 13, y + 5, [
        ".ddd.",
        "d...d",
        "d...d",
        ".ddd.",
        "....d",
        "....d",
        "...d.",
    ], {"d": DORADO})


def antifaz_dormir(c, x, y):
    _filas(c, x + 2, y + 5, [
        "bbbbbbbbbbbbbbbb",
        "bwwwbbbbbbbbwwwb",
        "bbbbbbbbbbbbbbbb",
    ], {"b": AZUL_CLARO, "w": BLANCO})


def audifonos(c, x, y):
    # El arco por encima de la cabeza y las orejeras a los lados.
    c.hline(x + 5, y - 1, 10, AZUL)
    c.px(x + 4, y, AZUL)
    c.px(x + 15, y, AZUL)
    for j in range(1, 4):
        c.px(x + 2, y + j, AZUL)
        c.px(x + 17, y + j, AZUL)
    for lado in (0, 17):
        _filas(c, x + lado, y + 4, [
            "bbb",
            "byb",
            "byb",
            "bbb",
        ], {"b": AZUL, "y": AMARILLO})


def cuernos_reno(c, x, y):
    izq = [(4, -1), (4, -2), (3, -3), (3, -4), (5, -3), (6, -4), (2, -4), (4, 0)]
    for (i, j) in izq:
        c.px(x + i, y + j, MADERA_OSC if j == -1 or j == 0 else MADERA)
        c.px(x + 19 - i, y + j, MADERA_OSC if j == -1 or j == 0 else MADERA)


def tiara(c, x, y):
    _filas(c, x + 6, y, [
        "...yy...",
        ".y.yy.y.",
        "yyyccyyy",
    ], {"y": AMARILLO, "c": CIELO})


def girasol(c, x, y):
    _filas(c, x + 14, y - 1, [
        ".yyy.",
        "yymyy",
        "ymmmy",
        "yymyy",
        ".yyy.",
    ], {"y": AMARILLO, "m": CAFE_GIRASOL})


def collar_perlas(c, x, y):
    for k, i in enumerate(range(5, 15)):
        c.px(x + i, y + 10, PERLA if k % 2 == 0 else GRIS)
    c.px(x + 9, y + 11, PERLA)
    c.px(x + 10, y + 11, PERLA)
    c.px(x + 9, y + 12, GRIS)
    c.px(x + 10, y + 12, GRIS)


def corbata(c, x, y):
    _filas(c, x + 8, y + 10, [
        ".kk.",
        ".bb.",
        "bbyb",
        "bybb",
        ".bb.",
    ], {"k": AZUL_OSC, "b": AZUL, "y": AMARILLO})


def collar_corazon(c, x, y):
    c.hline(x + 5, y + 10, 10, ROJO)
    _filas(c, x + 8, y + 11, [
        "y..y",
        "yyyy",
        ".yy.",
    ], {"y": AMARILLO})


def collar_estrella(c, x, y):
    c.hline(x + 5, y + 10, 10, AZUL)
    _filas(c, x + 8, y + 11, [
        ".yy.",
        "yyyy",
        "y..y",
    ], {"y": AMARILLO})


GRANDES = {
    "lentes_redondos": lentes_redondos,
    "lentes_corazon": lentes_corazon,
    "lentes_estrella": lentes_estrella,
    "lentes_pasta": lentes_pasta,
    "monoculo": monoculo,
    "antifaz_dormir": antifaz_dormir,
    "audifonos": audifonos,
    "cuernos_reno": cuernos_reno,
    "tiara": tiara,
    "girasol": girasol,
    "collar_perlas": collar_perlas,
    "corbata": corbata,
    "collar_corazon": collar_corazon,
    "collar_estrella": collar_estrella,
}


# ================================================================ bebés
# El sprite del bebé (ver generar_bebes.py):
#   despierto: orejas en las columnas 1 y 8 (filas 0-1), ojos en (2, 3) y
#   (7, 3), mentón en la fila 5.
#   dormido: orejas en (1, 3) y (4, 3), cabeza desde la fila 4.
def _bebe(pixeles_despierto, pixeles_dormido=()):
    return {"a": pixeles_despierto, "b": pixeles_despierto, "zz": pixeles_dormido}


K = AZUL
MINI = {
    "mini_lentes": _bebe([
        (2, 2, K), (7, 2, K),
        (1, 3, K), (3, 3, K), (4, 3, K), (5, 3, K), (6, 3, K), (8, 3, K),
    ]),
    "mini_lentes_sol": _bebe([
        (1, 3, LENTE_OSCURO), (2, 3, LENTE_OSCURO), (3, 3, LENTE_OSCURO),
        (4, 3, K), (5, 3, K),
        (6, 3, LENTE_OSCURO), (7, 3, LENTE_OSCURO), (8, 3, LENTE_OSCURO),
        (2, 4, LENTE_BRILLO), (7, 4, LENTE_BRILLO),
    ]),
    "mini_lacito": _bebe(
        [(7, 0, ROJO), (9, 0, ROJO), (8, 0, ROJO_OSC), (7, 1, ROJO), (9, 1, ROJO)],
        [(3, 2, ROJO), (5, 2, ROJO), (4, 2, ROJO_OSC)],
    ),
    "mini_corona": _bebe(
        [(3, 0, AMARILLO), (6, 0, AMARILLO), (3, 1, AMARILLO), (4, 1, ROJO),
         (5, 1, AMARILLO), (6, 1, AMARILLO)],
        [(1, 2, AMARILLO), (3, 2, AMARILLO), (1, 3, AMARILLO), (2, 3, AMARILLO),
         (3, 3, AMARILLO)],
    ),
    "mini_gorrito": _bebe(
        [(4, 0, BLANCO), (5, 0, BLANCO)]
        + [(i, 1, AZUL_CLARO) for i in range(2, 8)]
        + [(i, 2, BLANCO) for i in range(1, 9)],
        [(2, 2, BLANCO)]
        + [(i, 3, AZUL_CLARO) for i in range(0, 6)]
        + [(i, 4, BLANCO) for i in range(0, 7)],
    ),
    "mini_flor": _bebe(
        [(1, 0, BLANCO), (0, 1, BLANCO), (2, 1, BLANCO), (1, 1, AMARILLO)],
        [(4, 2, BLANCO), (3, 3, BLANCO), (5, 3, BLANCO), (4, 3, AMARILLO)],
    ),
    "mini_cascabel": _bebe(
        [(i, 5, ROJO) for i in range(2, 8)]
        + [(4, 6, AMARILLO), (5, 6, AMARILLO_OSC)],
    ),
    "mini_bufanda": _bebe(
        [(i, 5, AZUL if i % 2 == 0 else AMARILLO) for i in range(1, 9)]
        + [(7, 6, AZUL), (7, 7, AMARILLO)],
    ),
}


def guardar_mini(nombre, pixeles):
    img = Image.new("RGBA", (10, 9), (0, 0, 0, 0))
    for (i, j, col) in pixeles:
        if 0 <= i < 10 and 0 <= j < 9:
            img.putpixel((i, j), col + (255,))
    img.resize((10 * ESCALA, 9 * ESCALA), Image.NEAREST).save(
        SALIDA / f"ropa_{nombre}.png", optimize=True)


def main():
    for g in GATITO_POS:
        x, y = GATITO_POS[g]
        for nombre, dibujar in GRANDES.items():
            c = Capa()
            dibujar(c, x, y)
            c.guardar(f"ropa_{nombre}_{g}")
    for nombre, cuadros in MINI.items():
        for cuadro, pixeles in cuadros.items():
            guardar_mini(f"{nombre}_{cuadro}", pixeles)


if __name__ == "__main__":
    main()
