"""La vista de cada ventana según la hora (pedido de nayra, 17-12-2026).

  ventana_<x>_amanecer.png   cielo durazno
  ventana_<x>_atardecer.png  cielo naranja
  ventana_<x>_noche.png      cielo azul oscuro con estrellitas

Toma cada ventana_<x>.png y cambia solo el celeste del cielo. Si nayra
dibuja otra ventana, basta con correr esto de nuevo (o guardar a mano los
PNG con estos nombres en assets/casita/).

Uso:  python3 assets/dibujos_editables/casita/generar_ventanas_hora.py
"""

from pathlib import Path

from PIL import Image

SALIDA = Path(__file__).resolve().parents[2] / "casita"
ESCALA = 8
VENTANAS = ["ventana_simple", "ventana_cortinas", "ventana_luna", "ventana_nieve"]

CIELO = (184, 220, 240)
CIELO_CLARO = (222, 240, 250)
CIELO_NIEVE = (200, 214, 236)
COLORES = {
    "amanecer": ((250, 204, 176), (255, 230, 206)),
    "atardecer": ((244, 168, 112), (250, 206, 150)),
    "noche": ((42, 54, 104), (64, 78, 136)),
}
ESTRELLA = (255, 244, 190)


def variante(nombre, momento):
    im = Image.open(SALIDA / f"{nombre}.png").convert("RGBA")
    px = im.load()
    oscuro, claro = COLORES[momento]
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a and (r, g, b) in (CIELO, CIELO_NIEVE):
                px[x, y] = (*oscuro, a)
            elif a and (r, g, b) == CIELO_CLARO:
                px[x, y] = (*claro, a)
    if momento == "noche":
        # Estrellitas sueltas, solo encima del cielo.
        for k in range(0, (w // ESCALA) * (h // ESCALA), 37):
            cx, cy = k % (w // ESCALA), k // (w // ESCALA)
            x, y = cx * ESCALA + 1, cy * ESCALA + 1
            if px[x, y][:3] == oscuro:
                for dy in range(ESCALA):
                    for dx in range(ESCALA):
                        px[cx * ESCALA + dx, cy * ESCALA + dy] = (*ESTRELLA, 255)
    im.save(SALIDA / f"{nombre}_{momento}.png")


def main():
    for nombre in VENTANAS:
        for momento in COLORES:
            variante(nombre, momento)


if __name__ == "__main__":
    main()
