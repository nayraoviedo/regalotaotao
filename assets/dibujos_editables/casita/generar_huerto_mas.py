"""Ocho semillas más para el huerto (pedido de nayra, 15-12-2026).

  <semilla>.png           lo que creció en el huerto:
      pepinos     plantas altas: guías con pepinos
      ajies       plantas altas: matas con ajíes rojos y amarillos
      frijoles    plantas altas: enredaderas con vainas
      brocolis    bancal: cabezas de brócoli
      camotes     bancal: hojitas y un camote ya cosechado
      mani        surco: matitas con maní ya cosechado
      limonero    al fondo: árbol de limones
      duraznero   al fondo: árbol de duraznos
  picando_<ingrediente>_<gatito>   lo que pica el que ayuda a cocinar
  plato_<receta>                   las recetas nuevas con lo que crece

Mientras crecen se usan los brotes y plantitas de cada lugar. Para cambiar
un dibujo basta con guardar otro PNG con el mismo nombre en assets/casita/.

Corre después de generar_huerto_mundo.py.
Uso:  python3 assets/dibujos_editables/casita/generar_huerto_mas.py
"""

from generar import (
    AMARILLO, AMARILLO_OSC, BLANCO, MADERA, MADERA_OSC, TRAZO, VERDE,
    VERDE_CLARO, VERDE_OSC, Capa,
)
from generar_cuartos import ROJO, ROJO_OSC
from generar_juegos_huerto import TIERRA, TIERRA_OSC
from generar_huerto_mundo import matas_altas
from generar_huerto_nuevo import caja_bancal, surco
from generar_rutina import (
    COMIDAS as PLATOS, INGREDIENTES, en_plato, en_tazon, picando, vaso,
    plato as plato_rutina,
)

PEPINO = (90, 150, 80)
PEPINO_CLARO = (170, 210, 130)
PEPINO_OSC = (50, 100, 60)
BROCOLI = (80, 140, 80)
BROCOLI_CLARO = (130, 186, 110)
CAMOTE = (200, 110, 90)
CAMOTE_CLARO = (240, 170, 110)
MANI = (214, 172, 120)
MANI_OSC = (170, 128, 82)
FRIJOL = (150, 70, 60)
FRIJOL_CLARO = (196, 120, 100)
LIMON = (240, 224, 90)
LIMON_OSC = (200, 180, 50)
DURAZNO = (246, 170, 100)
DURAZNO_OSC = (226, 120, 80)
QUESO = (250, 220, 120)
MASA = (232, 180, 110)
CREMA_LECHE = (250, 244, 228)


# ---------------------------------------------------------------- plantas
def pepinos():
    c = Capa()
    matas_altas(c, [".v.", "ppp", "pPp", "ppp", "pPp", "ppp", ".p."],
                lambda k: {"v": VERDE_CLARO, "p": PEPINO_OSC, "P": PEPINO_CLARO})
    return c


def ajies():
    c = Capa()
    matas_altas(c, [".v", "rr", "rR", ".r", ".r"],
                lambda k: {"v": VERDE_OSC, "r": ROJO if k % 2 == 0 else AMARILLO,
                           "R": BLANCO})
    return c


def frijoles():
    c = Capa()
    matas_altas(c, [".v.", "vvv", "fFf", "fff", "fFf", ".f."],
                lambda k: {"v": VERDE_CLARO, "f": FRIJOL, "F": FRIJOL_CLARO})
    return c


def brocolis():
    c = Capa()
    caja_bancal(c)
    for bx in range(61, 76, 6):
        c.sprite(bx, 67, [".bBb.", "bBbBb", "BbBbB", ".vvv.", "..v.."],
                 {"b": BROCOLI, "B": BROCOLI_CLARO, "v": VERDE_CLARO})
    return c


def camotes():
    c = Capa()
    caja_bancal(c)
    for bx in range(61, 76, 5):
        c.sprite(bx, 70, ["g..g", ".gg.", "gGgg", ".gg."],
                 {"g": VERDE, "G": VERDE_OSC})
    # Un camote ya cosechado.
    c.sprite(64, 91, [".ccc..", "cCcccc", ".cccC."],
             {"c": CAMOTE, "C": CAMOTE_CLARO})
    return c


def mani():
    c = Capa()
    surco(c)
    for x in range(24, 56, 7):
        c.sprite(x, 86, [".g.g.", "gGgGg", ".ggg.", "..g.."],
                 {"g": VERDE_CLARO, "G": VERDE})
    # Unas vainitas de maní ya cosechadas.
    for x in (30, 46):
        c.sprite(x, 92, ["mMmm", ".mMm"], {"m": MANI, "M": MANI_OSC})
    return c


def arbol_fruta(fruta, clara):
    c = Capa()
    c.rect(32, 56, 18, 3, TIERRA)
    c.hline(32, 58, 18, TIERRA_OSC)
    c.vline(40, 40, 16, MADERA)
    c.vline(41, 42, 14, MADERA_OSC)
    c.elipse(41, 36, 13, 10, VERDE, VERDE_OSC)
    c.elipse(37, 32, 6, 4, VERDE_CLARO)
    for (x, y) in [(33, 37), (44, 33), (38, 42), (47, 40), (36, 30)]:
        c.sprite(x, y, [".f.", "fFf", ".f."], {"f": fruta, "F": clara})
    return c


def limonero():
    return arbol_fruta(LIMON, (252, 246, 170))


def duraznero():
    return arbol_fruta(DURAZNO, DURAZNO_OSC)


PLANTAS = {
    "pepinos": pepinos, "ajies": ajies, "frijoles": frijoles,
    "brocolis": brocolis, "camotes": camotes, "mani": mani,
    "limonero": limonero, "duraznero": duraznero,
}

# ---------------------------------------------------------------- ingredientes
NUEVOS = {
    "pepino": (["....v", "...pP", "..pPp", ".pPp.", "pPp.."],
               {"v": VERDE_CLARO, "p": PEPINO, "P": PEPINO_CLARO}),
    "aji": (["v....", ".rr..", ".rRr.", "..rrr", "...r."],
            {"v": VERDE_OSC, "r": ROJO, "R": BLANCO}),
    "frijol": ([".....", ".f.f.", "fFfFf", ".fff.", "....."],
               {"f": FRIJOL, "F": FRIJOL_CLARO}),
    "brocoli": ([".bBb.", "bBbBb", "BbBbB", ".vvv.", "..v.."],
                {"b": BROCOLI, "B": BROCOLI_CLARO, "v": VERDE_CLARO}),
    "camote": ([".....", ".ccc.", "cCccc", ".ccC.", "....."],
               {"c": CAMOTE, "C": CAMOTE_CLARO}),
    "mani": ([".....", "mMm..", ".mMmm", "..mMm", "....."],
             {"m": MANI, "M": MANI_OSC}),
    "limon": (["...v.", ".lll.", "lLlll", "lllll", ".lll."],
              {"v": VERDE, "l": LIMON, "L": BLANCO}),
    "durazno": (["..v..", ".ddd.", "dDddd", "ddddD", ".ddd."],
                {"v": VERDE, "d": DURAZNO, "D": DURAZNO_OSC}),
}

# ---------------------------------------------------------------- recetas
RECETAS = {
    "limonada": vaso(LIMON, LIMON_OSC, VERDE),
    "ensalada_pepino": en_plato([
        "............",
        "..pPp.rPp...",
        ".pPrPpPmPp..",
        ".PpPpPrPpP..",
    ], {"p": PEPINO, "P": PEPINO_CLARO, "r": ROJO, "m": (150, 90, 160)}),
    "brocoli_queso": en_plato([
        "............",
        "..bBq.bBq...",
        ".bBbqqbBbq..",
        ".qqqqqqqqqq.",
    ], {"b": BROCOLI, "B": BROCOLI_CLARO, "q": QUESO}),
    "camote_horno": en_plato([
        "............",
        "..cCc..cCc..",
        ".cCcyc.cCyc.",
        ".ccccc.cccc.",
    ], {"c": CAMOTE, "C": CAMOTE_CLARO, "y": AMARILLO}),
    "pollo_aji": en_tazon((240, 190, 70), ROJO,
                          [(3, 0, BLANCO), (5, 0, ROJO), (7, 0, BLANCO),
                           (9, 0, VERDE)]),
    "frijoles_arroz": en_plato([
        "............",
        "..wwwwfFf...",
        ".wWwwfFfFf..",
        ".wwwwwfffff.",
    ], {"w": BLANCO, "W": (230, 226, 214), "f": FRIJOL, "F": FRIJOL_CLARO}),
    "duraznos_crema": en_tazon(CREMA_LECHE, DURAZNO,
                               [(3, 0, DURAZNO), (5, 0, DURAZNO_OSC),
                                (7, 0, DURAZNO), (9, 0, DURAZNO_OSC)]),
    "galletas_mani": en_plato([
        "............",
        "..mmm..mmm..",
        ".mMmMm.mMmM.",
        ".mmmmm.mmmm.",
    ], {"m": MASA, "M": MANI_OSC}),
}


def main():
    for nombre, f in PLANTAS.items():
        f().guardar(nombre)
    INGREDIENTES.update(NUEVOS)
    for cosa in NUEVOS:
        for quien in ("naranja", "blanco"):
            picando(cosa, quien).guardar(f"picando_{cosa}_{quien}")
    PLATOS.update(RECETAS)
    for nombre in RECETAS:
        plato_rutina(nombre).guardar(f"plato_{nombre}")


if __name__ == "__main__":
    main()
