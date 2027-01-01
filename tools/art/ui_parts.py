# 밝은 창 부품(2027-01-01): Codex 합본(ArtConcepts/2027-01-01_밝은창운세디자인/창틀/원본-창부품.png)의 모양과 색을
# 고른 픽셀 격자에 다시 놓아 늘여 쓰는 부품(모서리 그대로, 가운데 4칸 반복)으로 만든다. 한 칸 = 1픽셀, 게임에서 2배로 그린다.
# 저장소 루트에서: python -I tools/art/ui_parts.py   → PaljakiwiLove/assets/art/ui/window/*.png
from PIL import Image
import os

OUT = "PaljakiwiLove/assets/art/ui/window/"
C = {".": (0, 0, 0, 0), "k": (70, 30, 12), "w": (196, 117, 44), "l": (226, 158, 78), "y": (252, 190, 44), "Y": (255, 222, 120), "o": (176, 108, 18),
     "p": (252, 240, 217), "c": (255, 250, 241), "e": (126, 84, 58), "i": (222, 192, 166), "b": (243, 215, 170), "B": (252, 232, 198), "d": (168, 116, 72),
     "r": (207, 62, 48), "R": (232, 106, 86), "D": (126, 24, 18), "W": (255, 255, 255), "m": (104, 52, 26), "M": (84, 40, 20)}


def put(px, rows, x0, y0, fx=False, fy=False):
    h, w = len(rows), len(rows[0])
    for y in range(h):
        for x in range(w):
            c = rows[h - 1 - y if fy else y][w - 1 - x if fx else x]
            if c != ".": px[x0 + x, y0 + y] = C[c] + (255,)


def rounded(w, h, rings, cut):                     # rings: 바깥부터 한 칸씩의 색, 마지막은 속. cut: 모서리 계단(윗줄부터 비울 칸 수)
    im = Image.new("RGBA", (w, h))
    px = im.load()
    def depth(x, y):                               # 테두리에서 몇 칸 안인가(계단 모서리 포함)
        x, y = min(x, w - 1 - x), min(y, h - 1 - y)
        d = min(x, y)
        s = len(cut)
        if x < s and y < s:
            d = min(d, x + y - s + (1 if s > 2 else 0))
        elif x + y < s + 3: d = min(d, x + y - s + (1 if s > 2 else 0))
        return d
    for y in range(h):
        for x in range(w):
            d = depth(x, y)
            if d >= 0: px[x, y] = C[rings[min(d, len(rings) - 1)]] + (255,)
    return im


FLOWER = ["..kkkkk..", ".kkyYykk.", "kkyyYyykk", "kyyykyyyk", "kYYkokYYk", "kyyykyyyk", "kkyyyyykk", ".kkyyykk.", "..kkkkk.."]


def frame():                                       # 창 틀: 꿀색 나무 + 모서리 금꽃, 속은 한지
    n, e = 26, 2
    im = Image.new("RGBA", (n, n))
    px = im.load()
    for y in range(e, n - e):
        for x in range(e, n - e):
            d = min(x, y, n - 1 - x, n - 1 - y) - e
            px[x, y] = C["klwwk"[d] if d < 5 else "p"] + (255,)
    for fx in (0, 1):
        for fy in (0, 1): put(px, FLOWER, (n - 9) * fx, (n - 9) * fy)
    return im


def plaque():                                      # 이름 현판: 짙은 나무 + 양 끝 금꽃(높이 고정 30칸, 가로만 늘인다)
    w, h = 34, 30
    im = Image.new("RGBA", (w, h))
    px = im.load()
    for y in range(h):
        for x in range(3, w - 3):
            d = min(x - 3, y, w - 4 - x, h - 1 - y)
            if (x - 3 < 2 or w - 4 - x < 2) and min(x - 3, w - 4 - x) + min(y, h - 1 - y) < 2: continue
            px[x, y] = C["klwk"[d] if d < 4 else ("M" if y < 7 else "m")] + (255,)
    put(px, FLOWER, 0, (h - 9) // 2); put(px, FLOWER, w - 9, (h - 9) // 2)
    return im


def button(top, face, side):                       # 누르는 단추: 아래 3칸이 두께
    im = rounded(20, 20, ["k", face], [3, 1, 1])
    px = im.load()
    for x in range(20):
        col = [y for y in range(20) if px[x, y][3]]
        b = col[-1]
        for y in range(b - 3, b):
            if px[x, y][:3] != C["k"]: px[x, y] = C[side] + (255,)
        t = col[0]
        if 3 < x < 16: px[x, t + 1] = C[top] + (255,)
    return im


def close():
    im = rounded(32, 32, ["k", "r"], [3, 1, 1])
    px = im.load()
    for x in range(32):
        col = [y for y in range(32) if px[x, y][3]]
        for y in range(col[-1] - 3, col[-1]):
            if px[x, y][:3] != C["k"]: px[x, y] = C["D"] + (255,)
        if 3 < x < 28: px[x, col[0] + 1] = C["R"] + (255,)
    for i in range(14):
        for j in range(-1, 2):
            for a, b in ((9 + i + j, 7 + i), (9 + i + j, 20 - i)):
                px[a, b] = C["W"] + (255,)
    return im


os.makedirs(OUT, exist_ok=True)
parts = {"frame": frame(), "plaque": plaque(), "card": rounded(18, 18, ["e", "i", "c"], [3, 1, 1]), "gold": button("Y", "y", "o"), "beige": button("B", "b", "d"), "close": close()}
for name, im in parts.items():
    im.save(OUT + name + ".png")
    print(name, im.size)
