# 1px 그림(배꽃 마을·땅·바위)을 한 칸 = 화면 2px 픽셀 그림으로 줄인다(2027-01-01 사용자 결정: 4px과 1px의 중간).
# 2×2칸 평균(알파 곱) → 살짝 또렷하게 → 색 수 줄이기(점묘 없음) → 알파는 있음/없음 둘로. 원본은 ArtConcepts/2027-01-01_중간픽셀/원본-1px.
# 쓰는 법: python tools/art/mid_pixel.py   (저장소 루트에서)
import glob, os
import numpy as np
from PIL import Image, ImageFilter
SRC, OUT = "ArtConcepts/2027-01-01_중간픽셀/원본-1px/", "PaljakiwiLove/assets/art/"
COLORS = {"town": 40, "rocks": 32, "ground": 20}
def half(im, tile):
    w, h = im.size
    if not tile:                                     # 홀수 크기: 가로 가운데·발끝 아래를 지키며 짝수로
        W, H = w + w % 2, h + h % 2
        c = Image.new("RGBA", (W, H)); c.paste(im, (0, H - h)); im, w, h = c, W, H
    a = np.asarray(im).astype(float)
    al = a[..., 3:] / 255
    def box(v): return v.reshape(h // 2, 2, w // 2, 2, -1).mean((1, 3))
    m = box(al)
    rgb = box(a[..., :3] * al) / np.maximum(m, 1e-6)
    return rgb, m[..., 0]
for kind, n in COLORS.items():
    for f in sorted(glob.glob(SRC + kind + "/*.png")):
        name = os.path.basename(f)
        tile = kind == "ground"
        rgb, m = half(Image.open(f).convert("RGBA"), tile)
        solid = m >= .5
        im = Image.fromarray(np.clip(rgb, 0, 255).astype("uint8"), "RGB")
        if not tile: im = im.filter(ImageFilter.UnsharpMask(1, 70, 2))
        px = np.asarray(im)
        flat = Image.fromarray(px[solid].reshape(1, -1, 3), "RGB")           # 보이는 칸만으로 색표를 만든다
        pal = flat.quantize(n, Image.Quantize.MEDIANCUT, kmeans=3, dither=Image.Dither.NONE)
        q = np.asarray(im.quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB"))
        out = np.dstack([q, np.where(solid, 255, 0).astype("uint8")]); out[~solid] = 0
        Image.fromarray(out, "RGBA").save(OUT + kind + "/" + name, optimize=True)
        print(kind, name, out.shape[1], out.shape[0])
