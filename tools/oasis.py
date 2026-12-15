"""Redesenha o oásis sobre o contorno de props/oasis_mask.png (o desenho antigo, que também dá a colisão).
Uso: python3 tools/oasis.py  ->  props/oasis.png"""
import math, random, subprocess, os
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "props")
W, H = 160, 112
raw = subprocess.run(["ffmpeg","-v","error","-i",ROOT+"/oasis_mask.png","-f","rawvideo","-pix_fmt","rgba","-"],capture_output=True).stdout
src = lambda x, y: raw[(y*W+x)*4:(y*W+x)*4+4]
hx = lambda s: tuple(int(s[i:i+2], 16) for i in (0, 2, 4))
R = random.Random(11)
BAYER = [[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]]
def ramp(cols, t, x, y):
    t = max(0, min(.999, t)) * (len(cols)-1); i = int(t)
    return hx(cols[i + (1 if t-i > (BAYER[y%4][x%4]+.5)/16 else 0)])
def big(test):
    seen, best = set(), set()
    for y in range(H):
        for x in range(W):
            if (x,y) in seen or not test(src(x,y)): continue
            st, c = [(x,y)], {(x,y)}; seen.add((x,y))
            while st:
                a,b = st.pop()
                for n in ((a+1,b),(a-1,b),(a,b+1),(a,b-1)):
                    if 0<=n[0]<W and 0<=n[1]<H and n not in seen and test(src(*n)): seen.add(n); c.add(n); st.append(n)
            if len(c) > len(best): best = c
    return best
water = big(lambda c: c[3]>128 and c[2] > c[0]+15)
hole  = big(lambda c: c[3]>128 and (c[2] > c[0]+15 or (c[0]<168 and c[0]>c[1]>c[2] and c[1]<128)))
bank  = hole - water
def dist(inside, box=None):
    out = {}; front = [p for p in inside if any((p[0]+a,p[1]+b) not in inside for a,b in ((1,0),(-1,0),(0,1),(0,-1)))]
    for p in front: out[p] = 1
    d = 1
    while front:
        d += 1; nx = []
        for x,y in front:
            for n in ((x+1,y),(x-1,y),(x,y+1),(x,y-1)):
                if n in inside and n not in out: out[n] = d; nx.append(n)
        front = nx
    return out
img = {}
noise = lambda x, y: math.sin(x*.31+y*.17)+math.sin(x*.13-y*.29+2)+math.sin(x*.07+y*.41+4)
# areia molhada em volta
allp = {(x,y) for x in range(W) for y in range(H)}
out = dist(allp - hole)
near = {}
fr = list(hole); seen = set(hole)
for d in range(1, 8):
    nx = []
    for x,y in fr:
        for n in ((x+1,y),(x-1,y),(x,y+1),(x,y-1)):
            if n not in seen and 0<=n[0]<W and 0<=n[1]<H: seen.add(n); nx.append(n); near[n] = d
    fr = nx
for (x,y),d in near.items():
    t = d + noise(x,y)*.6
    if d <= 1: img[x,y] = hx("a77b4b")
    elif t < 3.6: img[x,y] = hx("c08d55")
    elif t < 6.4 and (x+y)%2 == 0: img[x,y] = hx("cf9d62")
# margem de terra em camadas
for x,y in bank:
    u = 1
    while (x,y-u) in bank: u += 1
    v = 1
    while (x,y+v) in bank: v += 1
    t = u/(u+v) + noise(x*2,y)*.035
    img[x,y] = ramp(["b98850","9a6a42","845535","6b4229","4b2c1c"], t, x, y)
    if u == 1: img[x,y] = hx("d6a466")
    if v == 1: img[x,y] = hx("38231a")
    elif R.random() < .035: img[x,y] = hx("c08d55")
# água: rasa e clara na beira, funda no meio, sombra da margem em cima
dw = dist(water); m = max(dw.values())
for x,y in water:
    u = 0
    while (x,y-u) in water and u < 14: u += 1
    shade = 0
    if u < 14 and (x,y-u) in bank: shade = (14-u)/14
    t = min(1, dw[x,y]/(m*.62)) + noise(x,y*2)*.05
    img[x,y] = ramp(["a9dcc6","79c7b5","55ada3","3d938f","2d7a7c","24676c"], max(t, .5+shade*.5 if shade else 0), x, y)
    if dw[x,y] == 1 and (x,y+1) not in water: img[x,y] = hx("e4f3e2")
    if u == 1 and (x,y-1) in bank: img[x,y] = hx("1b4c52")
# vitórias-régias
def pad(cx, cy, r, flower=False):
    for y in range(-r,r+1):
        for x in range(-r*2,r*2+1):
            q = (x/(r*1.7))**2+(y/(r*.95))**2
            if q <= 1 and not (x > 0 and abs(y) < x*.28):
                img[cx+x,cy+y] = hx("7fa84a" if y < 0 and q < .6 else "64913c" if q < .7 else "4a7033")
                if (x,y+1) and (x/(r*1.7))**2+((y+1)/(r*.95))**2 > 1: img[cx+x,cy+y+1] = hx("1f5a5e")
    if flower:
        for x,y,c in ((0,-2,"ffd9e2"),(-1,-1,"f0a3b8"),(0,-1,"fff3c9"),(1,-1,"f0a3b8"),(-2,-1,"d97f9b"),(2,-1,"d97f9b"),(0,0,"d97f9b"),(-1,0,"f0a3b8"),(1,0,"f0a3b8")): img[cx+x,cy+y] = hx(c)
pad(55,74,3,True); pad(64,79,2); pad(49,80,2); pad(106,62,3); pad(113,66,2,True)
# capim, juncos e pedras, de trás para a frente
G = ["2f4420","3f5f2a","4f7a33","64913c","8fb556"]
def tuft(cx, cy, n, h, reed=False):
    for i in range(-n,n+1):
        for s in (0,1):
            if (cx+i*1,cy+s) not in water: img.setdefault((cx+i,cy+s), hx("a77b4b"))
    for k in range(n*2+3):
        a = (k/(n*2+2)-.5)*2 + R.uniform(-.15,.15); l = h*(1-.4*abs(a))*R.uniform(.75,1.1); tone = R.randint(1,3)
        for s in range(int(l)+1):
            q = s/max(l,1); x = round(cx+a*n*.6+a*q*q*h*.6); y = round(cy-s*(1-.25*abs(a)*q))
            if 0<=x<W and 0<=y<H: img[x,y] = hx(G[0] if q < .2 else G[min(4,tone+(q>.6))])
    if reed:
        for dx,l in ((-2,h+5),(1,h+8),(3,h+4)):
            for s in range(l):
                if cy-s >= 0: img[cx+dx,cy-s] = hx("64913c" if s < l-5 else "6b4229" if s > l-2 else "8a5a34")
            for s in range(l-5,l-1): img[cx+dx+1,cy-s] = hx("5a3520")
def stone(cx, cy, r):
    for y in range(-r,r+1):
        for x in range(-r-2,r+3):
            q = (x/(r+1.6))**2+(y/(r+.4))**2
            if q <= 1: img[cx+x,cy+y] = hx("5c4a38" if y == r or x == r+1 else "cdb48b" if y < 0 and x < 1 else "a08763")
    for x in range(-r,r+4): img[cx+x,cy+r+1] = hx("b88450")
items = [(24,36,4,9,1),(33,31,5,8,0),(43,28,3,6,0),(17,46,4,7,0),(60,25,4,7,0),(108,22,5,9,1),(117,27,4,7,0),(128,38,4,7,0),(134,50,4,8,1),(133,62,3,6,0),
 (24,66,4,7,0),(33,76,5,8,1),(38,86,4,7,0),(113,81,5,8,0),(122,75,4,9,1),(103,88,4,6,0),(148,66,3,5,0),(12,62,2,4,0),(78,90,3,5,0)]
for it in sorted(items, key=lambda t: t[1]): tuft(*it[:4], reed=bool(it[4]))
for s in ((135,26,2),(96,93,2),(101,95,1),(20,73,2),(88,16,2),(94,15,1)): stone(*s)
buf = bytearray(W*H*4)
for (x,y),c in img.items():
    if 0<=x<W and 0<=y<H: buf[(y*W+x)*4:(y*W+x)*4+4] = bytes(c)+b"\xff"
subprocess.run(["ffmpeg","-v","error","-y","-f","rawvideo","-pix_fmt","rgba","-s",f"{W}x{H}","-i","-",ROOT+"/oasis.png"],input=bytes(buf),check=True)
