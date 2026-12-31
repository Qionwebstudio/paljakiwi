# 한글 글자 그림의 투명한 칸이 검정(0,0,0)이면 게임이 작게 줄여 그릴 때(밉맵) 획 가장자리가 까맣게 깎여 울퉁불퉁해 보인다.
# 보이는 모양(투명도)은 그대로 두고, 반투명·투명 칸의 숨은 색만 글자 색으로 채운다. 저장소 루트에서 실행
from PIL import Image
import numpy as np, glob
for p in sorted(glob.glob("PaljakiwiLove/assets/art/ui/myeongsik-hangul/*.png")):
    a=np.array(Image.open(p).convert("RGBA")); al=a[...,3].copy()
    if (a[al==0][:,:3]>200).all(): continue
    c=a[al>250][:,:3].mean(0).round().astype("uint8"); a[al<250,:3]=c; assert (a[...,3]==al).all()
    Image.fromarray(a).save(p,optimize=True); print(p[-13:],c)
