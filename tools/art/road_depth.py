# 섬 땅 타일(128×80, 16×16칸)의 바닥↔길 경계 16칸(2~3줄)에 입체감을 입힌다: 길이 땅보다 살짝 낮게(2027-01-01 사용자 요청)
#   코덱스가 그린 가장자리 모양과 무늬는 그대로 두고 밝기만 바꾼다. 빛은 왼쪽 위에서 온다
#   위쪽 가장자리 아래: 흙벽 3칸 + 그늘 2칸 / 왼쪽 가장자리 옆: 벽 1칸 + 그늘 1칸 / 땅의 끝: 밝은 줄 1칸
# 사용: python tools/art/road_depth.py <원본.png> <결과.png>
import sys
from PIL import Image
import numpy as np
T=16
def shade(a):
    a=a.astype(float); out=a.copy()
    land,road=a[:T,:T].mean((0,1)),a[:T,4*T:5*T].mean((0,1))
    for n in range(1,15):
        x0,y0=n%8*T,(1+n//8)*T
        t=a[y0:y0+T,x0:x0+T]
        near=lambda c:((t-c)**2).sum(2)
        r=near(road)<near(land)                                   # 길인 칸
        line=(t.mean(2)<min(land.mean(),road.mean())*.9)           # 코덱스가 그린 짙은 테두리도 길 쪽(벽)으로 본다
        r|=line&(np.pad(r,1)[2:,1:-1]|np.pad(r,1)[:-2,1:-1]|np.pad(r,1)[1:-1,2:]|np.pad(r,1)[1:-1,:-2])
        corner=lambda k:n>>k&1                                    # 왼위 1 · 오위 2 · 오아래 4 · 왼아래 8
        big=np.pad(r,8,mode="edge")                              # 칸 밖은 가장자리 그대로 이어진다고 본다
        o=out[y0:y0+T,x0:x0+T]
        for y in range(T):
            for x in range(T):
                Y,X=y+8,x+8
                if r[y,x]:
                    up=next((k for k in range(1,6) if not big[Y-k,X]),9); left=next((k for k in range(1,3) if not big[Y,X-k]),9)
                    if up<9 and big[Y-up,X-2] and big[Y-up-1,X-2]: up=9          # 세로 가장자리의 한 칸짜리 턱에는 벽을 안 세운다(점선처럼 튄다)
                    if left<9 and big[Y-2,X-left] and big[Y-2,X-left-1]: left=9   # 가로 가장자리의 턱도
                    c=t[y,x] if not line[y,x] else road*.97
                    if up==1: c=land*.62
                    elif up==2: c=road*.46
                    elif up==3: c=road*.58
                    elif left==1: c=road*.5
                    elif up<=5: c=c*.8
                    elif left==2: c=c*.84
                    o[y,x]=c
                elif big[Y-1,X]: o[y,x]=land*1.2                  # 길 아래쪽 땅 끝
                elif big[Y,X-1]: o[y,x]=land*1.16                 # 길 오른쪽 땅 끝
                elif big[Y+1,X] or big[Y,X+1]: o[y,x]=land*1.1    # 길 위쪽·왼쪽 땅 끝
                else: o[y,x]=t[y,x]
    return np.clip(out,0,255).astype("uint8")
if __name__=="__main__":
    im=Image.open(sys.argv[1]).convert("RGB"); Image.fromarray(shade(np.array(im))).save(sys.argv[2],optimize=True)
