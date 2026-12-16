"""Sombra do coqueiro: o contorno dele deitado no chão para a direita e um pouco para cima, como a da pirâmide.
Tira a mancha antiga de palm.png e grava palm_shadow.png. Uso: python3 tools/palm_shadow.py"""
import os, png
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "props")
W, H, px = png.read(P + "/palm.png")
OLD, SAND = (150, 104, 64), (226, 178, 115, 255)
COLOR = (101, 50, 17, 102)                # sobre a areia dá o mesmo tom da sombra da pirâmide
lum = lambda c: (0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]) / 255
bottom = max(i // W for i, c in enumerate(px) if c[3])
trunk = lambda y: [x for x in range(W) if px[y * W + x][3] and lum(px[y * W + x]) < 0.3]
feet = max(y for y in range(H) if trunk(y))          # última linha do tronco
fx = sum(trunk(feet)) / len(trunk(feet))
for y in range(bottom - 12, bottom + 1):             # mancha antiga, à direita do tronco
    t = trunk(y)
    for x in range((max(t) + 1) if t else 0, W):
        if px[y * W + x][3] and px[y * W + x][:3] != SAND[:3] and lum(px[y * W + x]) < 0.62: px[y * W + x] = SAND
solid = [bool(c[3]) and (i // W < bottom - 12 or (trunk(i // W) and min(trunk(i // W)) <= i % W <= max(trunk(i // W)))) for i, c in enumerate(px)]
A, B, C, D = 0.46, 0.45, 0.13, 0.27                  # x = A*altura + B*lado;  y = -C*altura + D*lado
det = A * D + B * C
SW, SH = 64, 40; ox, oy = 4, 27                      # (ox, oy) = pé do tronco na imagem da sombra
out = [(0, 0, 0, 0)] * (SW * SH)
for y in range(SH):
    for x in range(SW):
        hit = 0
        for sx in (0.17, 0.5, 0.83):
            for sy in (0.17, 0.5, 0.83):
                u, v = x + sx - ox, y + sy - oy
                h = (D * u - B * v) / det; d = (C * u + A * v) / det
                X, Y = int(fx + d + 0.5), int(feet - h + 0.5)
                hit += 0 <= X < W and 0 <= Y <= feet and solid[Y * W + X]
        if hit >= 4: out[y * SW + x] = COLOR
png.write(P + "/palm.png", W, H, px); png.write(P + "/palm_shadow.png", SW, SH, out)
print("pe", fx, feet, "base", bottom + 1)
