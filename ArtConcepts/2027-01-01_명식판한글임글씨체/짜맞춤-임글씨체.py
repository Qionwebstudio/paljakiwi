# 명식판 한글 갑·병·정·경·신·인·진·술을 "임"과 같은 글씨체로 짜 맞춘다(2027-01-01 사용자 요청). 저장소 루트에서 실행. numpy·Pillow만 쓴다
#   같은 글씨체의 원래 글자들에서 자모를 떼어, 임의 ㅇ·ㅣ·ㅁ 자리(폭 46~209, 높이 26~230, 받침 71~204)에 맞춰 놓고 획 굵기를 임에 맞춘다
#   좌표는 모두 256 캔버스 기준, 안에서는 4배로 계산
from PIL import Image, ImageDraw, ImageFilter
import numpy as np, math
D="PaljakiwiLove/assets/art/ui/myeongsik-hangul/"; A="ArtConcepts/2027-01-01_명식판한글글씨/"
Z=4
SRC={"임":D+"stem-08.png","양":D+"yang.png","음":D+"yin.png","계":D+"stem-09.png","자":D+"branch-00.png","기":D+"stem-05.png","사":D+"branch-05.png","축":D+"branch-01.png","을":D+"stem-01.png","해":D+"branch-11.png",
"갑":A+"이전-stem-00.png","병":A+"이전-stem-02.png","정":A+"이전-stem-03.png","경":A+"이전-stem-06.png","신":A+"이전-stem-07.png","인":A+"이전-branch-02.png","진":A+"이전-branch-04.png","술":A+"이전-branch-10.png"}
def load(ch):
    a=Image.open(SRC[ch]).convert("RGBA").getchannel("A"); return np.array(a.resize((256*Z,256*Z),Image.BICUBIC))>128
def labels(m):
    im=Image.fromarray((m*255).astype("uint8")).convert("I"); out=[]; a=np.array(im); n=0
    while True:
        ys,xs=np.where(a==255)
        if not len(ys): break
        n+=1; ImageDraw.floodfill(im,(int(xs[0]),int(ys[0])),1000+n); a=np.array(im)
    for k in range(1,n+1):
        p=a==1000+k
        if p.sum()>300: out.append(p)
    return out
def box(m): ys,xs=np.where(m); return (xs.min()/Z,ys.min()/Z,(xs.max()+1)/Z,(ys.max()+1)/Z)
def thick(m):
    per=(m[1:]!=m[:-1]).sum()+(m[:,1:]!=m[:,:-1]).sum(); return 2*m.sum()/(per*.79)/Z
SIG=3*Z
def part(ch,i): return labels(load(ch))[i]
def crop(m): ys,xs=np.where(m); return m[ys.min():ys.max()+1,xs.min():xs.max()+1]
def scaled(m,w,h):
    im=Image.fromarray((m*255).astype("uint8")).resize((round(w*Z),round(h*Z)),Image.BICUBIC); return np.array(im)>128
def grow(m,d):                                      # 가장자리를 d(256 기준)만큼 고르게 넓힘(음수 = 줄임)
    p=6*Z; q=np.pad(m,p); s=np.array(Image.fromarray((q*255).astype("uint8")).filter(ImageFilter.GaussianBlur(SIG))).astype(float)/255
    return s>.5*math.erfc(d*Z/SIG/2**.5)
def fit(m,b,t):                                     # 자모 m을 상자 b=(x0,y0,x1,y1)에, 획 굵기 t로
    w,h=b[2]-b[0],b[3]-b[1]; m=crop(m); lo,hi=-5,5
    for _ in range(12):
        d=(lo+hi)/2; g=scaled(crop(grow(scaled(m,w,h),d)),w,h); v=thick(np.pad(g,4))
        if v<t: lo=d
        else: hi=d
    out=np.zeros((256*Z,256*Z),bool); x,y=round(b[0]*Z),round(b[1]*Z); out[y:y+g.shape[0],x:x+g.shape[1]]=g; return out
I,O=part("임",0),part("임",1)
N=part("신",2)
def tick(ch,i,x0,y0,y1):                            # 세로획 오른쪽 곁줄기만
    m=part(ch,i).copy(); m[:,:int(x0*Z)]=0; m[:int(y0*Z)]=0; m[int(y1*Z):]=0; return m
STEM=(156,26,209,148); LONG=(156,26,209,170)
UNDER=(92,148,196,230)                              # 받침 ㅇ: 임의 ㅁ처럼 가운데보다 오른쪽
NIEUN=(68,154,211,230)
G={
"인":[(O,(46,44,146,142),24),(I,LONG,25.6),(N,NIEUN,25)],
"신":[(part("신",1),(40,48,150,146),21.5),(I,LONG,25.6),(N,NIEUN,25)],
"진":[(part("진",1),(38,48,150,146),21.5),(I,LONG,25.6),(N,NIEUN,25)],
"정":[(part("정",1),(42,50,150,141),21),(part("정",0),(143,26,209,150),24),(O,UNDER,23.5)],
"경":[(part("경",1),(42,50,150,150),22),(part("경",0),(140,26,209,150),23.5),(O,UNDER,23.5)],
"병":[(part("병",1),(42,48,137,140),22.5),(part("경",0),(140,26,209,150),23.5),(O,UNDER,23.5)],
"갑":[(part("갑",1),(33,52,138,148),21.5),(I,(131,26,182,148),25.4),(tick("자",0,192,100,150),(172,76,223,104),0),(part("병",1),(72,151,182,230),23)],
"술":[(part("술",0),(54,26,196,104),20.5),(part("술",1),(32,103,224,148),21.5),(part("을",2),(66,150,202,230),21)],
}
def make(ch):
    c=np.zeros((256*Z,256*Z),bool)
    for m,b,t in G[ch]:
        if t: p=fit(m,b,t)
        else:
            g=scaled(crop(m),b[2]-b[0],b[3]-b[1]); p=np.zeros_like(c); p[b[1]*Z:b[1]*Z+g.shape[0],b[0]*Z:b[0]*Z+g.shape[1]]=g
        c|=p
    return c
def image(c):
    a=Image.fromarray((c*255).astype("uint8")).filter(ImageFilter.GaussianBlur(Z*.5)).resize((256,256),Image.BOX)
    o=Image.new("RGBA",(256,256),(240,240,240,0)); o.putalpha(a); return o
FILES={'갑': ['stem-00'], '병': ['stem-02'], '정': ['stem-03'], '경': ['stem-06'], '신': ['stem-07', 'branch-08'], '인': ['branch-02'], '진': ['branch-04'], '술': ['branch-10']}
for ch,names in FILES.items():
    m=make(ch); im=image(m); assert len(labels(m))==3,(ch,"자모가 붙었거나 떨어짐")
    for n in names: im.save(D+n+".png",optimize=True)
    print(ch,names,[round(v) for v in box(m)],"굵기",round(thick(m),1))
