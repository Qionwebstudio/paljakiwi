# Codex 금방패 원본 → 한 칸 1px, 다섯 색(먹·밝은 금·기본 금·어두운 금·능선)으로. 면 가운데 투명도가 깨진 얼룩은 칸의 대표색으로 정리
from PIL import Image
import numpy as np, sys
D="ArtConcepts/2026-12-31_금방패아이콘/"
i=np.array(Image.open(D+"원본-금방패.png").convert("RGBA")).astype(float)
m=i[...,3]>100
PAL={"k":(13,10,16),"h":(255,230,115),"g":(231,196,74),"d":(190,154,44),"r":(255,244,140)}
names=list(PAL); P=np.array([PAL[n] for n in names],float)
x0,x1,y0,y1=132,1129,79,1202
nx=int(sys.argv[1]); ny=int(sys.argv[2])
# 속이 빈 곳(깨진 투명도)도 방패 안이면 채운다: 가로줄마다 첫 불투명 ~ 마지막 불투명
out=np.zeros((ny+4,nx+4,4),np.uint8); rows=[]
for r in range(ny):
    line=""
    for c in range(nx):
        xa=x0+(x1-x0)*(c+.25)/nx; xb=x0+(x1-x0)*(c+.75)/nx; ya=y0+(y1-y0)*(r+.25)/ny; yb=y0+(y1-y0)*(r+.75)/ny
        s=i[int(ya):int(yb)+1,int(xa):int(xb)+1].reshape(-1,4); a=m[int(ya):int(yb)+1,int(xa):int(xb)+1].mean()
        col=np.median(s[:,:3],0); k=names[int(((P-col)**2).sum(1).argmin())]
        line+="." if a<.5 and col.sum()<60 else k
    rows.append(line)
print("\n".join(rows))
for r in range(4,12): rows[r]="".join("g" if 4<=c<=16 and ch=="d" else ch for c,ch in enumerate(rows[r]))
del rows[8]                                   # 23줄 → 22줄(다른 능력치 아이콘과 같은 높이)
rows=[l[:nx//2+1]+l[:nx//2][::-1] for l in rows]   # 좌우 대칭
print(); print("\n".join(rows))
PAL["k"]=(0,0,0)
im=Image.new("RGBA",(nx+4,len(rows)+4))
for y,l in enumerate(rows):
    for x,ch in enumerate(l):
        if ch!=".": im.putpixel((x+2,y+2),PAL[ch]+(255,))
im.save(D+"변환-금방패-22칸.png")
old=[Image.open(f"PaljakiwiLove/assets/art/icons/stat-{n}.png").convert("RGBA") for n in("wood","fire","earth","metal","water")]
o=Image.new("RGBA",(170,64),(60,60,70,255)); x=4
for k in old: o.alpha_composite(k,(x,3)); x+=k.width+6
x=4
for n,k in enumerate(old):
    k=im if n==3 else k; o.alpha_composite(k,(x,34)); x+=k.width+6
o.resize((1020,384),0).save(sys.argv[3])
