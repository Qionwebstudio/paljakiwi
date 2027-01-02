# 배꽃 마을을 중세풍에서 초가 마을로 되돌리는 그림(2027-01-02 사용자 결정 "중세풍은 안 어울린다, 이전 초가집 느낌으로").
#   python tools/art/town_hanok.py      (저장소 루트에서)
# 원본은 모두 전에 Codex가 그린 것: 큰 건물 합본(주막·대장간)과 마을 들판 합본(의뢰소·초가집·우물), 중세 바닥 합본의 흙.
# 건물은 한 칸 3px, 땅은 4px(mid_pixel.py의 줄이기를 그대로 쓴다). 결과: assets/art/town/, assets/art/ground/dirt.png
import numpy as np
from PIL import Image
from mid_pixel import shrink

BIG = "ArtConcepts/2026-12-30_배꽃마을건물/원본-마을큰건물.png"
OLD = "ArtConcepts/2026-12-30_마을장신구/분리/"
SOIL = "ArtConcepts/2027-01-01_중세배꽃마을/원본-중세바닥.png"
OUT = "PaljakiwiLove/assets/art/"
GRASS = np.array([163, 190, 104], np.float32)        # 게임 풀밭의 가운데 색: 집 둘레 풀을 이 색으로 물들여 땅과 이어지게


def resize(im, w, h):                                # 알파를 곱해 줄인다(가장자리에 다른 색이 번지지 않게)
    a = np.array(im.convert("RGBA")).astype(np.float32) / 255
    a[..., :3] *= a[..., 3:]
    ch = [np.array(Image.fromarray(a[..., k]).resize((w, h), Image.LANCZOS)) for k in range(4)]
    a = np.clip(np.stack(ch, -1), 0, 1)
    al = np.maximum(a[..., 3:], 1e-4)
    a[..., :3] = np.clip(a[..., :3] / al, 0, 1)
    a[a[..., 3] < .02] = 0
    return Image.fromarray((a * 255 + .5).astype(np.uint8))


def seamless(im, m=28):                              # 가장자리 m칸을 반대편과 섞어 이음매를 없앤다
    a = np.array(im).astype(np.float32)
    for ax in (0, 1):
        a = np.moveaxis(a, ax, 0); n = len(a); t = (np.arange(m) + .5) / m
        over = a[n - m:].copy(); a = a[:n - m]
        a[:m] = a[:m] * t[:, None, None] + over * (1 - t[:, None, None]); a = np.moveaxis(a, 0, ax)
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def soften(im, sat, mul):
    a = np.array(im).astype(np.float32); l = a.mean(-1, keepdims=True)
    return Image.fromarray(((l + (a - l) * sat) * mul).clip(0, 255).astype(np.uint8))


def trim(im):
    a = np.array(im.convert("RGBA")); a[a[..., 3] < 40] = 0
    ys, xs = np.where(a[..., 3] > 0)
    return Image.fromarray(a[ys.min():ys.max() + 1, xs.min():xs.max() + 1])


def meadow(im):
    """집 둘레 풀의 초록을 게임 풀밭 색으로"""
    a = np.array(im).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    green = (g > r * 1.06) & (g > b * 1.35) & (a[..., 3] > 0)
    lum = (r * .3 + g * .59 + b * .11)[green]
    k = (lum / (GRASS @ np.array([.3, .59, .11])))[:, None]
    a[green, :3] = np.clip(GRASS * (.45 + .55 * k), 0, 255)
    return Image.fromarray(a.astype(np.uint8))


def put(im, name, w, colors, line):
    """line: 바깥 외곽선을 두른다(둘레에 풀이 있는 큰 집은 풀이 땅에 이어지게 두르지 않는다)"""
    im = trim(im); im = resize(im, w, round(im.height * w / im.width))
    tmp = "%s.tmp.png" % name; im.save(tmp)
    try: out = shrink(tmp, 3, colors, False, line)
    finally:
        import os; os.remove(tmp)
    Image.fromarray(out, "RGBA").save(OUT + "town/%s.png" % name, optimize=True)
    print(name, out.shape[1], out.shape[0])


if __name__ == "__main__":
    big = Image.open(BIG).convert("RGBA")
    put(meadow(big.crop((0, 0, 768, 476))), "inn", 430, 28, False)
    put(meadow(big.crop((768, 0, 1536, 476))), "forge", 350, 28, False)
    put(Image.open(OLD + "guild.png"), "board", 270, 20, False)
    put(Image.open(OLD + "house2.png"), "choga", 236, 20, False)
    put(Image.open(OLD + "well.png"), "umul", 132, 20, False)
    soil = soften(seamless(Image.open(SOIL).convert("RGB").crop((512, 512, 1024, 1024))).resize((512, 512), Image.LANCZOS), .8, .93)
    tmp = "dirt.tmp.png"; soil.save(tmp)
    try: Image.fromarray(shrink(tmp, 4, 5, True), "RGBA").save(OUT + "ground/dirt.png", optimize=True)
    finally:
        import os; os.remove(tmp)
