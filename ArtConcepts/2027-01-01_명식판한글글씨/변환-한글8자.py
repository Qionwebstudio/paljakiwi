# 검은 바탕 흰 글자 합본(4×2칸) → 게임 글자 그림(256×256, 투명 배경, 글자 높이 203). 저장소 루트에서 실행. numpy·Pillow만 쓴다
#   1) 신·인·진: ㄴ 받침을 위쪽 빈자리로 올려(UP px) 글자를 키운다  2) 획 굵기를 안 바꾼 글자들과 맞춘다(THICK, 가장자리를 고르게 넓힘)
from PIL import Image, ImageDraw, ImageFilter
import numpy as np, os, shutil, math
A="ArtConcepts/2027-01-01_명식판한글글씨/"; D="PaljakiwiLove/assets/art/ui/myeongsik-hangul/"
#        글자  파일                       ㄴ 올리기  획 굵기
CELLS=[("갑",["stem-00"],0,21.5),("병",["stem-02"],0,20.5),("정",["stem-03"],0,21),("경",["stem-06"],0,20.5),
       ("신",["stem-07","branch-08"],36,22.5),("인",["branch-02"],38,22.5),("진",["branch-04"],32,22),("술",["branch-10"],0,19)]
H,SIG=203,5
def label(m):                                      # 붙은 덩어리마다 번호
    im=Image.fromarray((m*255).astype("uint8")).convert("I"); n=0
    while True:
        a=np.array(im); ys,xs=np.where(a==255)
        if not len(ys): break
        n+=1; ImageDraw.floodfill(im,(int(xs[0]),int(ys[0])),1000+n)
    a=np.array(im); return np.where(a>1000,a-1000,0),n
def near(p,q):                                     # 두 그림 사이 가장 가까운 거리
    a,b=np.argwhere(p)[::7].astype(float),np.argwhere(q)[::7].astype(float); return min(np.sqrt(((b-v)**2).sum(1)).min() for v in a)
def thick(m):                                      # 획 굵기 어림: 2 × 면적 ÷ 둘레
    per=(m[1:]!=m[:-1]).sum()+(m[:,1:]!=m[:,:-1]).sum(); return 2*m.sum()/(per*.79)
def fit(m):                                        # 두 배 크기 참/거짓 그림 → 높이 203으로 줄인 256 캔버스 투명도
    ys,xs=np.where(m); c=Image.fromarray((m*255).astype("uint8")).crop((xs.min()-8,ys.min()-8,xs.max()+9,ys.max()+9)); k=H/(ys.max()-ys.min()+1)
    c=c.resize((round(c.width*k),round(c.height*k)),Image.LANCZOS); o=Image.new("L",(256,256),0); o.paste(c,((256-c.width)//2,(256-c.height)//2)); return o
src=Image.open(A+"원본-한글8자.png").convert("L"); W,HH=src.width//4,src.height//2
for i,(ch,names,up,want) in enumerate(CELLS):
    a=np.array(src.crop((i%4*W,i//4*HH,(i%4+1)*W,(i//4+1)*HH)))>128
    ys,xs=np.where(a); assert xs.min()>8 and xs.max()<W-8 and ys.min()>8 and ys.max()<HH-8,(ch,"칸을 넘음")
    if up:
        lab,n=label(a); low=max(range(1,n+1),key=lambda k:np.where(lab==k)[0].max()); part=lab==low
        rest=a&~part; moved=np.zeros_like(a); moved[:-up]=part[up:]
        gap=near(moved,rest); print(ch,"덩어리",n,"받침과 가장 가까운 틈",round(gap,1)); assert gap>=22; a=rest|moved
    soft=np.array(Image.fromarray((a*255).astype("uint8")).resize((W*2,HH*2),Image.BICUBIC).filter(ImageFilter.GaussianBlur(SIG))).astype(float)/255; lo,hi=0,12       # 가장자리를 d만큼 넓힌 뒤 굵기가 want가 되는 d를 찾는다
    for _ in range(14):
        d=(lo+hi)/2; t=thick(np.array(fit(soft>.5*math.erfc(d/SIG/2**.5)))>128); lo,hi=(d,hi) if t<want else (lo,d)
    m=fit(soft>.5*math.erfc(d/SIG/2**.5)); g=Image.new("RGBA",(256,256),(240,240,240,0)); g.putalpha(m)
    for n in names:
        old=A+"이전-"+n+".png"
        if not os.path.exists(old): shutil.copy(D+n+".png",old)
        g.save(D+n+".png",optimize=True)
    b=(np.array(m)>128); ys,xs=np.where(b); print(ch,names,"폭",xs.max()-xs.min()+1,"높이",ys.max()-ys.min()+1,"획",round(thick(b),1),"덩어리",label(b)[1])
