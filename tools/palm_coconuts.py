"""Coqueiro do jogo (usuário 16/12): troca a massa preta embaixo das folhas por três cocos e os buracos pretos da
copa por verde-escuro. Os cocos têm alfa 250: é como o shader (`props.PALM_WIND`) sabe que são cocos. Uso: python3 -I tools/palm_coconuts.py <palm.png original> <saida.png>"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import png
hx = lambda s: tuple(int(s[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
BLACK, GREEN, GREEN2 = hx("24170c"), hx("2f4420"), hx("3f5f2a")
NUT = {k: hx(c)[:3] + (250,) for k, c in (("g", "24170c"), ("i", "5c3c24"), ("k", "7a5232"), ("j", "966840"), ("l", "c8955a"))}
GRANDE = ("..gggg..", ".gjjjkg.", "gjlljjkg", "gjlljkkg", "gjjjkkkg", "gkjkkkig", ".gkkiig.", "..gggg..")
MEDIO = ("..ggg..", ".gjjkg.", "gjlljkg", "gjljkkg", "gjjkkig", ".gkkig.", "..ggg..")
PEQUENO = ("..gg..", ".gjkg.", "gjljkg", "gjjkkg", ".gkig.", "..gg..")
w, h, p = png.read(sys.argv[1]); p = list(p)
leaf = [c[3] > 128 and c[1] > c[0] for c in p]          # folhas do desenho original
for y in range(8, 34):
    for x in range(w):
        c = p[y * w + x]
        if c[3] > 128 and c[0] > c[1]:                     # marrom ou preto no meio das folhas
            p[y * w + x] = GREEN2 if (x + 2 * y) % 5 == 0 else GREEN
for shape, x0, y0 in ((GRANDE, 30, 28), (PEQUENO, 35, 32), (MEDIO, 28, 33)):   # tamanhos diferentes, todos embaixo das folhas (usuário)
    for y, row in enumerate(shape):
        for x, k in enumerate(row):
            if k != "." and not leaf[(y0 + y) * w + x0 + x]: p[(y0 + y) * w + x0 + x] = NUT[k]
png.write(sys.argv[2], w, h, p)
