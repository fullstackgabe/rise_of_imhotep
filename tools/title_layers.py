"""Gera as camadas do fundo da tela de título (Rise of Imhotep) como faixas que emendam
consigo mesmas na horizontal (tudo desenhado com x módulo W). Paleta tirada de
backgrounds/egypt_landscape.png. Uso: python3 -I title_layers.py <dir_png_py> <saida>"""
import math, random, sys, os
sys.path.insert(0, sys.argv[1]); import png

W, H = 480, 200          # 480 px × 3.6 = 1728 px: maior que a tela (1280), cada faixa repete sozinha
HORIZON = 126
OUT = sys.argv[2]; os.makedirs(OUT, exist_ok=True)

def hx(s): return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

SKY = [hx(c) for c in ("f7aa56", "f8b04e", "f8b95a", "fbc867", "facc70", "fcd580", "fcdb85", "fdf8aa")]
CLOUD_L, CLOUD_M, CLOUD_S = hx("fef8cd"), hx("fbdca3"), hx("f9d69f")
SUN, SUN_RING = hx("fdf7c5"), hx("fdf8aa")
PYR_SH, PYR_SH2, PYR_LIT, PYR_LIT2, PYR_HI, PYR_LINE, PYR_EDGE = (hx(c) for c in ("9a4838", "8a3f33", "f8b95a", "fbc867", "fef8cd", "e0913f", "fdf8aa"))
SAND = [hx(c) for c in ("fcd580", "fbb555", "f9b950", "ef9a4c", "eb9248", "c97433", "b06319", "a9562a")]
PYR_SH_LINE, PYR_SH_TOP, PYR_SH_BOUNCE, PYR_SH_CORE = (hx(c) for c in ("6e2c28", "a8553f", "b0603e", "82382f"))
DARK, DARK2, PALM = hx("471e1c"), hx("3a1717"), hx("1d091d")
CLEAR = (0, 0, 0, 0)


def canvas(fill=CLEAR): return [fill] * (W * H)


def put(img, x, y, c):
    if 0 <= y < H: img[y * W + (x % W)] = c


def seam_wave(x, terms, phase_seed):
    r = random.Random(phase_seed)
    return sum(a * math.sin(2 * math.pi * k * x / W + r.uniform(0, 6.28)) for k, a in terms)


# ---------------------------------------------------------------- céu (parado)
def sky():
    img = canvas()
    for y in range(H):
        t = min(1.0, y / HORIZON)
        # faixas de cor com degrau (pixel art), com pontilhado nas transições
        f = t * (len(SKY) - 1)
        i = int(f); frac = f - i
        for x in range(W):
            j = i + (1 if frac > 0.5 + 0.35 * (((x + y) % 2) - 0.5) else 0)
            put(img, x, y, SKY[min(j, len(SKY) - 1)])
    # sol
    cx, cy, r = 285, 98, 26
    for y in range(cy - r - 3, cy + r + 4):
        for x in range(cx - r - 3, cx + r + 4):
            d = math.hypot(x - cx, y - cy)
            if d <= r: put(img, x, y, SUN)
            elif d <= r + 2 and (x + y) % 2 == 0: put(img, x, y, SUN_RING)
    return img


# ---------------------------------------------------------------- nuvens
def clouds():
    img = canvas(); r = random.Random(3)
    for cx, cy, s in ((40, 30, 1.0), (170, 55, 0.7), (280, 22, 0.9), (400, 48, 0.6)):
        puffs = [(cx + int(dx * s), cy + int(dy * s), int(rr * s)) for dx, dy, rr in
                 ((0, 0, 9), (12, -4, 11), (26, 0, 8), (-12, 3, 6), (38, 3, 5))]
        bottom = cy + int(6 * s)
        for px, py, rr in puffs:
            for y in range(py - rr, bottom + 1):
                for x in range(px - rr, px + rr + 1):
                    if (x - px) ** 2 + (y - py) ** 2 <= rr * rr:
                        c = CLOUD_L if y < py - rr * 0.2 else CLOUD_M
                        if y >= bottom - 1: c = CLOUD_S
                        put(img, x, y, c)
        for x in range(cx - int(20 * s), cx + int(60 * s)):   # risco fino embaixo
            put(img, x, bottom + 1, CLOUD_S)
    return img


# ---------------------------------------------------------------- pirâmides
def pyramid(img, ax, ay, base, hw, seed):
    ## Face da sombra refeita (usuário 15/12: "esse lado esquerdo da pirâmide tá feio"): antes era
    ## um bordô chapado com pontinhos soltos e uma "rachadura" tracejada. Agora tem as mesmas fiadas
    ## de blocos da face iluminada em tons escuros, luz refletida da areia perto da base, faixa mais
    ## escura colada na aresta e contorno em degraus no lado esquerdo.
    rnd = random.Random(seed)
    ridge_x = ax + int(hw * 0.18)
    for y in range(ay, base + 1):
        t = (y - ay) / max(1, base - ay)
        lx = ax - hw * t; rx = ax + hw * t; mx = ax + (ridge_x - ax) * t
        row = (y - ay) // 5; ry = (y - ay) % 5
        x_l = int(round(lx))
        for x in range(x_l, int(round(rx)) + 1):
            if x <= mx:
                c = PYR_SH
                if y > ay + 2:
                    if ry == 0: c = PYR_SH_LINE                       # junta horizontal
                    elif (x + row * 4) % 9 == 0: c = PYR_SH_LINE     # junta vertical alternada
                    elif ry == 1: c = PYR_SH_TOP                      # topo do bloco pega um pouco de luz
                if t > 0.8 and c == PYR_SH: c = PYR_SH_BOUNCE         # areia refletindo na base
                if mx - x < 1.5 and c != PYR_SH_LINE: c = PYR_SH_CORE  # sombra mais funda na aresta
                if x == x_l: c = PYR_SH_LINE                          # contorno do lado esquerdo
            else:
                c = PYR_LIT if (y // 3) % 2 == 0 else PYR_LIT2
                if ry == 0 and y > ay + 2: c = PYR_LINE
                elif (x + row * 4) % 9 == 0 and ry != 0: c = PYR_LINE
            put(img, x, y, c)
        put(img, int(round(mx)), y, PYR_EDGE)            # aresta iluminada
        if (y - ay) % 2 == 0: put(img, int(round(rx)), y, PYR_HI)


def pyramids():
    img = canvas()
    ## Individuais, de tamanhos diferentes, nenhuma muito pequena (usuário 14/12: não gostou do trio
    ## de mini nem das iguais). Bases sem encostar umas nas outras. (x do topo, y do topo, meia base, seed)
    for ax, ay, hw, s in (
        (330, 92, 30, 4),    # menor (ainda bem visível)
        (225, 60, 52, 2),    # média alta
        (420, 72, 44, 5),    # média
        (70, 24, 86, 1),     # gigante
    ):
        pyramid(img, ax, ay, HORIZON + 2, hw, s)
    return img


# ---------------------------------------------------------------- dunas
def dunes(top_base, terms, seed, palette, stripe_every):
    img = canvas()
    for x in range(W):
        top = int(top_base + seam_wave(x, terms, seed))
        for y in range(max(0, top), H):
            d = y - top
            k = min(len(palette) - 1, d // stripe_every)
            # listras de vento acompanhando a crista
            if (d + int(seam_wave(x, ((3, 2.0),), seed + 9))) % (stripe_every * 2) == 0:
                k = min(len(palette) - 1, k + 1)
            c = palette[k]
            if d == 0: c = SAND[0]
            put(img, x, y, c)
    return img


# ---------------------------------------------------------------- morros escuros + palmeiras
PALM_MID, PALM_RIM = hx("4a1d22"), hx("a8482f")   # volume e luz do pôr do sol, vinda da direita


def palm(img, bx, by, h, lean, seed):
    """Coqueiro (refeito 16/12, usuário: "melhore esses coqueiros"): tronco curvo que afina, com anéis, e folhas em
    arco com folíolos pendurados, as de trás mais curtas. Silhueta escura com fio de luz do lado do sol."""
    r = random.Random(seed)
    k = h / 46.0
    for i in range(h + 1):                              # tronco
        t = i / h
        x = bx + lean * (t ** 1.7); half = 2.6 * (1 - t) ** 2 * k + 1.1
        x0, x1 = int(round(x - half)), int(round(x + half))
        for xx in range(x0, x1 + 1):
            c = PALM_RIM if xx == x1 and i % 4 != 0 else (PALM_MID if i % 4 == 0 and xx > x0 else PALM)
            put(img, xx, by - i, c)
    tx, ty = bx + lean, by - h

    def frond(dx, rise, drop, back):
        """arco do miolo até (dx, drop), subindo `rise` no meio"""
        n = int(abs(dx) * 1.6 + drop + 10); last = None
        for s in range(n + 1):
            u = s / n
            x = tx + dx * (1 - (1 - u) ** 1.35)
            y = ty - rise * 4 * u * (1 - u) * (1 - 0.25 * u) + drop * u ** 2.2
            p = (int(round(x)), int(round(y)))
            if p == last: continue
            last = p
            size = math.sin(math.pi * min(1.0, u * 0.86 + 0.14)) * (4.5 if back else 7.5) * k + 0.6
            size *= 1.0 if p[0] % 2 or u < 0.5 else 0.62            # folíolos: um comprido, um curto
            side = 1 if dx > 0 else -1
            for q in range(int(round(size)) + 1):
                put(img, p[0] + (side if q > size * 0.6 else 0), p[1] + q, PALM_MID if back else PALM)
            if not back and 0.08 < u < 0.93: put(img, p[0], p[1], PALM_RIM if dx > 0 else PALM_MID)

    j = lambda v: (v + r.uniform(-1.2, 1.2)) * k
    for dx, rise, drop in ((-15, 11, 6), (14, 12, 4)): frond(j(dx), j(rise), j(drop), True)
    for dx, rise, drop in ((-25, 8, 8), (26, 8, 9), (-19, 3, 17), (20, 3, 18), (-9, 12, -3), (11, 11, -2)): frond(j(dx), j(rise), j(drop), False)
    for dx, dy in ((-2, 1), (1, 2), (3, 0)):             # cocos
        for a in (0, 1):
            for b in (0, 1): put(img, int(tx + dx * k) + a, int(ty + dy * k) + b + 1, PALM_MID if a and not b else PALM)


def hills():
    img = canvas()
    bumps = ((20, 158, 50), (250, 176, 34), (380, 166, 42))   # centro x, topo y, meia largura
    tops = []
    for x in range(W):
        best = H + 5
        for cx, ty, hwid in bumps:
            dx = min(abs(x - cx), W - abs(x - cx))
            if dx < hwid * 1.8:
                y = ty + (dx / hwid) ** 2 * 30 + seam_wave(x, ((17, 1.2), (29, 0.8)), cx)
                best = min(best, y)
        tops.append(int(best))
        for y in range(max(0, int(best)), H):
            put(img, x, y, DARK if (y - best) > 3 or (x + y) % 3 else DARK2)
    for i, (bx, h, lean) in enumerate(((14, 50, 9), (44, 34, -7), (384, 46, -9), (262, 46, 8), (238, 32, -6))):
        palm(img, bx, tops[bx % W] + 2, h, lean, 50 + i)
    return img


layers = {
    "title_sky": sky(),
    "title_clouds": clouds(),
    "title_pyramids": pyramids(),
    "title_dunes_far": dunes(HORIZON - 2, ((1, 3), (2, 2), (5, 1)), 11, SAND[1:5], 4),
    "title_dunes_near": dunes(158, ((1, 6), (3, 4), (4, 2)), 12, SAND[3:], 5),
    "title_hills": hills(),
}
for name, img in layers.items():
    png.write(os.path.join(OUT, name + ".png"), W, H, img)

# prévia: duas larguras lado a lado (mostra a emenda), ×2
comp = canvas(); comp = [c for c in layers["title_sky"]]
for name in ("title_clouds", "title_pyramids", "title_dunes_far", "title_dunes_near", "title_hills"):
    for i, c in enumerate(layers[name]):
        if c[3]: comp[i] = c
SC = 2; PW = W * 2
prev = []
for y in range(H * SC):
    for x in range(PW * SC):
        prev.append(comp[(y // SC) * W + (x // SC) % W])
png.write(os.path.join(OUT, "_preview.png"), PW * SC, H * SC, prev)
print("ok")
