"""Ícone do app no iPhone: o mesmo desenho do Lume na TV (lgtv/launcher/largeIcon.png,
130 px), redesenhado em 1024 px para não ficar borrado. Quadrado cheio, sem transparência:
o iOS aplica a máscara de cantos sozinho."""
import sys
from PIL import Image, ImageDraw

OUT = sys.argv[1] if len(sys.argv) > 1 else 'icon-1024.png'
SS = 4                        # supersampling
S = 1024 * SS / 130           # coordenadas medidas no ícone de 130 px
BG, WHITE, SUN = (23, 23, 26), (245, 245, 247), (255, 181, 71)


def p(*v):
    return [x * S for x in v]


img = Image.new('RGB', (1024 * SS, 1024 * SS), BG)
d = ImageDraw.Draw(img)

# Sol nascendo atrás da borda de baixo da tela (só a parte de dentro aparece).
sun = Image.new('L', img.size, 0)
ImageDraw.Draw(sun).ellipse(p(65 - 20.5, 87 - 20.5, 65 + 20.5, 87 + 20.5), fill=255)
inside = Image.new('L', img.size, 0)
ImageDraw.Draw(inside).rectangle(p(27, 35, 103, 85), fill=255)
sun = Image.composite(sun, Image.new('L', img.size, 0), inside)
img.paste(SUN, mask=sun)

# Tela (contorno) e pé.
d.rounded_rectangle(p(21, 29, 109, 91), radius=12 * S, outline=WHITE, width=round(6 * S))
d.rounded_rectangle(p(47, 99, 83, 105), radius=3 * S, fill=WHITE)

img.resize((1024, 1024), Image.LANCZOS).save(OUT)
print(OUT)
