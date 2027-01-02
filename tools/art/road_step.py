# 계단길 경계 타일(2027-01-02 사용자 요청 "길이 계단식으로 올라가거나 내려가는 느낌"): 칸에 딱 맞는 반듯한 가장자리 + 모서리만 살짝 둥글게 + 풀잎이 길 쪽으로 세 칸까지 들쭉날쭉.
#   경계는 늘 칸(32×32)의 한가운데(16)를 지난다. 살짝 파인 입체감은 그대로: 위쪽 가장자리 아래 흙벽 3칸 + 그늘 2칸, 왼쪽 가장자리 옆 벽 1칸 + 그늘 1칸. 풀 끝은 짙은 테두리 1칸 + 밝은 풀 1칸
#   1) assets/art/tiles/<섬>.png 의 2~3줄(바닥↔길 16칸)을 1줄의 민바닥·민길 무늬로 다시 그린다. 다른 줄은 그대로
#   2) assets/art/ground/road-edge.png (256×64): 배꽃 마을용. 흙 무늬는 화면이 dirt.png에서 입히므로 여기에는 표시만 둔다
#      알파 0 = 풀밭(안 그림) · 128 = 흙, 밝기 R/200배 · 255 = 그 색 그대로(풀 가장자리·흙벽)
#   칸 번호 n = 길인 모서리: 왼쪽 위 1 + 오른쪽 위 2 + 오른쪽 아래 4 + 왼쪽 아래 8
# 사용(저장소 루트에서): python tools/art/road_step.py
import numpy as np
from PIL import Image
T,R=32,8
ART="PaljakiwiLove/assets/art/"
# 가장자리의 풀잎(32칸 되풀이): 풀이 길 쪽으로 나온 칸 수. 위 = 길 위쪽 풀이 아래로 늘어짐, 아래 = 길 아래쪽 풀이 위로 솟음, 왼·오 = 길 옆의 풀
UP=[1,1,2,2,1,0,0,1,1,1,3,3,2,1,1,0,0,0,1,2,2,1,1,1,0,1,2,3,2,1,0,1]
DOWN=[0,1,2,2,1,1,0,0,0,1,1,2,3,2,1,0,0,1,1,0,0,1,2,3,3,1,0,0,0,1,1,0]
LEFT=[1,1,0,0,0,1,2,2,1,0,0,0,0,1,1,1,2,1,0,0,0,1,1,0,0,0,1,2,2,1,0,0]
RIGHT=[0,0,1,2,2,1,0,0,0,1,1,0,0,0,1,2,1,0,0,1,1,1,0,0,0,1,2,2,1,1,0,0]
def mask(n,ew=True,ns=True):                              # True = 길. ew: 세로 가장자리도 흔드나, ns: 가로 가장자리도 흔드나
    bit=lambda k:bool(n>>k&1)
    q={(0,0):bit(0),(1,0):bit(1),(1,1):bit(2),(0,1):bit(3)}
    roads=sum(q.values())
    m=np.zeros((T,T),bool)
    for y in range(T):
        for x in range(T):
            a,b=int(x>=16),int(y>=16)
            fx=0 if not ns or q[a,0]==q[a,1] else (-DOWN[x] if q[a,0] else UP[x])
            fy=0 if not ew or q[0,b]==q[1,b] else (-RIGHT[y] if q[0,b] else LEFT[y])
            u,v=x-16-fy,y-16-fx
            a,b=int(u>=0),int(v>=0)
            k=q[a,b]
            lone=all(q[s]!=k for s in ((1-a,b),(a,1-b))) if roads!=2 or q[0,0]==q[1,1] else False      # 홀로 튀어나온 모서리만 둥글린다
            if lone:
                du=u+.5 if a else -u-.5; dv=v+.5 if b else -v-.5
                if du<R and dv<R and (R-du)**2+(R-dv)**2>R*R: k=not k
            m[y,x]=k
    return m
def kinds(n):                                             # 칸마다: 종류 글자와 밝기. g 풀 · G 풀 끝 · W 흙벽 · d 흙(밝기)
    m=mask(n); pad=lambda a:np.pad(a,8,mode="edge"); big,bx,by=pad(m),pad(mask(n,ew=False)),pad(mask(n,ns=False))      # bx: 가로 가장자리만 흔든 것(흙벽 높이를 잴 때)
    out=[[None]*T for _ in range(T)]
    for y in range(T):
        for x in range(T):
            Y,X=y+8,x+8
            if m[y,x]:
                up=next((k for k in range(1,7) if not big[Y-k,X]),9)
                if up<7 and bx[Y-up,X]: up=9               # 세로 가장자리의 한두 칸 턱에는 흙벽을 안 세운다(점선처럼 튄다)
                left=next((k for k in range(1,4) if not big[Y,X-k]),9)
                if left<4 and by[Y,X-left]: left=9
                if up==1: out[y][x]=("W",.44)
                elif up==2: out[y][x]=("W",.54)
                elif up==3: out[y][x]=("W",.66)
                elif left==1: out[y][x]=("W",.56)
                elif up<=5: out[y][x]=("d",.82)
                elif left==2: out[y][x]=("d",.86)
                else: out[y][x]=("d",1)
            else:
                d=1 if big[Y-1,X] or big[Y+1,X] or big[Y,X-1] or big[Y,X+1] else 2 if big[Y-2:Y+3,X].any() or big[Y,X-2:X+3].any() or big[Y-1:Y+2,X-1:X+2].any() else 3 if big[Y-3:Y+4,X].any() or big[Y,X-3:X+4].any() else 4
                below=big[Y+1:Y+4,X].any()                 # 길 위쪽 풀: 밝은 끝 다음에 흙벽이 온다. 나머지 둘레는 짙은 테두리 한 칸 + 밝은 풀 한 칸
                out[y][x]=("G",.7) if d==1 else ("G",1.16 if not below else 1.1) if d==2 else ("G",1.05) if d==3 else ("g",1)
    return out
K=[kinds(n) for n in range(16)]
def island(name):
    p=f"{ART}tiles/{name}.png"; a=np.array(Image.open(p).convert("RGB")).astype(float)
    land,road=a[:T,:T].copy(),a[:T,4*T:5*T].copy(); lm,rm=land.mean((0,1)),road.mean((0,1))
    for n in range(1,15):
        x0,y0=n%8*T,(1+n//8)*T
        for y in range(T):
            for x in range(T):
                k,v=K[n][y][x]
                a[y0+y,x0+x]=land[y,x] if k=="g" else lm*v if k=="G" else rm*v if k=="W" else road[y,x]*v
    Image.fromarray(np.clip(a,0,255).round().astype("uint8")).save(p,optimize=True)
def town():
    g=np.array(Image.open(ART+"ground/grass.png").convert("RGB")).reshape(-1,3).mean(0); d=np.array(Image.open(ART+"ground/dirt.png").convert("RGB")).reshape(-1,3).mean(0)
    o=np.zeros((2*T,8*T,4),"uint8")
    for n in range(1,16):
        for y in range(T):
            for x in range(T):
                k,v=K[n][y][x]
                if k=="g": continue
                c=(200*v,)*3+(128,) if k=="d" else tuple(np.clip((g if k=="G" else d)*v,0,255))+(255,)
                o[n//8*T+y,n%8*T+x]=[round(float(q)) for q in c]
    Image.fromarray(o).save(ART+"ground/road-edge.png",optimize=True)
for n in ("wood","fire","earth","metal","water","town"): island(n)
town()
