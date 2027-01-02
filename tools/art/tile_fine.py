# 섬 땅 타일(한 칸 4px, 16×16)을 2px 칸(32×32)으로 곱게 만든다(2027-01-02 사용자 결정 "맵 전체를 좀만 덜 픽셀스럽게").
# 그림 모양·색은 그대로 두고 계단진 모서리만 둥글게 한다(Scale2x). 원본(16칸)은 ArtConcepts/2027-01-02_맵픽셀줄이기/원본타일-16칸/
# 쓰는 법: python tools/art/tile_fine.py   (저장소 루트에서)
import glob, os
import numpy as np
from PIL import Image
SRC, OUT, T = "ArtConcepts/2027-01-02_맵픽셀줄이기/원본타일-16칸/", "PaljakiwiLove/assets/art/tiles/", 16
def near(a, b): return np.abs(a.astype(int) - b.astype(int)).sum(-1) < 26      # 거의 같은 색은 같다고 본다(흙의 미세한 얼룩)
def scale2x(t):
    p = np.pad(t, ((1, 1), (1, 1), (0, 0)), mode="edge")
    e, b, d, f, h = p[1:-1, 1:-1], p[:-2, 1:-1], p[1:-1, :-2], p[1:-1, 2:], p[2:, 1:-1]
    ok = ~near(b, h) & ~near(d, f)
    out = np.repeat(np.repeat(t, 2, 0), 2, 1)
    for (y, x), (u, v) in {(0, 0): (d, b), (0, 1): (b, f), (1, 0): (d, h), (1, 1): (h, f)}.items():
        out[y::2, x::2] = np.where((ok & near(u, v))[..., None], u, e)
    return out
if __name__ == "__main__":
    for f in sorted(glob.glob(SRC + "*.png")):
        a = np.asarray(Image.open(f).convert("RGB"))
        out = np.zeros((a.shape[0] * 2, a.shape[1] * 2, 3), np.uint8)
        for y in range(0, a.shape[0], T):
            for x in range(0, a.shape[1], T): out[y*2:y*2+T*2, x*2:x*2+T*2] = scale2x(a[y:y+T, x:x+T])
        Image.fromarray(out).save(OUT + os.path.basename(f), optimize=True); print(os.path.basename(f), out.shape)
