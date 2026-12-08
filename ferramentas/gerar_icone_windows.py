"""Ícone do Windows (app_icon.ico) a partir do ícone do iPhone (gerar_icone.py). O Windows
não arredonda sozinho: quadrado de cantos arredondados com pouca margem transparente,
como os ícones do Windows 11.

uso: python3 gerar_icone_windows.py <Icon-App-1024.png> <windows/runner/resources/app_icon.ico>"""
import sys
from PIL import Image, ImageDraw

SRC, DST = sys.argv[1], sys.argv[2]
SIZE, BOX, RADIUS = 1024, 944, 170

art = Image.open(SRC).convert('RGBA').resize((BOX, BOX), Image.LANCZOS)
mask = Image.new('L', (BOX * 4, BOX * 4), 0)
ImageDraw.Draw(mask).rounded_rectangle((0, 0, BOX * 4 - 1, BOX * 4 - 1), radius=RADIUS * 4, fill=255)
art.putalpha(mask.resize((BOX, BOX), Image.LANCZOS))

icon = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
off = (SIZE - BOX) // 2
icon.paste(art, (off, off), art)

icon.save(DST, sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])
print(DST)
