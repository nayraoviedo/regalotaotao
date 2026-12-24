"""La terraza (pedido de nayra, 17-12-2026): un cuarto al aire libre arriba
de la pérgola, para ver las estrellas.

  cielo_terraza[_amanecer|_atardecer|_noche]   el cielo cambia con la hora
  piso_terraza_madera, piso_terraza_ladrillo   el piso
  cuarto_terraza                               la baranda (lo fijo)
  marco_terraza                                toldo a rayas y postes
  telescopio, telescopio_dorado                para mirar las estrellas
  cojines_terraza, puf_estrellas, manta_picnic en el piso
  guirnalda_terraza, farolitos_papel           lucecitas (con luz_<x> de noche)
  macetas_terraza, enredadera_flores           plantitas en la esquina

Para cambiar un dibujo basta con guardar otro PNG con el mismo nombre en
assets/casita/.

Uso:  python3 assets/dibujos_editables/casita/generar_terraza.py
"""

from generar import (
    ALTO, AMARILLO, AMARILLO_OSC, ANCHO, AZUL, AZUL_CLARO, AZUL_OSC, BLANCO,
    CREMA, MADERA, MADERA_CLARA, MADERA_OSC, PISO_FIN, ROSA, ROSA_OSC, TECHO,
    TERRACOTA, TERRACOTA_OSC, TRAZO, VERDE, VERDE_CLARO, VERDE_OSC, Capa,
)
from generar_cuartos import (
    cielo, cielo_atardecer_adorno, cielo_dia_adorno, cielo_noche_adorno,
)

PISO_INI = 50
LUZ = (255, 236, 150)


# ---------------------------------------------------------------- cielo
def amanecer_adorno(c):
    c.elipse(14, 44, 6, 6, (252, 220, 150))
    c.sprite(40, 22, ["..ppp..", ".pppppp"], {"p": (255, 236, 220)})
    c.sprite(58, 30, [".pp.", "pppp"], {"p": (255, 236, 220)})


def cielos():
    cielo([(170, 210, 240), (186, 220, 244), (202, 230, 248), (218, 238, 250)],
          cielo_dia_adorno).guardar("cielo_terraza")
    cielo([(200, 180, 220), (246, 196, 190), (252, 220, 190), (255, 236, 210)],
          amanecer_adorno).guardar("cielo_terraza_amanecer")
    cielo([(120, 110, 180), (220, 140, 160), (246, 180, 140), (250, 214, 160)],
          cielo_atardecer_adorno).guardar("cielo_terraza_atardecer")

    def noche(c):
        cielo_noche_adorno(c)
        for (x, y) in [(60, 22), (70, 34), (34, 44), (20, 24), (66, 44)]:
            c.px(x, y, BLANCO)

    cielo([(24, 30, 70), (34, 44, 96), (44, 58, 120)], noche).guardar(
        "cielo_terraza_noche")


# ---------------------------------------------------------------- piso
def piso(claro, oscuro, ladrillo=False):
    c = Capa()
    for y in range(PISO_INI, PISO_FIN):
        c.hline(2, y, ANCHO - 4, claro)
    if ladrillo:
        for y in range(PISO_INI, PISO_FIN, 5):
            c.hline(2, y, ANCHO - 4, oscuro)
            for x in range(2 + (y // 5) % 2 * 5, ANCHO - 2, 10):
                c.vline(x, y, 5, oscuro)
    else:
        for y in range(PISO_INI, PISO_FIN, 4):
            c.hline(2, y, ANCHO - 4, oscuro)
        for y in range(PISO_INI, PISO_FIN, 4):
            for x in range(6 + (y // 4) % 3 * 7, ANCHO - 2, 21):
                c.vline(x, y, 4, oscuro)
    return c


def base():
    """La baranda de madera blanca, con el borde del piso."""
    c = Capa()
    c.hline(2, PISO_INI, ANCHO - 4, MADERA_OSC)
    c.rect(2, 36, ANCHO - 4, 2, BLANCO)
    c.hline(2, 38, ANCHO - 4, (220, 214, 204))
    for x in range(3, ANCHO - 2, 5):
        c.vline(x, 38, PISO_INI - 38, BLANCO)
        c.vline(x + 1, 39, PISO_INI - 39, (220, 214, 204))
    return c


def marco():
    """Toldo a rayas azul y crema, y postes de madera a los costados."""
    c = Capa()
    for y in range(0, TECHO):
        margen = max(0, 12 - y) if y < 12 else 0
        for x in range(margen, ANCHO - margen):
            c.px(x, y, AZUL if (x // 5) % 2 else CREMA)
    c.hline(0, 0, ANCHO, AZUL_OSC)
    # Festoncito del toldo
    for x in range(0, ANCHO, 5):
        col = AZUL if (x // 5) % 2 else CREMA
        c.hline(x + 1, TECHO, 3, col)
        c.px(x + 2, TECHO + 1, col)
    c.rect(0, TECHO, 2, ALTO - TECHO, MADERA)
    c.rect(ANCHO - 2, TECHO, 2, ALTO - TECHO, MADERA)
    c.rect(0, ALTO - 4, ANCHO, 4, MADERA_OSC)
    c.hline(2, ALTO - 4, ANCHO - 4, MADERA)
    return c


# ---------------------------------------------------------------- muebles
def telescopio(color, claro):
    c = Capa()
    x, y = 62, 46
    c.sprite(x, y, [
        "........kk",
        ".......kAk",
        "......kAAk",
        ".....kAaAk",
        "....kAAAk.",
        "...kAaAk..",
        "..kAAAk...",
        ".kkkkk....",
    ], {"k": TRAZO, "A": color, "a": claro})
    # Trípode
    for i in range(16):
        c.px(65 - i // 4, 54 + i, MADERA_OSC)
        c.px(66, 54 + i, MADERA)
        c.px(67 + i // 4, 54 + i, MADERA_OSC)
    return c


def cojines():
    c = Capa()
    for (x, col, osc) in [(16, AZUL_CLARO, AZUL), (52, AMARILLO, AMARILLO_OSC)]:
        c.sprite(x, 90, [
            ".cccccccc.",
            "cCcccccCcc",
            "cccccccccc",
            ".cccccccc.",
        ], {"c": col, "C": osc})
    return c


def puf():
    c = Capa()
    c.elipse(60, 92, 8, 5, AZUL, AZUL_OSC)
    for (x, y) in [(56, 90), (62, 92), (59, 94), (65, 90)]:
        c.px(x, y, AMARILLO)
    c.elipse(18, 92, 7, 4, AZUL_CLARO, AZUL)
    c.px(18, 91, AMARILLO)
    return c


def manta():
    c = Capa()
    for y in range(88, 97):
        for x in range(14, 66):
            c.px(x, y, ROSA if ((x // 4) + (y // 3)) % 2 else BLANCO)
    c.hline(14, 97, 52, ROSA_OSC)
    return c


def guirnalda():
    c = Capa()
    for x in range(2, ANCHO - 2):
        y = TECHO + 3 + int(3 * abs(((x % 26) - 13) / 13.0) * -1 + 3)
        c.px(x, y, TRAZO)
        if x % 6 == 3:
            c.px(x, y + 1, AMARILLO)
            c.px(x, y + 2, AMARILLO_OSC)
    return c


def luz_guirnalda():
    c = Capa()
    for x in range(2, ANCHO - 2):
        y = TECHO + 3 + int(3 * abs(((x % 26) - 13) / 13.0) * -1 + 3)
        if x % 6 == 3:
            c.px(x, y + 1, LUZ)
            c.px(x, y + 2, LUZ)
            for (dx, dy) in [(-1, 1), (1, 1), (0, 3)]:
                c.px(x + dx, y + dy, (255, 236, 150, 120))
    return c


FAROLITOS = [(12, AMARILLO), (30, (240, 150, 60)), (48, AMARILLO), (66, (240, 150, 60))]


def farolitos():
    c = Capa()
    c.hline(2, TECHO + 3, ANCHO - 4, TRAZO)
    for (x, col) in FAROLITOS:
        c.vline(x + 2, TECHO + 4, 2, TRAZO)
        c.sprite(x, TECHO + 6, [".ccc.", "ccccc", "cCcCc", "ccccc", ".ccc."],
                 {"c": col, "C": BLANCO})
    return c


def luz_farolitos():
    c = Capa()
    for (x, _) in FAROLITOS:
        c.sprite(x, TECHO + 6, [".lll.", "lllll", "lLlLl", "lllll", ".lll."],
                 {"l": LUZ, "L": BLANCO})
        for (dx, dy) in [(-1, 2), (5, 2), (2, 5)]:
            c.px(x + dx, TECHO + 6 + dy, (255, 236, 150, 120))
    return c


def macetas():
    c = Capa()
    for (x, alto) in [(3, 12), (10, 8)]:
        c.caja(x, PISO_INI - 2, 6, 6, TERRACOTA, TERRACOTA_OSC)
        for k in range(alto):
            c.px(x + 2 + (k % 2), PISO_INI - 3 - k, VERDE)
        c.sprite(x, PISO_INI - 3 - alto, [".gg.", "gGgg", ".gg."],
                 {"g": VERDE_CLARO, "G": VERDE})
    return c


def enredadera():
    c = Capa()
    for y in range(TECHO + 2, PISO_INI):
        dx = (y // 3) % 3 - 1
        c.px(4 + dx, y, VERDE_OSC)
        if y % 4 == 0:
            c.sprite(2 + dx, y, ["gg.", ".gG"], {"g": VERDE, "G": VERDE_CLARO})
        if y % 9 == 0:
            c.px(6 + dx, y + 1, ROSA)
            c.px(7 + dx, y + 1, AMARILLO)
    return c


def main():
    cielos()
    piso(MADERA_CLARA, MADERA).guardar("piso_terraza_madera")
    piso(TERRACOTA, TERRACOTA_OSC, ladrillo=True).guardar("piso_terraza_ladrillo")
    base().guardar("cuarto_terraza")
    marco().guardar("marco_terraza")
    telescopio(AZUL_CLARO, BLANCO).guardar("telescopio")
    telescopio(AMARILLO, BLANCO).guardar("telescopio_dorado")
    cojines().guardar("cojines_terraza")
    puf().guardar("puf_estrellas")
    manta().guardar("manta_picnic")
    guirnalda().guardar("guirnalda_terraza")
    luz_guirnalda().guardar("luz_guirnalda_terraza")
    farolitos().guardar("farolitos_papel")
    luz_farolitos().guardar("luz_farolitos_papel")
    macetas().guardar("macetas_terraza")
    enredadera().guardar("enredadera_flores")


if __name__ == "__main__":
    main()
