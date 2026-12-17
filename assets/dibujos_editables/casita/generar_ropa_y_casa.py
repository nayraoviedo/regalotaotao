"""Ropa para los bebés, ropa de fiestas, conjuntos de pareja y más cosas
para la casa (pedido de nayra, 17-12-2026).

  Bebés      enteritos y pijamitas (ropa_mini_<id>_a/_b/_zz.png, sobre el
             sprite de 10×9 de generar_bebes.py)
  Fiestas    pijama de renito, bufanda navideña, chaqueta roja de Año
             Nuevo chino, suéter de Cupido, disfraz de calabaza, y para los
             bebés el enterito de renito y el gorrito de Santa
  Pareja     se compran una vez y se los ponen los dos gatitos: suéteres de
             medio corazón, pijamas iguales, gorritos y bufandas de lana
  Casa       cocina, sala, dormitorio, baño, jardín y cuarto de juegos

Cada PNG se puede reemplazar por un dibujo propio con el mismo nombre en
assets/casita/.

Corre después de los demás generadores.
Uso:  python3 assets/dibujos_editables/casita/generar_ropa_y_casa.py
"""

from PIL import Image

from generar import (
    AMARILLO, AMARILLO_OSC, AZUL, AZUL_CLARO, AZUL_OSC, BLANCO, CIELO,
    CIELO_CLARO, CREMA, ESCALA, GATITO_POS, GRIS, GRIS_CLARO, MADERA,
    MADERA_CLARA, MADERA_OSC, SALIDA, TRAZO, VERDE, VERDE_CLARO, VERDE_OSC,
    Capa,
)
from generar_accesorios import guardar_mini
from generar_bano import lavamanos, repisa_bano
from generar_cuartos import ROJO, ROJO_OSC, mesa, pared_cocina, repisa, velador
from generar_ropa_nueva import vestir
from generar_tienda_grande import estufa, platito

CAFE = (150, 100, 66)
CAFE_CLARO = (196, 150, 108)
CAFE_OSC = (110, 72, 46)
NARANJA_CALABAZA = (236, 138, 52)
NARANJA_OSC = (200, 104, 34)
CREMA_LANA = (246, 236, 214)
MENTA = (168, 222, 200)
MENTA_OSC = (120, 186, 160)
JEAN = (92, 128, 186)
JEAN_OSC = (64, 96, 150)
POLLITO = (252, 222, 96)
POLLITO_OSC = (232, 184, 50)


# ================================================================ bebés
# El cuerpo del bebé despierto (QUIETO de generar_bebes.py): filas 5 a 7,
# entre las columnas 2 y 7. En el paso (cuadro b) la fila 8 son las patitas.
# Dormido: el cuerpo va en las filas 5 a 7, columnas 4 a 8.
CUERPO_DESPIERTO = [(i, j) for j in (5, 6, 7) for i in range(2, 8)]
CUERPO_DORMIDO = [(i, j) for j in (5, 6, 7) for i in range(4, 8)]


def _ropita(pintar, dormido=None):
    """Una prenda de cuerpo para el bebé: `pintar(i, j)` da el color de cada
    pixel del cuerpo (o None para dejarlo sin tela)."""
    def pixeles(cuerpo):
        return [(i, j, col) for (i, j) in cuerpo if (col := pintar(i, j))]
    return {
        "a": pixeles(CUERPO_DESPIERTO),
        "b": pixeles(CUERPO_DESPIERTO),
        "zz": pixeles(CUERPO_DORMIDO) if dormido is None else dormido,
    }


ROPA_BEBE = {
    "mini_enterito_osito": _ropita(
        lambda i, j: CAFE_CLARO if 4 <= i <= 5 and j >= 6 else CAFE),
    "mini_pijamita_estrellas": _ropita(
        lambda i, j: AMARILLO if (i + j * 2) % 4 == 0 else AZUL),
    "mini_enterito_pollito": _ropita(
        lambda i, j: POLLITO_OSC if j == 7 else POLLITO),
    "mini_overolcito": _ropita(
        lambda i, j: (AMARILLO if i in (3, 6) and j == 6 else JEAN)
        if j >= 6 or i in (3, 6) else None),
    "mini_suetercito": _ropita(
        lambda i, j: ROJO if j % 2 else CREMA_LANA),
    "mini_enterito_rayas": _ropita(
        lambda i, j: CIELO if j % 2 else BLANCO),
    # Navidad
    "mini_enterito_reno": _ropita(
        lambda i, j: ROJO if (i, j) in ((4, 5), (5, 5)) else
        (CAFE_CLARO if 4 <= i <= 5 else CAFE)),
}

# Gorrito de Santa para el bebé (cabeza; dormido también se ve).
GORRO_SANTA_BEBE = {
    "a": [(5, 0, ROJO), (6, 0, ROJO), (7, 0, BLANCO)]
    + [(i, 1, ROJO) for i in range(3, 7)]
    + [(i, 2, BLANCO) for i in range(2, 8)],
    "zz": [(4, 2, BLANCO), (5, 2, ROJO)]
    + [(i, 3, ROJO) for i in range(1, 5)]
    + [(i, 4, BLANCO) for i in range(0, 6)],
}
GORRO_SANTA_BEBE["b"] = GORRO_SANTA_BEBE["a"]


# ================================================================ gatitos grandes
def pijama_reno(i, j):
    if j == 12 and i in (9, 10):
        return ROJO  # naricita roja
    if 7 <= i <= 12 and j >= 13:
        return CAFE_CLARO  # pancita
    return CAFE


def sueter_cupido(i, j):
    corazon = {(9, 11), (11, 11), (8, 12), (9, 12), (10, 12), (11, 12),
               (12, 12), (9, 13), (10, 13), (11, 13), (10, 14)}
    if (i, j) in corazon:
        return ROJO
    if j == 10 or j == 16:
        return ROJO_OSC  # cuello y puños
    return CREMA_LANA


def chaqueta_roja(i, j):
    if i in (9, 10):
        return AMARILLO  # botones de nudo
    if j == 10:
        return AMARILLO_OSC  # cuello mandarín
    if (i + j) % 5 == 0:
        return ROJO_OSC  # nubecitas bordadas
    return ROJO


def disfraz_calabaza(i, j):
    if j == 10:
        return VERDE  # el tallito hace de cuello
    if i in (6, 13) or i in (9, 10) and j >= 12:
        return NARANJA_OSC  # gajos
    return NARANJA_CALABAZA


def bufanda_navidad(c, x, y):
    for i in range(12):
        c.px(x + 4 + i, y + 10, ROJO if i % 4 < 2 else BLANCO)
        c.px(x + 4 + i, y + 11, VERDE if (i + 1) % 4 < 2 else ROJO)
    c.sprite(x + 12, y + 12, ["rr", "ww", "gg", "rr", "ww"],
             {"r": ROJO, "w": BLANCO, "g": VERDE})
    c.hline(x + 4, y + 9, 12, ROJO_OSC)


# ---- Conjuntos de pareja: el mismo nombre, un dibujo por gatito
def medio_corazon(nombre):
    """El naranja lleva la mitad izquierda del corazón y el blanco la
    derecha: sentados juntos, se arma entero."""
    izquierda = {(13, 11), (14, 11), (12, 12), (13, 12), (14, 12), (15, 12),
                 (13, 13), (14, 13), (15, 13), (14, 14), (15, 14)}
    derecha = {(4, 11), (5, 11), (3, 12), (4, 12), (5, 12), (6, 12),
               (3, 13), (4, 13), (5, 13), (3, 14), (4, 14)}
    mitad = izquierda if nombre == "naranja" else derecha

    def pintar(i, j):
        if (i, j) in mitad:
            return ROJO
        if j == 10 or j == 16:
            return AZUL_OSC
        return AZUL_CLARO
    return pintar


def pijama_pareja(i, j):
    if i % 3 == 0 or j % 3 == 0:
        return AZUL if (i % 3 == 0 and j % 3 == 0) else (130, 160, 220)
    return CREMA_LANA


def gorro_pareja(c, x, y):
    c.sprite(x + 4, y - 4, [
        ".....yy.....",
        "....yyyy....",
        "...bbbbbb...",
        "..bbbbbbbb..",
        ".bbBbbBbbBb.",
        "bbbbbbbbbbbb",
        "BBBBBBBBBBBB",
        "BBBBBBBBBBBB",
    ], {"y": AMARILLO, "b": AZUL, "B": AZUL_OSC})


def bufanda_pareja(c, x, y):
    for i in range(12):
        c.px(x + 4 + i, y + 10, AMARILLO if i % 4 < 2 else AZUL)
        c.px(x + 4 + i, y + 11, AMARILLO_OSC if (i + 1) % 4 < 2 else AZUL_OSC)
    c.sprite(x + 5, y + 12, ["yy", "bb", "yy", "bb", "yy"],
             {"y": AMARILLO, "b": AZUL})
    c.hline(x + 4, y + 9, 12, AZUL_OSC)


CUERPO = {
    "pijama_reno": lambda g: pijama_reno,
    "sueter_cupido": lambda g: sueter_cupido,
    "chaqueta_roja": lambda g: chaqueta_roja,
    "disfraz_calabaza": lambda g: disfraz_calabaza,
    "sueter_medio_corazon": medio_corazon,
    "pijamas_pareja": lambda g: pijama_pareja,
}
ARRIBA = {
    "bufanda_navidad": bufanda_navidad,
    "gorros_pareja": gorro_pareja,
    "bufandas_pareja": bufanda_pareja,
}


# ================================================================ casa
def teteras(c):
    for i, col in enumerate([AZUL_CLARO, AMARILLO, VERDE_CLARO]):
        x = 46 + i * 9
        c.sprite(x, 23, [
            "...kk...", "..kCCk.k", ".kCCCCkk", "kCCCCCCk", "kCCCCCCk", ".kkkkkk.",
        ], {"k": TRAZO, "C": col})


PESCADITO_PLATO = ([".oo.o", "oooo.", ".oo.o"], (7, 86), (210, 230, 244),
                   {"o": (242, 166, 90)})


def lampara_estrella():
    c = Capa()
    c.vline(70, 40, 20, TRAZO)
    c.rect(66, 59, 9, 2, TRAZO)
    c.sprite(64, 29, [
        "......y......",
        ".....yYy.....",
        "....yYYYy....",
        "yyyyYYYYYyyyy",
        ".yYYYYYYYYYy.",
        "..yYYYYYYYy..",
        "...yYYYYYy...",
        "..yYYy.yYYy..",
        ".yYy.....yYy.",
        ".yy.......yy.",
    ], {"y": AMARILLO_OSC, "Y": (252, 228, 150)})
    return c


def cuadro_gatito_luna():
    c = Capa()
    x, y, w, h = 48, 18, 18, 16
    c.caja(x, y, w, h, MADERA_CLARA, TRAZO)
    c.rect(x + 2, y + 2, w - 4, h - 4, AZUL_OSC)
    c.px(x + w // 2, y - 2, TRAZO)
    c.px(x + w // 2 - 1, y - 1, TRAZO)
    c.px(x + w // 2 + 1, y - 1, TRAZO)
    c.sprite(x + 9, y + 3, [".yy", "y..", "y..", ".yy"], {"y": AMARILLO})  # luna
    c.sprite(x + 4, y + 8, [
        "k...k", "kk.kk", "kkkkk", "kkkkk",
    ], {"k": TRAZO})  # gatito de espaldas mirando la luna
    for (px, py) in ((x + 4, y + 4), (x + 13, y + 9), (x + 6, y + 3)):
        c.px(px, py, BLANCO)
    return c


def planta_limonero():
    c = Capa()
    c.sprite(3, 36, [
        "....gggg....",
        "..ggGggyGg..",
        ".gGyggGgggg.",
        "gggGggggyGgg",
        ".ggyggGgggg.",
        "..ggGgggGg..",
        "....g..g....",
        ".....kk.....",
        ".....kk.....",
        ".....kk.....",
    ], {"g": VERDE, "G": VERDE_OSC, "y": AMARILLO, "k": MADERA_OSC})
    c.sprite(4, 53, [
        "..tttttttt..",
        ".tTTTTTTTTt.",
        "..tttttttt..",
        "..tttttttt..",
        "...tttttt...",
        "...tttttt...",
    ], {"t": AZUL_CLARO, "T": BLANCO})
    return c


def alfombra_estrella_cama():
    c = Capa()
    c.sprite(22, 80, [
        "..........yy..........",
        ".........yYYy.........",
        "........yYYYYy........",
        "yyyyyyyyYYYYYYyyyyyyyy",
        ".yYYYYYYYYYYYYYYYYYYy.",
        "...yYYYYYYYYYYYYYYy...",
        ".....yYYYYYYYYYYYy....",
        "....yYYYYYyyYYYYYy....",
        "...yYYYYy....yYYYYy...",
        "..yYYYy........yYYYy..",
        "..yyy............yyy..",
    ], {"y": AMARILLO_OSC, "Y": (252, 228, 150)})
    return c


def libros(c, x, y):
    for k, col in enumerate([ROJO, AZUL_CLARO, VERDE, AMARILLO]):
        c.rect(x + 1 + k * 2, y - 7 + (k % 2), 2, 7 - (k % 2), col)
        c.px(x + 1 + k * 2, y - 7 + (k % 2), TRAZO)


def espejo_estrella(c):
    c.sprite(4, 17, [
        "........k.......",
        ".......kOk......",
        "......kOOOk.....",
        "kkkkkkOOOOOkkkkk",
        ".kOOOOOssOOOOOk.",
        "..kOOOssssOOOk..",
        "...kOOssssOOk...",
        "...kOOOssOOOk...",
        "..kOOOkkkOOOOk..",
        "..kOOk....kOOk..",
        ".kOk.......kOOk.",
        ".kk.........kkk.",
    ], {"k": TRAZO, "O": AMARILLO, "s": (210, 230, 242)})


def patitos_repisa(c):
    for i, col in enumerate([AMARILLO, BLANCO, CIELO]):
        x = 53 + i * 7
        c.sprite(x, 25, [".kk..", "kCCk.", "kCCkko", ".kkkk."[:5]],
                 {"k": TRAZO, "C": col, "o": (240, 150, 60)})


def frasco_luciernagas():
    c = Capa()
    c.vline(8, 40, 22, TRAZO)
    c.vline(9, 40, 22, MADERA_OSC)
    c.rect(6, 61, 6, 2, TRAZO)
    c.hline(5, 38, 9, TRAZO)
    c.sprite(4, 26, [
        "...kkkk...",
        "..kMMMMk..",
        ".kGGGGGGk.",
        "kGGyGGGGGk",
        "kGGGGGyGGk",
        "kGyGGGGGGk",
        "kGGGGyGGGk",
        ".kGGGGGGk.",
        "..kkkkkk..",
    ], {"k": TRAZO, "M": MADERA, "G": (200, 226, 214), "y": AMARILLO})
    return c


def colgante_nubes():
    c = Capa()
    c.hline(13, 18, 20, MADERA_OSC)
    c.px(23, 15, TRAZO)
    c.vline(23, 15, 3, TRAZO)
    for k, (x, largo, es_nube) in enumerate([(14, 6, True), (20, 10, False),
                                             (26, 5, True), (31, 8, False)]):
        c.vline(x, 19, largo, GRIS)
        if es_nube:
            c.sprite(x - 3, 19 + largo, [".ww.", "wwwww", ".www."],
                     {"w": BLANCO})
        else:
            c.sprite(x - 2, 19 + largo, [".y.", "yyy", ".y."],
                     {"y": AMARILLO})
    return c


def trencito():
    c = Capa()
    c.sprite(25, 85, [
        "kkk.................",
        "kYk.......k.........",
        "kYkkkkk..kk.........",
        "kYYYYYk.kRRk.kBBBBk.",
        "kYYcYYkkkRRkkkBBBBkk",
        "kYYYYYk.kRRk.kBBBBk.",
        "kkkkkkk.kkkk.kkkkkk.",
        ".kk.kk...kk...kk.kk.",
    ], {"k": TRAZO, "Y": AMARILLO, "R": ROJO, "B": AZUL_CLARO, "c": CIELO_CLARO})
    c.hline(23, 93, 32, MADERA)
    return c


def arenero_menta():
    c = Capa()
    c.caja(3, 88, 17, 9, MENTA, TRAZO)
    c.rect(4, 89, 15, 2, (232, 212, 170))
    c.px(7, 89, (206, 180, 140))
    c.px(13, 90, (206, 180, 140))
    c.hline(4, 92, 15, MENTA_OSC)
    c.sprite(15, 83, ["..k", ".k.", "kk."], {"k": AZUL})  # palita
    return c


CASA = {
    # Cocina
    "estufa_amarilla": lambda: estufa(AMARILLO, (252, 230, 150), AMARILLO_OSC,
                                       (90, 80, 60), "tetera"),
    "pared_cocina_azul": lambda: pared_cocina(CREMA, CIELO_CLARO, AZUL_CLARO),
    "mesa_celeste": lambda: mesa(CIELO_CLARO, BLANCO),
    "repisa_teteras": lambda: repisa(teteras),
    "comedero_pescadito": lambda: platito(PESCADITO_PLATO, AZUL_CLARO),
    # Sala
    "lampara_estrella": lampara_estrella,
    "cuadro_gatito_luna": cuadro_gatito_luna,
    "planta_limonero": planta_limonero,
    # Dormitorio
    "alfombra_estrella_cama": alfombra_estrella_cama,
    "velador_libros": lambda: velador(libros),
    # Baño
    "lavamanos_estrella": lambda: lavamanos(espejo_estrella),
    "repisa_bano_patitos": lambda: repisa_bano(patitos_repisa),
    "arenero_menta": arenero_menta,
    # Jardín
    "frasco_luciernagas": frasco_luciernagas,
    # Cuarto de juegos
    "colgante_nubes": colgante_nubes,
    "juguetes_tren": trencito,
}


def main():
    for nombre, cuadros in {**ROPA_BEBE, "mini_gorro_santa": GORRO_SANTA_BEBE}.items():
        for cuadro, pixeles in cuadros.items():
            guardar_mini(f"{nombre}_{cuadro}", pixeles)
    for g in GATITO_POS:
        x, y = GATITO_POS[g]
        for prenda, pintar in CUERPO.items():
            vestir(g, pintar(g)).guardar(f"ropa_{prenda}_{g}")
        for prenda, dibujar in ARRIBA.items():
            c = Capa()
            dibujar(c, x, y)
            c.guardar(f"ropa_{prenda}_{g}")
    for nombre, dibujar in CASA.items():
        dibujar().guardar(nombre)


if __name__ == "__main__":
    main()
