"""Botões do título em pixel art: placa lisa com um fio de ouro (a versão com ankh e frisos o usuário achou exagerada).
Uso: python3 tools/menu_button.py -> backgrounds/button_{normal,hover,pressed}.png (100x22, mostrados a 3x)"""
import os, subprocess
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "backgrounds", "")
W, H = 100, 22
hx = lambda s: bytes(int(s[i:i+2],16) for i in (0,2,4))+b"\xff"
def make(name, gold, fill, low):
    b = bytearray(W*H*4)
    for y in range(H):
        for x in range(W):
            d, c = min(x,y,W-1-x,H-1-y), min(x,W-1-x)+min(y,H-1-y)
            if c < 2: continue
            col = "24120a" if d == 0 or c == 2 else gold if d == 1 or c == 3 else low if y >= H-4 else fill
            b[(y*W+x)*4:(y*W+x)*4+4] = hx(col)
    subprocess.run(["ffmpeg","-v","error","-y","-f","rawvideo","-pix_fmt","rgba","-s",f"{W}x{H}","-i","-","-vf","scale=iw*3:ih*3:flags=neighbor",P+f"button_{name}.png"],input=bytes(b),check=True)
make("normal",  "c8963a", "4a2c1b", "3d2315")
make("hover",   "f6dc8a", "6b4228", "59361f")
make("pressed", "c8963a", "3d2315", "3d2315")
