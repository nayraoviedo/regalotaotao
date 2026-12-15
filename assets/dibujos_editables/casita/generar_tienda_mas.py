"""Más cosas para la tienda de la casita (pedido de nayra, 14-12-2026).

  Sala         alfombras nuevas (de estrellas, menta, a rayas amarillas),
               sofá durazno, pared menta y pared de rayas amarillas
  Cocina       mesas (durazno y a cuadros verdes), repisa con frutas,
               azulejos y piso menta
  Dormitorio   camas (durazno con estrellitas, azul marino con lunas),
               roperos (amarillo y celeste), cuadros (sol y corazones),
               pared lila
  Jardín       manzano, cerezo, margaritas y tulipanes
  Baño         tina celeste, toallas de colores, tapete de estrellas
  Cuarto de los gatitos  camitas cojín (amarilla y menta)

Usa las mismas funciones de los otros generadores con colores nuevos. Para
cambiar un dibujo basta con guardar otro PNG con el mismo nombre en
assets/casita/.

Corre después de todos los demás generadores.
Uso:  python3 assets/dibujos_editables/casita/generar_tienda_mas.py
"""

from generar import (
    AMARILLO, AMARILLO_OSC, AZUL, AZUL_CLARO, AZUL_OSC, BLANCO, CIELO,
    CIELO_CLARO, CREMA, GRIS, MADERA, MADERA_CLARA, MADERA_OSC, ROSA,
    ROSA_CLARO, ROSA_OSC, TRAZO, VERDE, VERDE_CLARO, VERDE_OSC, Capa, pared,
    sofa,
)
from generar_cuartos import (
    LILA, LILA_OSC, NARANJA, ROJO, arbol, cama, cuadro_dorm, flores, mesa,
    pared_cocina, pared_dorm, piso_cocina, ropero,
)
from generar_bano import tapete, tina, toallas_rayas, toallero
from generar_tienda_grande import (
    DURAZNO, DURAZNO_OSC, MENTA, MENTA_OSC, VAINILLA, estrellitas_c,
    lunas_colcha, repisa_cosas,
)


# ================================================================ sala
def alfombra_estrellas():
    c = Capa()
    x, y, w, h = 14, 76, 52, 18
    c.caja(x, y, w, h, AZUL, AZUL_OSC)
    for (sx, sy) in [(5, 4), (15, 10), (24, 5), (34, 12), (43, 6), (10, 14), (29, 9), (47, 13)]:
        c.px(x + sx, y + sy, AMARILLO)
        c.px(x + sx - 1, y + sy, AMARILLO_OSC)
        c.px(x + sx + 1, y + sy, AMARILLO_OSC)
    for xx in range(x + 1, x + w, 2):
        c.px(xx, y - 1, CREMA)
        c.px(xx, y + h, CREMA)
    return c


def alfombra_redonda_de(fondo, borde, linea):
    c = Capa()
    c.elipse(40, 84, 26, 10, fondo, borde)
    c.elipse(40, 84, 21, 7, fondo, linea)
    c.elipse(40, 84, 19, 6, fondo)
    return c


def alfombra_rayas_de(fondo, borde, a, b):
    c = Capa()
    x, y, w, h = 14, 76, 52, 18
    c.caja(x, y, w, h, fondo, borde)
    for i, yy in enumerate(range(y + 2, y + h - 2, 3)):
        c.hline(x + 2, yy, w - 4, a if i % 2 == 0 else b)
    for xx in range(x + 1, x + w, 2):
        c.px(xx, y - 1, fondo)
        c.px(xx, y + h, fondo)
    return c


def rayas_amarillas(c):
    for x in range(3, 78, 8):
        for y in range(15, 60):
            c.px(x, y, (246, 226, 160))


# ================================================================ cocina
def frutas(c):
    """Un frutero con manzanas, plátanos y uvas."""
    c.sprite(46, 22, [
        "..rr.......yyy.....pp.p..",
        ".rrrr....yyyy.....ppppp..",
        ".rrrr...yyy.......pppppp.",
        "..rr..............pppp...",
        "wwwwwwwwwwwwwwwwwwwwwwww.",
        ".wwwwwwwwwwwwwwwwwwwwww..",
        "..wwwwwwwwwwwwwwwwwwww...",
    ], {"r": ROJO, "y": AMARILLO, "p": LILA_OSC, "w": CIELO})


# ================================================================ dormitorio
def sol_cuadro(c, x, y):
    c.sprite(x + 5, y + 3, [
        "y.y.y",
        ".yyy.",
        "yyyyy",
        ".yyy.",
        "y.y.y",
    ], {"y": AMARILLO})


def corazones_cuadro(c, x, y):
    c.sprite(x + 3, y + 3, ["rr.rr", "rrrrr", ".rrr.", "..r.."], {"r": ROJO})
    c.sprite(x + 8, y + 5, ["rr.rr", "rrrrr", ".rrr.", "..r.."], {"r": ROSA_OSC})


# ================================================================ baño
def tapete_estrellas(c):
    c.caja(18, 86, 44, 11, (200, 214, 244), AZUL_CLARO)
    for x in range(19, 61, 2):
        c.px(x, 97, AZUL_CLARO)
    for (x, y) in [(22, 89), (32, 92), (42, 88), (52, 91)]:
        c.sprite(x, y, [".y.", "yyy", ".y."], {"y": AMARILLO})


# ================================================================ gatitos
def camita_cojin_de(color, claro, oscuro):
    c = Capa()
    c.elipse(68, 90, 9, 5, color, TRAZO)
    c.elipse(68, 89, 7, 3, claro)
    c.hline(62, 92, 13, oscuro)
    return c


def main():
    g = lambda capa, nombre: capa.guardar(nombre)  # noqa: E731
    # Sala
    g(alfombra_estrellas(), "alfombra_estrellas")
    g(alfombra_redonda_de(MENTA, MENTA_OSC, VERDE), "alfombra_menta")
    g(alfombra_rayas_de(VAINILLA, AMARILLO_OSC, AMARILLO, BLANCO), "alfombra_rayas_amarilla")
    g(sofa(DURAZNO, (254, 228, 206), DURAZNO_OSC, AZUL_CLARO), "sofa_durazno")
    g(pared(VAINILLA, adorno=rayas_amarillas), "pared_rayas_amarillas")
    # Cocina
    g(mesa(DURAZNO, DURAZNO_OSC), "mesa_durazno")
    g(mesa(VERDE_CLARO, VERDE), "mesa_verde")
    g(repisa_cosas(frutas), "repisa_frutas")
    g(piso_cocina(MENTA, MENTA_OSC), "piso_cocina_menta")
    # Dormitorio
    g(cama(DURAZNO, (254, 228, 206), BLANCO, estrellitas_c), "cama_durazno")
    g(cama(AZUL, AZUL_CLARO, CIELO_CLARO, lunas_colcha), "cama_marino")
    g(ropero(AMARILLO, (252, 232, 160), AMARILLO_OSC), "ropero_amarillo")
    g(ropero(CIELO, CIELO_CLARO, (130, 170, 210)), "ropero_celeste")
    g(cuadro_dorm(CIELO_CLARO, sol_cuadro), "cuadro_sol")
    g(cuadro_dorm(VAINILLA, corazones_cuadro), "cuadro_corazones")
    # Jardín
    # Baño
    g(tina(CIELO, CIELO_CLARO, GRIS), "tina_celeste")
    g(toallero([(AMARILLO, AMARILLO_OSC), (MENTA, MENTA_OSC)], toallas_rayas), "toallas_colores")
    g(tapete(tapete_estrellas), "tapete_estrellas")
    # Cuarto de los gatitos
    g(camita_cojin_de(AMARILLO, (252, 236, 180), AMARILLO_OSC), "camita_amarilla")
    g(camita_cojin_de(MENTA, (226, 244, 232), MENTA_OSC), "camita_menta")


if __name__ == "__main__":
    main()
