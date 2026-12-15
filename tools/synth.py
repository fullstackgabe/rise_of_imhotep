"""Sintetizador de efeitos retrô (estilo sfxr) + músicas simples em loop, só stdlib.
Uso: python3 -I synth.py <pasta_saida> <imhotep|wall>"""
import math, random, struct, sys, wave, os

SR = 22050
TAU = 2 * math.pi


def save(path, s, vol=0.9):
    peak = max(1e-9, max(abs(x) for x in s))
    k = vol / peak if peak > vol else 1.0
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x * k)) * 32767)) for x in s))


def n(sec): return int(sec * SR)


def env(i, total, a=0.005, d=None, curve=2.0):
    t = i / SR; T = total / SR
    if t < a: return t / a
    d = d if d is not None else T - a
    x = max(0.0, 1 - (t - a) / max(d, 1e-6))
    return x ** curve


def osc(kind, ph):
    p = ph % 1.0
    if kind == "sin": return math.sin(TAU * p)
    if kind == "sq": return 1.0 if p < 0.5 else -1.0
    if kind == "saw": return 2 * p - 1
    if kind == "tri": return 4 * abs(p - 0.5) - 1
    raise ValueError(kind)


def tone(sec, f0, f1=None, kind="sq", a=0.005, curve=2.0, vib=0.0, vibf=6.0):
    f1 = f0 if f1 is None else f1
    N = n(sec); out = []; ph = 0.0
    for i in range(N):
        r = i / N
        f = f0 * (f1 / f0) ** r
        f *= 1 + vib * math.sin(TAU * vibf * i / SR)
        ph += f / SR
        out.append(osc(kind, ph) * env(i, N, a, curve=curve))
    return out


def noise(sec, a=0.002, curve=2.0, lp=1.0, seed=0):
    rnd = random.Random(seed); N = n(sec); out = []; y = 0.0
    for i in range(N):
        y += lp * (rnd.uniform(-1, 1) - y)
        out.append(y * env(i, N, a, curve=curve))
    return out


def lowpass(s, k):
    y = 0.0; o = []
    for x in s:
        y += k * (x - y); o.append(y)
    return o


def mix(*parts):
    L = max(len(p) for p, _ in parts); o = [0.0] * L
    for p, g in parts:
        for i, x in enumerate(p): o[i] += x * g
    return o


def cat(*parts):
    o = []
    for p in parts: o += p
    return o


def silence(sec): return [0.0] * n(sec)


def at(base, part, t, g=1.0):
    i0 = n(t)
    need = i0 + len(part)
    if need > len(base): base += [0.0] * (need - len(base))
    for i, x in enumerate(part): base[i0 + i] += x * g
    return base


def arp(freqs, step, kind="sq", dur=None):
    o = []
    for f in freqs: o += tone(dur or step, f, kind=kind, curve=1.5)[: n(step)] + [0.0] * max(0, n(step) - n(dur or step))
    return o


def note_hz(m): return 440.0 * 2 ** ((m - 69) / 12)


# --------------------------------------------------------------- músicas
def music(bpm, bars, scale_root, scale, melody, bass, lead="sq", drum="tribal", pad=None, seed=1):
    """melody/bass: listas de (grau_da_escala | None, duração_em_colcheias)."""
    beat = 60 / bpm; eighth = beat / 2
    total = bars * 4 * beat
    out = [0.0] * n(total)

    def deg(d, octv=0):
        o, i = divmod(d, len(scale))
        return note_hz(scale_root + scale[i] + 12 * (o + octv))

    def seq(pattern, octv, kind, g, legato=0.9, curve=1.2, vib=0.0):
        t = 0.0
        while t < total - 1e-6:
            for d, l in pattern:
                if t >= total - 1e-6: break
                dur = l * eighth
                if d is not None:
                    at(out, tone(dur * legato, deg(d, octv), kind=kind, a=0.01, curve=curve, vib=vib), t, g)
                t += dur

    seq(melody, 1, lead, 0.18, vib=0.004)
    seq(bass, -1, "tri", 0.32, legato=0.95, curve=0.6)
    if pad:
        for k in range(int(total / (2 * beat * 4))):
            for d in pad:
                at(out, tone(beat * 8, deg(d), kind="tri", a=0.6, curve=0.8), k * beat * 8, 0.06)
    rnd = random.Random(seed)
    for b in range(int(total / beat)):
        t = b * beat
        if drum == "tribal":
            if b % 4 in (0, 2): at(out, mix((tone(0.22, 110, 45, "sin", curve=3), 1), (noise(0.05, lp=0.3, seed=b), 0.3)), t, 0.55)
            if b % 4 == 3: at(out, tone(0.12, 220, 150, "sin", curve=3), t + beat / 2, 0.3)
            at(out, noise(0.04, lp=0.9, seed=rnd.randint(0, 9999)), t + beat / 2, 0.12)
        elif drum == "march":
            if b % 2 == 0: at(out, tone(0.3, 80, 40, "sin", curve=3), t, 0.6)
            if b % 4 == 2: at(out, noise(0.12, lp=0.6, seed=b), t, 0.25)
            at(out, noise(0.025, lp=0.95, seed=rnd.randint(0, 9999)), t, 0.07)
    # emenda suave do loop
    f = n(0.02)
    for i in range(f):
        out[i] *= i / f; out[-1 - i] *= i / f
    return out


# --------------------------------------------------------------- Rise of Imhotep
def imhotep(d):
    p = lambda name: os.path.join(d, name + ".wav")
    # Thompson: estalo curto + ruído grave
    save(p("shoot"), mix((noise(0.09, lp=0.8, curve=4, seed=1), 1), (tone(0.07, 180, 60, "sq", curve=4), 0.35)), 0.5)
    save(p("enemy_hit"), mix((noise(0.06, lp=0.35, curve=3, seed=2), 1), (tone(0.06, 300, 120, "sq", curve=3), 0.3)), 0.6)
    # múmia desfazendo: gemido descendo + poeira
    groan = tone(0.45, 160, 70, "saw", a=0.02, curve=1.5, vib=0.04, vibf=9)
    save(p("enemy_die"), mix((lowpass(groan, 0.25), 1), (noise(0.4, lp=0.15, curve=2, seed=3), 0.6)), 0.6)
    save(p("player_hurt"), mix((tone(0.18, 420, 160, "sq", curve=2), 0.7), (noise(0.12, lp=0.5, seed=4), 0.5)), 0.7)
    # subir de nível: arpejo frígio dominante (clima egípcio)
    lv = arp([note_hz(m) for m in (64, 65, 68, 71, 76)], 0.07, "sq", 0.12)
    save(p("level_up"), mix((lv, 1), (tone(0.5, note_hz(88), kind="tri", curve=1.5), 0.0)), 0.6)
    save(p("upgrade_pick"), mix((tone(0.08, 660, 880, "sq", curve=2), 0.6), (tone(0.25, 1320, kind="tri", curve=2), 0.5)), 0.6)
    save(p("ui_click"), tone(0.05, 900, 600, "sq", curve=3), 0.4)
    # gongo de onda nova
    gong = mix((tone(2.2, 98, 96, "sin", a=0.005, curve=1.6, vib=0.003, vibf=4), 1), (tone(2.0, 247, 245, "sin", curve=2.2), 0.4),
               (tone(1.6, 333, kind="sin", curve=2.8), 0.25), (noise(0.08, lp=0.5, seed=5), 0.3))
    save(p("wave_start"), gong, 0.7)
    go = arp([note_hz(m) for m in (64, 63, 60, 56)], 0.28, "saw", 0.3)
    save(p("game_over"), lowpass(go, 0.35), 0.7)
    # música: E frígio dominante, 100 bpm, 16 compassos
    E = 52; scale = [0, 1, 4, 5, 7, 8, 10]
    mel = [(4, 2), (5, 1), (4, 1), (2, 2), (1, 2), (0, 3), (None, 1), (1, 1), (2, 1), (4, 2), (5, 2), (4, 4),
           (7, 2), (6, 1), (5, 1), (4, 2), (2, 2), (1, 2), (2, 1), (1, 1), (0, 4), (None, 4)]
    bass = [(0, 3), (0, 1), (None, 2), (0, 2), (0, 3), (0, 1), (1, 2), (0, 2)]
    save(p("music"), music(100, 16, E, scale, mel, bass, lead="saw", drum="tribal", pad=[0, 4]), 0.55)


# --------------------------------------------------------------- wall_defense
def wall(d):
    p = lambda name: os.path.join(d, name + ".wav")
    # flecha: corda + assobio
    twang = tone(0.12, 220, 180, "tri", curve=3)
    whoosh = lowpass(noise(0.22, a=0.03, curve=1.5, lp=0.9, seed=11), 0.5)
    save(p("arrow_shoot"), mix((twang, 0.8), (whoosh, 0.5)), 0.45)
    save(p("arrow_hit"), mix((noise(0.05, lp=0.5, curve=3, seed=12), 1), (tone(0.04, 500, 200, "sq", curve=3), 0.25)), 0.5)
    # barril de fogo: lançamento + explosão
    save(p("fire_launch"), lowpass(noise(0.35, a=0.05, curve=1.2, lp=0.7, seed=13), 0.3), 0.5)
    boom = mix((lowpass(noise(0.7, lp=0.4, curve=2, seed=14), 0.2), 1), (tone(0.5, 90, 35, "sin", curve=2.5), 0.8))
    save(p("fire_explode"), boom, 0.65)
    # obsidiana: zap cristalino
    zap = mix((tone(0.25, 1800, 700, "sin", curve=2), 0.6), (tone(0.25, 2400, 900, "tri", curve=2.5), 0.3),
              (noise(0.08, lp=0.95, curve=3, seed=15), 0.2))
    save(p("crystal_shoot"), zap, 0.45)
    save(p("enemy_die"), mix((noise(0.3, lp=0.25, curve=2, seed=16), 1), (tone(0.25, 300, 90, "saw", curve=2), 0.35)), 0.55)
    # osso / passo pesado de gigante
    save(p("giant_stomp"), mix((tone(0.4, 70, 35, "sin", curve=2), 1), (lowpass(noise(0.25, lp=0.3, seed=17), 0.3), 0.6)), 0.7)
    save(p("boss_roar"), lowpass(mix((tone(1.2, 110, 55, "saw", a=0.08, curve=1.2, vib=0.06, vibf=7), 1),
                                     (noise(1.2, a=0.1, lp=0.3, curve=1.4, seed=18), 0.7)), 0.18), 0.75)
    save(p("melee_hit"), mix((noise(0.07, lp=0.7, curve=3, seed=19), 1), (tone(0.08, 900, 400, "sq", curve=4), 0.3)), 0.55)
    save(p("barricade_hit"), mix((tone(0.12, 160, 110, "tri", curve=3), 1), (noise(0.1, lp=0.4, curve=3, seed=20), 0.7)), 0.55)
    save(p("barricade_break"), mix((lowpass(noise(0.6, lp=0.5, curve=1.8, seed=21), 0.35), 1),
                                   (cat(tone(0.1, 140, 90, "tri"), tone(0.1, 120, 80, "tri"), tone(0.15, 100, 60, "tri")), 0.8)), 0.65)
    save(p("tower_build"), cat(*(mix((tone(0.09, f, f * 0.8, "tri", curve=3), 1), (noise(0.05, lp=0.4, seed=22 + k), 0.6))
                                 for k, f in enumerate((180, 200, 240)))), 0.55)
    save(p("coin"), cat(tone(0.06, 988, kind="sq", curve=1.5), tone(0.22, 1319, kind="sq", curve=2)), 0.35)
    save(p("life_lost"), mix((tone(0.35, 330, 165, "sq", curve=1.5), 0.6), (tone(0.35, 311, 155, "sq", curve=1.5), 0.4)), 0.55)
    # trompa de guerra (onda nova)
    horn = lowpass(mix((tone(1.6, 110, 116, "saw", a=0.15, curve=0.8, vib=0.008, vibf=5), 1),
                       (tone(1.6, 165, 172, "saw", a=0.2, curve=0.8, vib=0.008, vibf=5), 0.5)), 0.12)
    save(p("wave_start"), horn, 0.7)
    save(p("victory"), arp([note_hz(m) for m in (60, 64, 67, 72, 67, 72)], 0.14, "sq", 0.2) + tone(0.6, note_hz(76), kind="sq", curve=1.2), 0.5)
    save(p("defeat"), lowpass(arp([note_hz(m) for m in (57, 56, 55, 52)], 0.35, "saw", 0.4), 0.3), 0.65)
    save(p("ui_click"), tone(0.05, 900, 600, "sq", curve=3), 0.4)
    # música: Ré menor natural, 84 bpm, clima frio
    D = 50; scale = [0, 2, 3, 5, 7, 8, 10]
    mel = [(0, 2), (2, 2), (4, 4), (3, 2), (2, 2), (1, 4), (0, 2), (1, 2), (2, 3), (4, 1), (5, 4), (4, 4),
           (7, 4), (6, 2), (5, 2), (4, 4), (2, 4), (3, 2), (1, 2), (0, 8), (None, 4)]
    bass = [(0, 4), (0, 4), (5, 4), (5, 4), (3, 4), (3, 4), (4, 4), (4, 4)]
    save(p("music"), music(84, 16, D, scale, mel, bass, lead="tri", drum="march", pad=[0, 2, 4]), 0.55)


if __name__ == "__main__":
    out, which = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    {"imhotep": imhotep, "wall": wall}[which](out)
    print("ok", sorted(os.listdir(out)))


# --------------------------------------------------------------- música de menu (Rise of Imhotep)
def imhotep_menu(d):
    """Calma: alaúde dedilhado (triângulo com ataque rápido) em E frígio dominante, drone grave,
    pandeiro leve. 72 bpm, 16 compassos (~53 s), emenda suave."""
    bpm = 72; beat = 60 / bpm; e8 = beat / 2; bars = 16
    total = bars * 4 * beat; out = [0.0] * n(total)
    root = 52; sc = [0, 1, 4, 5, 7, 8, 10]
    def deg(dg, o=0):
        q, i = divmod(dg, 7); return note_hz(root + sc[i] + 12 * (q + o))
    def pluck(f, dur, g):
        # duas cordas levemente desafinadas = timbre de alaúde
        return mix((tone(dur, f, kind="tri", a=0.003, curve=3.2), g), (tone(dur, f * 1.004, kind="saw", a=0.003, curve=5), g * 0.25))
    mel = [(4, 2), (5, 1), (4, 1), (2, 4), (1, 2), (2, 1), (1, 1), (0, 4), (None, 2),
           (0, 1), (1, 1), (2, 2), (4, 2), (5, 3), (4, 1), (2, 2), (1, 2), (0, 6), (None, 2),
           (7, 2), (6, 1), (5, 1), (4, 4), (5, 2), (4, 1), (2, 1), (1, 4), (None, 2),
           (2, 1), (1, 1), (0, 2), (1, 2), (2, 2), (1, 2), (0, 8), (None, 4)]
    t = 0.0
    while t < total - 1e-6:
        for dg, l in mel:
            if t >= total - 1e-6: break
            if dg is not None:
                at(out, pluck(deg(dg, 1), min(l * e8 * 1.6, 2.0), 0.22), t)
                if l >= 4:  # trêmulo de alaúde nas notas longas
                    for k in range(1, int(l)):
                        at(out, pluck(deg(dg, 1), e8 * 1.2, 0.08), t + k * e8)
            t += l * e8
    # drone (tônica + quinta), respirando
    for k in range(int(total / (beat * 8))):
        at(out, tone(beat * 8, deg(0, -1), kind="tri", a=1.2, curve=0.7), k * beat * 8, 0.16)
        at(out, tone(beat * 8, deg(4, -1), kind="sin", a=1.5, curve=0.8), k * beat * 8, 0.07)
    # percussão de mão bem leve: dum (grave) e tak (agudo)
    for b in range(int(total / beat)):
        tb = b * beat
        if b % 4 == 0: at(out, tone(0.25, 95, 55, "sin", curve=3), tb, 0.35)
        if b % 4 == 2: at(out, tone(0.18, 120, 70, "sin", curve=3), tb + e8, 0.22)
        at(out, noise(0.03, lp=0.95, seed=900 + b), tb + e8, 0.05)
    f = n(0.03)
    for i in range(f):
        out[i] *= i / f; out[-1 - i] *= i / f
    save(os.path.join(d, "music_menu.wav"), out, 0.5)


if __name__ == "__main__" and len(sys.argv) > 2 and sys.argv[2] == "imhotep_menu":
    pass


# ---------------------------------------------------------------- opções novas (14/12, usuário: "o tiro e o inimigo morrendo podem ser outros?")
def echo(s, delay, g, times=3):
    out = s + [0.0] * (n(delay) * times)
    for k in range(1, times + 1):
        at(out, s, delay * k, g ** k)
    return out

def imhotep_options(d):
    os.makedirs(d, exist_ok=True); p = lambda x: os.path.join(d, x + ".wav")
    # TIRO 1 — estalo seco: ruído curtinho e grave + baque
    crack = lowpass(noise(0.07, a=0.001, curve=5, lp=0.9, seed=31), 0.6)
    thump = tone(0.09, 140, 45, "sin", a=0.001, curve=3)
    save(p("tiro_1_estalo_seco"), mix((crack, 1), (thump, 0.9)), 0.5)
    # TIRO 2 — retrô "pew": varredura de onda quadrada do agudo pro grave
    pew = tone(0.11, 1100, 180, "sq", a=0.001, curve=2.2)
    save(p("tiro_2_retro_pew"), mix((lowpass(pew, 0.5), 1), (noise(0.03, curve=4, lp=0.7, seed=32), 0.3)), 0.32)
    # TIRO 3 — tiro de rifle com eco do deserto
    shot = mix((lowpass(noise(0.12, a=0.001, curve=3.5, lp=0.8, seed=33), 0.45), 1), (tone(0.12, 110, 40, "sin", a=0.001, curve=2.5), 0.8))
    save(p("tiro_3_rifle_eco"), echo(shot, 0.09, 0.35, 3), 0.5)
    # MORTE 1 — vira pó: areia esfarelando e um sopro
    dust = []
    r = random.Random(40)
    base = lowpass(noise(0.55, a=0.01, curve=1.6, lp=0.5, seed=41), 0.18)
    grains = [0.0] * n(0.55)
    for _ in range(70):                                   # grãozinhos estalando
        t0 = r.uniform(0, 0.45); g = tone(0.008, r.uniform(1500, 3500), None, "tri", a=0.0005, curve=3)
        at(grains, g, t0, r.uniform(0.1, 0.3) * (1 - t0 / 0.55))
    save(p("morte_1_vira_po"), mix((base, 1), (grains, 0.6), (tone(0.15, 90, 50, "sin", a=0.002, curve=3), 0.5)), 0.55)
    # MORTE 2 — gemido curto de múmia + poeira
    groan = tone(0.38, 170, 70, "saw", a=0.02, curve=1.6, vib=0.04, vibf=9)
    save(p("morte_2_gemido"), mix((lowpass(groan, 0.12), 1), (lowpass(noise(0.35, a=0.05, curve=2, lp=0.4, seed=42), 0.2), 0.5)), 0.55)
    # MORTE 3 — retrô: notas descendo + "puf"
    notes = cat(tone(0.05, 520, None, "sq", curve=1.5), tone(0.05, 390, None, "sq", curve=1.5), tone(0.08, 260, 180, "sq", curve=2))
    save(p("morte_3_retro"), mix((lowpass(notes, 0.45), 1), (lowpass(noise(0.2, a=0.01, curve=2.5, lp=0.5, seed=43), 0.3), 0.5)), 0.3)


def sand_fall(path):
    """Morte = areia escorrendo (usuário 14/12: "não barulho de explosão, de areia mesmo caindo"):
    chiado agudo e fino que começa forte e vai rareando, feito de muitos grãozinhos, sem baque grave."""
    dur = 0.85; out = [0.0] * n(dur); r = random.Random(77)
    hiss = noise(dur, a=0.02, curve=1.3, lp=1.0, seed=78)
    lo = lowpass(hiss, 0.25)
    hiss = [h - l for h, l in zip(hiss, lo)]               # passa-alta: tira o grave ("sem explosão")
    for i in range(len(out)):
        t = i / SR
        out[i] += hiss[i] * 0.55 * (1 - t / dur) ** 1.4
    for _ in range(260):                                   # grãos: estalinhos rápidos, rareando no fim
        t0 = dur * (r.random() ** 1.8)
        g = tone(0.004, r.uniform(3000, 7000), None, "tri", a=0.0003, curve=4)
        at(out, g, t0, r.uniform(0.08, 0.25) * (1 - t0 / dur))
    f = n(0.01)
    for i in range(f): out[i] *= i / f
    save(path, out, 0.5)


def imhotep_soft(d):
    """Versões suaves (usuário 14/12: "os outros sons mais suaves igual o tiro, tá muito estrondoso"):
    sem onda quadrada, ataque macio, agudos filtrados, curtos e com volume baixo."""
    p = lambda name: os.path.join(d, name + ".wav")
    # acerto na múmia: "tup" abafado
    save(p("enemy_hit"), mix((lowpass(noise(0.045, a=0.001, curve=4, lp=0.6, seed=52), 0.3), 0.8), (tone(0.05, 230, 150, "sin", a=0.002, curve=3), 0.7)), 0.3)
    # jogador ferido: "uf" grave e curto
    save(p("player_hurt"), lowpass(mix((tone(0.16, 300, 170, "tri", a=0.004, curve=2.2), 1), (noise(0.08, a=0.002, curve=3, lp=0.4, seed=54), 0.3)), 0.25), 0.42)
    # subir de nível: arpejo de triângulo com sininho no fim
    notes = [note_hz(m) for m in (64, 68, 71, 76)]
    lv = [0.0] * n(0.75)
    for i, f in enumerate(notes):
        at(lv, tone(0.32, f, kind="tri", a=0.004, curve=2.2), i * 0.07, 0.8)
    at(lv, tone(0.45, note_hz(88), kind="sin", a=0.003, curve=2.5), 0.28, 0.35)
    save(p("level_up"), lowpass(lv, 0.45), 0.36)
    # escolher melhoria: sininho duplo
    ch = [0.0] * n(0.35)
    at(ch, tone(0.25, 880, kind="sin", a=0.002, curve=2.5), 0.0, 0.8)
    at(ch, tone(0.28, 1320, kind="sin", a=0.002, curve=2.5), 0.06, 0.6)
    save(p("upgrade_pick"), ch, 0.3)
    # clique: tic suave
    save(p("ui_click"), tone(0.03, 760, 620, "sin", a=0.001, curve=3), 0.22)
    # gongo de onda: mais curto, ataque macio, sem estalo de ruído
    gong = mix((tone(1.5, 196, 194, "sin", a=0.012, curve=2.0, vib=0.003, vibf=4), 1), (tone(1.2, 294, 293, "sin", a=0.012, curve=2.6), 0.35),
               (tone(0.9, 392, kind="sin", a=0.01, curve=3.2), 0.18))
    save(p("wave_start"), gong, 0.38)
    # fim de jogo: notas descendo, triângulo filtrado
    go = [0.0] * n(1.4)
    for i, m in enumerate((64, 63, 60, 56)):
        at(go, tone(0.5, note_hz(m), kind="tri", a=0.01, curve=1.8), i * 0.28, 0.9)
    save(p("game_over"), lowpass(go, 0.3), 0.45)


def hit_options(d):
    """Opções do acerto na múmia (usuário 14/12 não gostou do "tup")."""
    os.makedirs(d, exist_ok=True); p = lambda x: os.path.join(d, x + ".wav")
    # 1 — pano: bandagem sendo atingida, sopro curto de ruído médio
    cloth = lowpass(noise(0.07, a=0.002, curve=2.5, lp=0.9, seed=61), 0.35)
    save(p("acerto_1_pano"), cloth, 0.28)
    # 2 — areia: pequeno punhado de areia espirrando (chiado fino curtinho)
    s = noise(0.08, a=0.001, curve=3, lp=1.0, seed=62); lo = lowpass(s, 0.3)
    save(p("acerto_2_areia"), [a - b for a, b in zip(s, lo)], 0.22)
    save(p("acerto_2_areia_suave"), lowpass([a - b for a, b in zip(s, lo)], 0.45), 0.2)   ## mais suave (14/12)
    # 3 — madeira seca: "toc" de osso/madeira, agudo e curto
    save(p("acerto_3_toc"), mix((tone(0.035, 900, 700, "sin", a=0.0005, curve=4), 1), (tone(0.03, 1800, None, "sin", a=0.0005, curve=5), 0.3)), 0.22)


def sand_puff(path):
    """Morte mais suave (usuário 14/12: "o barulho da múmia explodindo tá muito forte ainda"):
    sopro curto e abafado de areia, ataque macio, sem estalos agudos nem grave."""
    dur = 0.35
    s = noise(dur, a=0.015, curve=2.2, lp=0.7, seed=91)
    lo = lowpass(s, 0.12)
    s = lowpass([a - b for a, b in zip(s, lo)], 0.35)       # banda média: "fff" de areia
    save(path, s, 0.22)


def soft_options(d):
    """Opções suaves (usuário 14/12: só tiro, acerto na múmia, dano no jogador e morte da múmia;
    "gere novamente pra eu ver e deixe todos os áudios suaves"). Ataque macio, sem agudo cortante."""
    os.makedirs(d, exist_ok=True); p = lambda x: os.path.join(d, x + ".wav")
    def band(s, lo, hi):
        a = lowpass(s, hi); b = lowpass(a, lo)
        return [x - y for x, y in zip(a, b)]
    # --- múmia levando tiro
    save(p("acerto_A_areia_fofa"), band(noise(0.06, a=0.004, curve=3, seed=101), 0.08, 0.35), 0.2)
    save(p("acerto_B_pano_abafado"), lowpass(noise(0.07, a=0.003, curve=3, seed=102), 0.12), 0.25)
    save(p("acerto_C_tup_baixo"), tone(0.06, 190, 140, "sin", a=0.004, curve=3), 0.25)
    # --- jogador levando dano
    save(p("dano_A_uf_grave"), lowpass(tone(0.14, 240, 160, "sin", a=0.006, curve=2.2), 0.3), 0.32)
    save(p("dano_B_baque_macio"), mix((tone(0.12, 150, 90, "sin", a=0.004, curve=2.5), 1), (lowpass(noise(0.08, a=0.003, curve=3, seed=104), 0.1), 0.4)), 0.32)
    dn = [0.0] * n(0.22)
    at(dn, tone(0.1, 440, 400, "tri", a=0.005, curve=2.5), 0.0, 0.7)
    at(dn, tone(0.12, 330, 300, "tri", a=0.005, curve=2.5), 0.08, 0.7)
    save(p("dano_C_dois_tons"), lowpass(dn, 0.35), 0.25)
    # --- múmia explodindo em areia
    save(p("morte_A_sopro"), band(noise(0.3, a=0.02, curve=2.2, seed=105), 0.1, 0.3), 0.2)
    dd = band(noise(0.45, a=0.01, curve=1.8, seed=106), 0.06, 0.25)
    save(p("morte_B_areia_caindo"), dd, 0.18)
    save(p("morte_C_puf_grave"), mix((lowpass(noise(0.25, a=0.01, curve=2.5, seed=107), 0.08), 1), (tone(0.18, 110, 70, "sin", a=0.01, curve=2.5), 0.4)), 0.28)


def uf_agudo(path):
    """Dano da Nadia: o mesmo "uf" do Jack, uma oitava e pouco acima (usuário 14/12)."""
    save(path, lowpass(tone(0.13, 560, 380, "sin", a=0.006, curve=2.2), 0.45), 0.3)
