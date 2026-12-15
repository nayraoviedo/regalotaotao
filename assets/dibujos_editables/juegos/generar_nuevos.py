# Dibujos de las tarjetas de Responde rápido, Cuatro en línea, Escondidas y
# Dos verdades y una mentira: toma a los gatitos de juego_memorama.svg y les
# pone otras cosas en medio. Uso: python3 generar_nuevos.py y luego
# node exportar.mjs (desde esta carpeta).
import re
src=open('juego_memorama.svg').read()
i=src.index('<g transform="translate(400 250)')
j=src.index('<path transform="translate(452 70)')
cabeza=src[:i]
estrellas=src[j:]
cabeza=cabeza.replace('<!-- Memorama: los gatitos encuentran una pareja de corazones -->','<!-- {titulo} -->')
def svg(titulo, props):
    return cabeza.replace('{titulo}',titulo)+props+estrellas

AZ='#2B3A75'; AM='#F6C84C'; CR='#FFF8EE'
# --- Responde rápido: un cronómetro y dos globos con la misma palabra
reloj=f'''<g transform="translate(455 175)">
<rect x="-14" y="-104" width="28" height="22" rx="6" fill="{AM}" stroke="{AZ}" stroke-width="5"/>
<circle cx="0" cy="0" r="82" fill="{AZ}"/>
<circle cx="0" cy="0" r="66" fill="{CR}"/>
<path d="M0 0 L0 -66 A66 66 0 0 1 57 33 Z" fill="{AM}" opacity=".55"/>
<g stroke="{AZ}" stroke-width="6" stroke-linecap="round">
<line x1="0" y1="-58" x2="0" y2="-46"/><line x1="58" y1="0" x2="46" y2="0"/>
<line x1="0" y1="58" x2="0" y2="46"/><line x1="-58" y1="0" x2="-46" y2="0"/></g>
<line x1="0" y1="0" x2="34" y2="20" stroke="{AZ}" stroke-width="8" stroke-linecap="round"/>
<circle cx="0" cy="0" r="9" fill="{AZ}"/>
</g>
<g transform="translate(330 95) rotate(-14)"><path d="M-12 -34 L10 -34 L0 -6 L16 -6 L-10 34 L-2 4 L-18 4Z" fill="{AM}" stroke="{AZ}" stroke-width="4" stroke-linejoin="round"/></g>
<g transform="translate(585 95) rotate(14)"><path d="M-12 -34 L10 -34 L0 -6 L16 -6 L-10 34 L-2 4 L-18 4Z" fill="{AM}" stroke="{AZ}" stroke-width="4" stroke-linejoin="round"/></g>'''
open('juego_rapido.svg','w').write(svg('Responde rápido: un cronómetro corriendo',reloj))

# --- Cuatro en línea: un tablerito con fichas de gatito
def ficha(x,y,naranja,r=19):
    pelo='#F2A65A' if naranja else '#FBF8F4'
    borde='#D9803A' if naranja else '#9AA0AE'
    oreja=pelo if naranja else '#8E95A3'
    return (f'<g transform="translate({x} {y})">'
      f'<path d="M{-r*.95:.1f} {-r*.15:.1f} L{-r*.8:.1f} {-r*1.2:.1f} L{-r*.2:.1f} {-r*.85:.1f}Z" fill="{oreja}" stroke="{borde}" stroke-width="3" stroke-linejoin="round"/>'
      f'<path d="M{r*.95:.1f} {-r*.15:.1f} L{r*.8:.1f} {-r*1.2:.1f} L{r*.2:.1f} {-r*.85:.1f}Z" fill="{oreja}" stroke="{borde}" stroke-width="3" stroke-linejoin="round"/>'
      f'<circle r="{r}" fill="{pelo}" stroke="{borde}" stroke-width="3"/>'
      f'<circle cx="{-r*.38:.1f}" cy="{-r*.05:.1f}" r="2.6" fill="#2B2B2B"/><circle cx="{r*.38:.1f}" cy="{-r*.05:.1f}" r="2.6" fill="#2B2B2B"/>'
      f'<circle cx="0" cy="{r*.25:.1f}" r="2" fill="#E88A7A"/></g>')
cols,rows=5,4; w=38; x0=448-cols*w/2; y0=52
t=[f'<rect x="{x0-10}" y="{y0-10}" width="{cols*w+20}" height="{rows*w+20}" rx="20" fill="{AZ}"/>']
board={ (3,0):1,(3,1):2,(3,2):1,(3,3):2,(2,1):1,(2,2):1,(2,3):2,(1,2):1,(1,3):1,(0,3):1,(4,3):2,(4,2):2,(0,2):2 }
# (fila desde arriba, col)
gana={(0,3),(1,2),(2,1),(3,0)}
for f in range(rows):
  for c in range(cols):
    cx=x0+c*w+w/2; cy=y0+f*w+w/2
    t.append(f'<circle cx="{cx}" cy="{cy}" r="15.5" fill="{CR}"/>')
for (c,f),v in board.items():
    cx=x0+c*w+w/2; cy=y0+f*w+w/2
    if (f,c) in gana: t.append(f'<circle cx="{cx}" cy="{cy}" r="17" fill="none" stroke="{AM}" stroke-width="4"/>')
    t.append(ficha(cx,cy+1.5,v==1,12.5))
open('juego_cuatro.svg','w').write(svg('Cuatro en línea: un tablerito con fichas de gatito',''.join(t)))

# --- Escondidas: una caja de cartón con un gatito bebé asomándose
caja=f'''<g transform="translate(455 205)">
<g transform="translate(0 -62)">
<path d="M-40 -4 L-34 -50 L-10 -24Z" fill="#F2A65A" stroke="#3B302B" stroke-width="4" stroke-linejoin="round"/>
<path d="M40 -4 L34 -50 L10 -24Z" fill="#3B302B" stroke="#3B302B" stroke-width="4" stroke-linejoin="round"/>
<ellipse cx="0" cy="6" rx="52" ry="40" fill="#FBF8F4" stroke="#3B302B" stroke-width="4"/>
<path d="M-50 0 Q-40 -26 -12 -32 Q-20 -10 -48 8Z" fill="#F2A65A"/>
<circle cx="-18" cy="6" r="7" fill="#1E1A1A"/><circle cx="18" cy="6" r="7" fill="#1E1A1A"/>
<circle cx="-16" cy="3" r="2.4" fill="#fff"/><circle cx="20" cy="3" r="2.4" fill="#fff"/>
<path d="M-6 18 L6 18 L0 24Z" fill="#E8735A"/>
<ellipse cx="-34" cy="20" rx="9" ry="5" fill="#F4B3A8" opacity=".8"/><ellipse cx="34" cy="20" rx="9" ry="5" fill="#F4B3A8" opacity=".8"/>
<circle cx="-30" cy="38" r="10" fill="#FBF8F4" stroke="#3B302B" stroke-width="4"/>
<circle cx="30" cy="38" r="10" fill="#FBF8F4" stroke="#3B302B" stroke-width="4"/>
</g>
<path d="M-86 -24 L86 -24 L78 60 L-78 60Z" fill="#D9A46C" stroke="#8A5A33" stroke-width="5" stroke-linejoin="round"/>
<path d="M-86 -24 L-112 -52 L-60 -46 L-40 -24Z" fill="#E8BC86" stroke="#8A5A33" stroke-width="5" stroke-linejoin="round"/>
<path d="M86 -24 L112 -52 L60 -46 L40 -24Z" fill="#E8BC86" stroke="#8A5A33" stroke-width="5" stroke-linejoin="round"/>
<path d="M-30 14 L30 14" stroke="#8A5A33" stroke-width="5" stroke-linecap="round"/>
</g>
<text x="335" y="120" font-family="Arial Rounded MT Bold, Arial, sans-serif" font-weight="900" font-size="54" fill="{AZ}" transform="rotate(-12 335 120)">?</text>
<text x="565" y="112" font-family="Arial Rounded MT Bold, Arial, sans-serif" font-weight="900" font-size="46" fill="{AM}" stroke="{AZ}" stroke-width="2" transform="rotate(12 565 112)">?</text>'''
open('juego_escondidas.svg','w').write(svg('Escondidas: un gatito bebé asomándose de una caja',caja))

# --- Dos verdades y una mentira: tres cartas, la del medio con "?"
corazon='<path transform="scale(0.9)" d="M0 -6 C0 -22 -24 -24 -24 -6 C-24 8 -6 16 0 24 C6 16 24 8 24 -6 C24 -24 0 -22 0 -6Z" fill="#E8735A"/>'
cartas=(f'<g transform="translate(385 150) rotate(-14)"><rect x="-48" y="-64" width="96" height="128" rx="12" fill="{CR}" stroke="{AZ}" stroke-width="5"/>{corazon}</g>'
 f'<g transform="translate(525 150) rotate(14)"><rect x="-48" y="-64" width="96" height="128" rx="12" fill="{CR}" stroke="{AZ}" stroke-width="5"/>{corazon}</g>'
 f'<g transform="translate(455 135)"><rect x="-50" y="-66" width="100" height="132" rx="12" fill="{AZ}" stroke="{AM}" stroke-width="6"/>'
 f'<text x="0" y="24" text-anchor="middle" font-family="Arial Rounded MT Bold, Arial, sans-serif" font-weight="900" font-size="72" fill="{AM}">?</text></g>')
open('juego_verdades.svg','w').write(svg('Dos verdades y una mentira: tres cartas, una es la mentira',cartas))
