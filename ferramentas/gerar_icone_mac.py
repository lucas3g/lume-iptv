"""Ícones do Mac a partir do ícone do iPhone (gerar_icone.py). O macOS não arredonda
sozinho: segue a grade da Apple, um quadrado de cantos arredondados de 824 px
centralizado em 1024 px, com margem transparente.

uso: python3 gerar_icone_mac.py <Icon-App-1024.png> <pasta AppIcon.appiconset do macOS>"""
import sys
from PIL import Image, ImageDraw

SRC, DST = sys.argv[1], sys.argv[2]
SS = 4
BOX, RADIUS = 824, 185

art = Image.open(SRC).convert('RGBA').resize((BOX * SS, BOX * SS), Image.LANCZOS)
mask = Image.new('L', art.size, 0)
ImageDraw.Draw(mask).rounded_rectangle((0, 0, BOX * SS - 1, BOX * SS - 1), radius=RADIUS * SS, fill=255)
art.putalpha(mask)

icon = Image.new('RGBA', (1024 * SS, 1024 * SS), (0, 0, 0, 0))
off = (1024 - BOX) // 2 * SS
icon.paste(art, (off, off), art)
icon = icon.resize((1024, 1024), Image.LANCZOS)

for size in (16, 32, 64, 128, 256, 512, 1024):
    icon.resize((size, size), Image.LANCZOS).save(f'{DST}/app_icon_{size}.png')
print(DST)
