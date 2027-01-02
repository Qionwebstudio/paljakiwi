# 1px 그림(배꽃 마을·땅·바위)을 굵은 픽셀 그림으로 줄인다(2027-01-01 사용자 결정: 2px은 티가 안 난다 → 땅 4px·건물 3px → 2027-01-02 사용자 결정 "좀만 덜 픽셀스럽게": 모두 2px, 동물과 같은 굵기).
# 잔결 지우기 → 색 수 줄이기(점묘 없음) → n×n칸에서 가장 많은 색(짙은 선은 더 쳐 준다) → 실루엣에 짙은 외곽선. 원본은 ArtConcepts/2027-01-01_중간픽셀/원본-1px.
# 쓰는 법: python tools/art/mid_pixel.py   (저장소 루트에서)
import glob, os
import numpy as np
from PIL import Image, ImageFilter
SRC, OUT = "ArtConcepts/2027-01-01_중간픽셀/원본-1px/", "PaljakiwiLove/assets/art/"
KIND = {"town": (2, 24), "rocks": (2, 18), "ground": (2, 12)}      # 한 칸(px) · 색 수
def shrink(f, n, colors, tile, line=True):           # line: 바깥 한 칸 외곽선
    im = Image.open(f).convert("RGBA")
    w, h = im.size
    if not tile:                                     # 가로 가운데·발끝 아래를 지키며 n의 배수로(바깥 선이 들어갈 한 칸 여백)
        W, H = -(-w // n) * n + 2 * n, -(-h // n) * n + 2 * n
        c = Image.new("RGBA", (W, H)); c.paste(im, ((W - w) // 2, H - n - h)); im, w, h = c, W, H
    a = np.asarray(im)
    solid = a[..., 3] >= 128
    rgb = Image.fromarray(a[..., :3], "RGB")
    if tile:                                         # 이어 붙는 땅: 가장자리를 돌려 이어 붙여 걸러야 이음매가 안 생긴다
        big = np.pad(a[..., :3], ((8, 8), (8, 8), (0, 0)), mode="wrap")
        rgb = Image.fromarray(np.asarray(Image.fromarray(big, "RGB").filter(ImageFilter.GaussianBlur(1.6)))[8:-8, 8:-8], "RGB")
    else: rgb = rgb.filter(ImageFilter.MedianFilter(3))
    px = np.asarray(rgb)
    pal = Image.fromarray(px[solid].reshape(1, -1, 3), "RGB").quantize(colors, Image.Quantize.MEDIANCUT, kmeans=3, dither=Image.Dither.NONE)
    idx = np.asarray(rgb.quantize(palette=pal, dither=Image.Dither.NONE)).astype(int)
    table = np.array(pal.getpalette()[:colors * 3]).reshape(-1, 3)
    colors = len(table)
    lum = table @ np.array([.3, .59, .11])
    weight = np.ones(colors) if tile else np.where(lum < 60, 1.35, 1)
    votes = np.zeros((h // n, w // n, colors))
    for k in range(colors):
        votes[..., k] = ((idx == k) & solid).reshape(h // n, n, w // n, n).sum((1, 3)) * weight[k]
    mask = solid.reshape(h // n, n, w // n, n).mean((1, 3)) >= .5
    out = np.zeros((h // n, w // n, 4), "uint8")
    out[..., :3] = table[votes.argmax(-1)]; out[..., 3] = np.where(mask, 255, 0)
    if not tile and line:                            # 외곽선: 바깥 한 칸을 짙은 색으로
        m = np.pad(mask, 1)
        near = (m[:-2, 1:-1] | m[2:, 1:-1] | m[1:-1, :-2] | m[1:-1, 2:]) & ~mask
        out[near] = (38, 26, 30, 255)
    out[out[..., 3] == 0] = 0
    return out
if __name__ == "__main__":
    for kind, (n, colors) in KIND.items():
        for f in sorted(glob.glob(SRC + kind + "/*.png")):
            if not os.path.exists(OUT + kind + "/" + os.path.basename(f)): continue      # 게임에서 치운 그림(중세 마을 등)은 다시 만들지 않는다
            out = shrink(f, n, colors, kind == "ground")
            Image.fromarray(out, "RGBA").save(OUT + kind + "/" + os.path.basename(f), optimize=True)
            print(kind, os.path.basename(f), out.shape[1], out.shape[0])
