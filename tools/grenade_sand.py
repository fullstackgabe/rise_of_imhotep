"""Granada meio enterrada: grenade.png (guardada em .backup_sem_uso_2026-12-16, fora do git) tombada e cortada na linha da areia (grenade_buried.png) + montinho
e sombra (grenade_sand.png), separados para o brilho pegar só no metal. Uso: python3 tools/grenade_sand.py"""
import math, os, subprocess
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "props", "")
raw = subprocess.run(["ffmpeg","-v","error","-i",P+"../.backup_sem_uso_2026-12-16/grenade.png","-f","rawvideo","-pix_fmt","rgba","-"],capture_output=True).stdout
N = 44; a = math.radians(32); LINE = 30
hx = lambda s: bytes(int(s[i:i+2],16) for i in (0,2,4))+b"\xff"
g = bytearray(N*N*4); s = bytearray(N*N*4)
def put(b,x,y,c):
    if 0<=x<N and 0<=y<N: b[(y*N+x)*4:(y*N+x)*4+4] = c
edge = lambda x: LINE + round(1.3*math.sin(x*.7)+.8*math.sin(x*1.9+1))
for y in range(N):
    for x in range(N):
        dx, dy = x-21, y-22
        u, v = round(16+dx*math.cos(a)+dy*math.sin(a)), round(16-dx*math.sin(a)+dy*math.cos(a))
        if 0<=u<32 and 0<=v<32 and raw[(v*32+u)*4+3] > 128 and y <= edge(x): put(g,x,y,raw[(v*32+u)*4:(v*32+u)*4+4])
for y in range(N):
    for x in range(N):
        # sombra comprida para a direita, como a das pirâmides
        if ((x-27)/14)**2+((y-LINE-1)/3.6)**2 <= 1: put(s,x,y,hx("b88450"))
        # monte de areia na frente
        q = ((x-18)/15)**2+((y-LINE-2)/5.2)**2
        if q <= 1 and y >= edge(x):
            t = (y-edge(x))/6 + (x-18)/40
            put(s,x,y,hx("f3cd8e" if t < .18 else "ebbf80" if t < .5 else "d6a466" if q < .85 else "c8955a"))
for x,y in ((3,34),(5,36),(33,37),(37,35),(29,38),(9,38)): put(s,x,y,hx("c8955a")); put(s,x,y-1,hx("f3cd8e"))
for n,b in (("grenade_buried",g),("grenade_sand",s)):
    subprocess.run(["ffmpeg","-v","error","-y","-f","rawvideo","-pix_fmt","rgba","-s",f"{N}x{N}","-i","-",P+n+".png"],input=bytes(b),check=True)
