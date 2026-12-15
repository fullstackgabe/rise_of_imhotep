"""Botões do título em pixel art: placa de pedra com moldura de ouro e um ankh em cada ponta.
Uso: python3 tools/menu_button.py -> backgrounds/button_{normal,hover,pressed}.png (100x22, mostrados a 3x)"""
import os, random, subprocess
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "backgrounds", "")
W, H = 100, 22
hx = lambda s: bytes(int(s[i:i+2],16) for i in (0,2,4))+b"\xff"
ANKH = [" ### ","#   #","#   #"," # # ","#####","  #  ","  #  ","  #  "]
def make(name, gold, stone, text, flip=False):
    b = bytearray(W*H*4); R = random.Random(5)
    def put(x,y,c): b[(y*W+x)*4:(y*W+x)*4+4] = hx(c)
    cut = lambda x,y: min(x,W-1-x)+min(y,H-1-y)
    for y in range(H):
        for x in range(W):
            d, c = min(x,y,W-1-x,H-1-y), cut(x,y)
            if c < 3: continue
            lit = (y < H/2) != flip
            if d == 0 or c == 3: put(x,y,"24120a")
            elif d == 1 or c == 4: put(x,y,gold[0] if (y <= 2) != flip and y < H/2 or (flip and y > H-4) else gold[1] if lit else gold[2])
            elif d == 2 or c == 5: put(x,y,gold[2])
            elif d == 3: put(x,y,"1a0d07")
            else:
                put(x,y,stone[0] if y == 4 else stone[2] if y >= H-6 or R.random() < .07 else stone[1])
    for i in range(8, W-8, 6):          # frisos na moldura
        put(i,1,gold[2]); put(i,H-2,"5a380c")
    for ox in (7, W-12):
        for y,row in enumerate(ANKH):
            for x,c in enumerate(row):
                if c == "#":
                    put(ox+x,8+y,"1a0d07"); put(ox+x,7+y,gold[0] if y < 3 else gold[1])
    subprocess.run(["ffmpeg","-v","error","-y","-f","rawvideo","-pix_fmt","rgba","-s",f"{W}x{H}","-i","-","-vf","scale=iw*3:ih*3:flags=neighbor",P+f"button_{name}.png"],input=bytes(b),check=True)
make("normal",  ["f6dc8a","d9a636","96661a"], ["6a432a","4e2f1c","432717"], "")
make("hover",   ["fff3c0","f2c650","b98428"], ["8f5d38","6f4527","623b20"], "")
make("pressed", ["d9a636","b98428","7a5214"], ["382012","432717","4e2f1c"], "", True)
