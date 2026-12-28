# 섬 장식 변형 만들기: 있는 그림(ArtConcepts/2026-12-28_전장-섬장식)에서 크기·색이 다른 장식을 만든다. 새로 그리는 것이 아니다.
#   python -I tools/art/prop_variants.py        (저장소 루트에서)
# 크기 변형(-s 작게)은 GPT 원본에서 다시 줄여 픽셀 크기가 같게 하고, 색 변형은 색조만 바꾼다.
import colorsys
import glob
import subprocess
import sys
import tempfile
import numpy as np
from PIL import Image

D = glob.glob("ArtConcepts/*_전장-섬장식")[0]
F = "PaljakiwiLove/assets/art/field/"
BOX = {"wood-pine": ("wood", 0), "wood-oak": ("wood", 1), "wood-stump": ("wood", 3), "fire-rock": ("fire", 0), "fire-deadtree": ("fire", 2), "fire-crystal": ("fire", 3),
       "earth-boulder": ("earth", 2), "metal-menhir": ("metal", 0), "metal-crystal": ("metal", 1), "metal-ore": ("metal", 2), "water-reed": ("water", 1), "water-shellrock": ("water", 3)}
SMALL = {"wood-pine": 50, "wood-oak": 46, "fire-rock": 32, "fire-deadtree": 44, "fire-crystal": 44, "earth-boulder": 27, "metal-menhir": 42, "metal-crystal": 36, "metal-ore": 32, "water-reed": 38, "water-shellrock": 32}


def small(name, size):
    """8px 격자 시트에서 그 그림이 차지한 칸을 찾아, 원본에서 그 자리만 떼어 size칸으로 줄인다"""
    sheet, _ = BOX[name]
    cell = np.asarray(Image.open(f"{D}/{sheet}.png").convert("RGBA"))[4::8, 4::8, 3] > 128
    piece = np.asarray(Image.open(f"{D}/분리/{name}.png"))[6:-6, 6:-6, 3] > 128
    h, w = piece.shape
    best = min(((int((cell[y:y + h, x:x + w] ^ piece).sum()), x, y) for y in range(cell.shape[0] - h + 1) for x in range(cell.shape[1] - w + 1)))
    _, x, y = best
    mask = np.zeros(cell.shape, bool)
    mask[y:y + h, x:x + w] = piece
    p = np.pad(mask, 1)
    mask = p[1:-1, 1:-1] | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    raw = np.asarray(Image.open(f"{D}/원본-{sheet}-GPT.png").convert("RGBA")).copy()
    raw[..., 3] = np.where(np.kron(mask, np.ones((8, 8), bool)), raw[..., 3], 0)
    t = tempfile.mktemp(suffix=".png")
    Image.fromarray(raw).save(t)
    subprocess.run([sys.executable, "-I", "tools/art/pixel_grid.py", t, F + name + "-s.png", "--size", str(size), "--colors", "24"], check=True, capture_output=True)


def tint(src, dst, change):
    """change(h, s, v) → (h, s, v). 색조는 0~360"""
    a = np.asarray(Image.open(F + src + ".png")).copy()
    memo = {}
    for y, x in zip(*np.nonzero(a[..., 3])):
        c = tuple(a[y, x, :3])
        if c not in memo:
            h, s, v = colorsys.rgb_to_hsv(*(k / 255 for k in c))
            h, s, v = change(h * 360, s, v)
            memo[c] = [int(max(0, min(1, k)) * 255 + .5) for k in colorsys.hsv_to_rgb(h % 360 / 360, max(0, min(1, s)), max(0, min(1, v)))]
        a[y, x, :3] = memo[c]
    Image.fromarray(a).save(F + dst + ".png")


def leaf(hue, sat=1.0, val=1.0, light=0.0):          # 잎(초록)만 바꾼다. 줄기·외곽선은 그대로
    return lambda h, s, v: (hue + (h - 100) * .25, s * sat, v * val + light * v) if 50 < h < 200 and s > .2 and v > .12 else (h, s, v)


def whole(hue, sat, val=1.0):                         # 전체를 한 색조로(외곽선처럼 어두운 곳은 그대로)
    return lambda h, s, v: (hue, sat * (.6 + .4 * s), v * val) if v > .16 else (h, s, v)


for n, k in SMALL.items(): small(n, k)
for e in ("", "-s"):
    tint("wood-oak" + e, "wood-cherry" + e, leaf(338, .55, 1.0, .55))          # 벚나무
    tint("wood-oak" + e, "earth-maple" + e, leaf(16, 1.0, 1.0, .35))           # 단풍나무
    tint("wood-oak" + e, "earth-ginkgo" + e, leaf(46, 1.0, 1.0, .45))          # 은행나무
    tint("wood-oak" + e, "water-willow" + e, leaf(176, .8, 1.0, .25))          # 물가 나무
    tint("wood-pine" + e, "metal-snowpine" + e, leaf(205, .22, 1.0, 1.0))      # 눈 덮인 소나무
    tint("wood-pine" + e, "fire-charpine" + e, leaf(8, .45, .62))              # 그을린 소나무
    tint("earth-boulder" + e, "wood-mossrock" + e, whole(96, .42, .8))         # 이끼 바위
    tint("earth-boulder" + e, "water-bluerock" + e, whole(205, .3, .8))        # 물가 바위
    tint("metal-menhir" + e, "earth-menhir" + e, whole(34, .45, .95))          # 흙빛 선돌
    tint("metal-menhir" + e, "fire-basalt" + e, whole(350, .22, .52))          # 현무암 기둥
    tint("fire-deadtree" + e, "metal-baretree" + e, lambda h, s, v: (215, .16, min(1, v * 1.5 + .12)) if v > .16 else (h, s, v))  # 서리 맞은 나무
    tint("fire-deadtree" + e, "water-coral" + e, lambda h, s, v: (350, .5, min(1, v * 1.3 + .3)) if v > .16 else (h, s, v))        # 산호
tint("metal-crystal", "fire-obsidian", whole(275, .35, .42))                    # 흑요석
