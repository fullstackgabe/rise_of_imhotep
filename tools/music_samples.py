import json,re,os,subprocess,urllib.request,sys
import numpy as np
SR=44100
P=json.load(open('packs.json'))
def load(f,ch=1):
    a=np.frombuffer(subprocess.run(['ffmpeg','-loglevel','error','-i',f,'-ac',str(ch),'-ar',str(SR),'-f','f32le','-'],capture_output=True).stdout,dtype=np.float32).astype(float)
    return a if ch==1 else a.reshape(-1,2)
N={'C':0,'C#':1,'D':2,'D#':3,'E':4,'F':5,'F#':6,'G':7,'G#':8,'A':9,'A#':10,'B':11}
def pitch(x,guess):   # confere a afinação real perto do palpite (±14 semitons)
    i=np.argmax(np.abs(x))+4000; s=x[i:i+32768]; s=np.pad(s,(0,32768-len(s)))*np.hanning(32768); S=np.abs(np.fft.rfft(s,131072)); best=None
    for m in np.arange(guess-14,guess+14.01,.1):
        f=440*2**((m-69)/12); e=0
        for h,w in ((1,1),(2,.8),(3,.6),(4,.4)):
            k=int(round(f*h*131072/SR)); e+=w*np.sqrt(S[max(0,k-2):k+3].max()) if k<len(S)-3 else 0
        for h in (.5,1.5): k=int(round(f*h*131072/SR)); e-=.5*np.sqrt(S[max(0,k-2):k+3].max())
        if best is None or e>best[0]: best=(e,m)
    return best[1]
I={}
for k in ('flute','cello','violin','cpizz','bpizz','vpizz','harp'):
    I[k]=[];seen=set()
    for i,t,p in P[k]:
        m=re.search(r'_([A-G]#?)(\d)_',t); 
        if not m or m[0] in seen: continue
        seen.add(m[0]); f=f'smp/{i}.mp3'
        if not os.path.exists(f): open(f,'wb').write(urllib.request.urlopen(urllib.request.Request('https://cdn.freesound.org/'+p+'-hq.mp3',headers={'User-Agent':'Mozilla/5.0'}),timeout=30).read())
        x=load(f); j=np.argmax(np.abs(x)>.03*np.abs(x).max()); x=x[max(0,j-100):]; x/=np.abs(x).max()
        g=N[m[1]]+12*(int(m[2])+2); I[k].append((pitch(x,g),x))
    I[k].sort(key=lambda z:z[0]); print(k,[round(a,1) for a,_ in I[k]],flush=True)
def note(k,m,sec,att=.005,rel=.08,skip=0):
    p,x=min(I[k],key=lambda z:abs(z[0]-m)); r=2**((m-p)/12); n=int((sec+rel)*SR)
    y=np.interp(np.arange(n)*r+skip*SR,np.arange(len(x)),x,right=0)
    a=max(1,int(att*SR)); y[:a]*=np.linspace(0,1,a); b=int(rel*SR); y[-b:]*=np.linspace(1,0,b); return y
def hit(f,r=1.0,n=.5,tone=None):
    x=load(f); j=np.argmax(np.abs(x)>.05*np.abs(x).max()); x=x[j:]/np.abs(x).max(); y=np.interp(np.arange(int(n*SR))*r,np.arange(len(x)),x,right=0); y[-2000:]*=np.linspace(1,0,2000); return y
DUM=hit('smp/fdrum.mp3',.7,.8);TEK=hit('smp/doum.mp3',1.25,.25);KA=hit('smp/reb.mp3',1.5,.2)
B=.5; merc=load('smp/merc.mp3',2); merc=merc/np.sqrt((merc[7*SR:]**2).mean())*.16
merc=merc*np.interp(np.arange(len(merc))/SR,[0,6.2,7,12],[1.9,1.9,1,1])[:,None]
class T:
    def __init__(s,bars): s.L=int(bars*4*B*SR); s.d=np.zeros((s.L,2)); s.w=np.zeros((s.L,2))
    def put(s,y,beat,g,pan=0,wet=.3):
        i=(int(beat*B*SR)+np.arange(len(y)))%s.L; st=np.stack([y*(1-max(0,pan)),y*(1+min(0,pan))],1)*g
        np.add.at(s.d,i,st); np.add.at(s.w,i,st*wet)
    def raw(s,y,beat):
        y=y.copy(); f=600; y[:f]*=np.linspace(0,1,f)[:,None]; y[-f:]*=np.linspace(1,0,f)[:,None]; i=(int(beat*B*SR)+np.arange(len(y)))%s.L; s.d[i]+=y; s.w[i]+=y*.08
    def out(s,f):
        r=np.random.default_rng(3); n=int(2.4*SR); ir=r.normal(size=(n,2))*np.exp(-np.arange(n)/SR*2.6)[:,None]; ir=np.cumsum(ir-np.roll(ir,6,0),0); ir/=np.sqrt((ir**2).sum(0))
        w=np.stack([np.fft.irfft(np.fft.rfft(s.w[:,c])*np.fft.rfft(ir[:,c],s.L),s.L) for c in (0,1)],1)
        y=s.d+w; y=np.tanh(y/np.percentile(np.abs(y),99.9)*.8); y*=.75/np.abs(y).max()
        subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(SR),'-ac','2','-i','-','-b:a','160k',f],input=y.astype(np.float32).tobytes(),check=True); print(f,len(y)/SR)
CH={'G':(43,[55,59,62]),'C':(36,[55,60,63]),'F':(41,[56,60,65]),'A':(44,[56,60,63])}
def line(t,b0,seq,k,g,pan=0,orn=True,oct=0):
    b=b0;pm=None
    for m,d in seq:
        if m:
            m+=oct
            if orn and d>=1.5 and k=='flute' and pm is not None: t.put(note(k,m+1,.07,.015,.03,.12),b-.02,g*.7,pan,.45); b2=b+.12
            else: b2=b
            t.put(note(k,m,(b+d-b2)*B*.98,.03 if k=='flute' else .06,.09,.06 if k=='flute' else .1),b2,g,pan,.45)
        pm=m;b+=d
def bed(t,b0,ch,drums=1,strings=1,harp=1,bass=1):
    for i,c in enumerate(ch):
        b=b0+i*4; lo,v=CH[c]
        if bass:
            for q,m,g in ((0,lo,.34),(1.5,lo+7 if lo<42 else lo,.2),(2,lo,.28),(3,lo+7 if lo<42 else lo-5,.2)): t.put(note('bpizz',m,.8,.003,.2),b+q,g,0,.2)
        if harp:
            for q,x in enumerate((0,1,2,1,0,2,1,2)): t.put(note('harp',v[x]+(12 if q%4==2 else 0),1.2,.002,.3),b+q*.5,.15 if q%2==0 else .10,-.35,.4)
        if strings:
            for x in v: t.put(note('cello',x,4*B*.97,.15,.3,.1),b,.055*strings,.3,.5)
        if drums:
            for q,h,g in ((0,DUM,.42),(.5,TEK,.16),(1.5,TEK,.2),(2,DUM,.32),(3,TEK,.22),(3.5,KA,.08),(1,KA,.06),(2.5,KA,.06)): t.put(h,b+q,g*drums,.15 if h is not DUM else 0,.25)
A=[(74,1.5),(75,.5),(74,.5),(72,.5),(71,1), (72,1),(74,.5),(72,.25),(71,.25),(68,1),(67,1), (68,.5),(71,.5),(72,1),(74,1.5),(75,.5), (74,3),(0,1),
   (77,1.5),(75,.5),(74,.5),(75,.5),(77,1), (79,1),(77,.5),(75,.5),(74,1),(72,1), (71,.5),(72,.5),(74,.5),(72,.5),(71,1),(68,1), (67,3),(0,1)]
A2=A[:18]+[(79,1.5),(80,.5),(79,.5),(77,.5),(75,1), (77,1),(75,.5),(74,.5),(75,1),(72,1), (74,.5),(75,.5),(74,.5),(72,.5),(71,.5),(72,.5),(71,.5),(68,.5), (67,3),(0,1)]
Ac=list('GFCGFCFG')
BB=[(79,2),(80,1),(79,1),(77,1.5),(75,.5),(74,2),(75,1),(77,1),(79,2),(77,1),(75,1),(74,2),(72,1.5),(74,.5),(75,2),(74,1),(72,1),(71,2),(68,1),(71,1),(72,1),(74,1),(74,3),(0,1)]
Bc=list('CGCGAGFG')
ans=[(0,6),(86,.5),(87,.5),(86,.5),(83,.5),(0,6),(83,.5),(84,.5),(86,1),(0,6),(83,.5),(84,.5),(83,.5),(80,.5),(0,5),(79,.5),(80,.5),(83,.5),(84,.5),(86,1)]
def secA(t,b,s,**k): bed(t,b,Ac,**k); line(t,b,s,'flute',.30,.1,oct=12)
def secB(t,b): bed(t,b,Bc); line(t,b,BB,'violin',.17,-.15,orn=False); line(t,b,ans,'flute',.2,.2)
# 1) versão longa da Mysterious Merchant: trechos originais (CC0) + partes novas
t=T(40); bed(t,0,list('GG'),drums=0,strings=.6,bass=0); bed(t,8,list('GG'),drums=.7,strings=.8)
t.raw(merc,16); secA(t,40,A); t.raw(merc,72); secB(t,96); t.raw(merc,128); bed(t,152,list('GG'),drums=.5,strings=.6); t.out('pg/a/musica_longa.mp3')
# 2) nova, no mesmo clima
t=T(40); bed(t,0,list('GGGG'),drums=.6,strings=.7); secA(t,16,A,drums=.8); secA(t,48,A2); secB(t,80); secA(t,112,A2); bed(t,144,list('GFGG'),drums=.6,strings=.7); line(t,144,[(67,4),(68,2),(71,2),(67,6)],'flute',.2,oct=12); t.out('pg/a/musica_nova.mp3')
