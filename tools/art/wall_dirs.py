# 돌담 방향 조각: 대각선은 가로 돌담 한 토막(field/town-wall.png)을 기울이고, 세로는 Codex 원본을 줄여 같은 색으로 맞춘다.
#   python -I tools/art/wall_dirs.py [확인용.png]      (저장소 루트에서)
# 들판은 2×2칸을 한 칸으로 줄여 그리므로(art.lua Art.half) 줄인 칸에서 만들고 2배로 저장한다.
#   town-wall-d1 = 가로 2칸에 세로 1칸 기울기(약 27도) · d2 = 1:1(45도) · d3 = 1:2(약 63도) · v = 세로. 오른쪽으로 갈수록 내려간다(반대쪽은 게임이 뒤집는다)
#   기준점(벽 가운데의 땅 자리)은 그림마다 달라 view.lua PROPS.WALL에 적는다. 끝에 출력하는 "위로 n칸"이 그 값이다.
import sys
from PIL import Image

DIR = "PaljakiwiLove/assets/art/field/"
INK = (34, 26, 18, 255)
SRC = "ArtConcepts/2026-12-31_돌담방향/원본-돌담방향.png"
CAPS = 30                                           # 세로 벽에서 윗돌이 차지하는 칸. 조각 사이(90단위 = 약 23칸)보다 길어야 앞면이 가려진다


def half(im):                                       # art.lua Art.half와 같은 규칙
    out = Image.new("RGBA", ((im.width + 1) // 2, (im.height + 1) // 2), (0, 0, 0, 0))
    for y in range(out.height):
        for x in range(out.width):
            px = [im.getpixel((x * 2 + a, y * 2 + b)) for b in (0, 1) for a in (0, 1) if x * 2 + a < im.width and y * 2 + b < im.height]
            px = [p for p in px if p[3] > 127]
            if len(px) >= 2:
                out.putpixel((x, y), min(px, key=lambda p: (-px.count(p), sum(p[:3])))[:3] + (255,))
    return out


def shear(im, num, den):                            # 세로줄마다 num/den칸씩 내린다: 돌의 세로 이음은 그대로 선다
    out = Image.new("RGBA", (im.width, im.height + (im.width - 1) * num // den), (0, 0, 0, 0))
    for x in range(im.width):
        out.paste(im.crop((x, 0, x + 1, im.height)), (x, x * num // den))
    return out


def upright(box, cell, colors):                    # 세로 벽: Codex 원본의 가운데 벽을 칸으로 줄이고 가로 벽의 색에 맞춘다
    src = Image.open(SRC).convert("RGBA").crop(box)
    w, h = round(src.width / cell), round(src.height / cell)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y in range(h):
        for x in range(w):
            c = src.crop((round((x + .2) * src.width / w), round((y + .2) * src.height / h),
                          round((x + .8) * src.width / w), round((y + .8) * src.height / h)))
            px = [q for q in c.getdata() if q[3] > 127]
            if len(px) * 2 >= c.width * c.height:
                m = [sorted(q[i] for q in px)[len(px) // 2] for i in range(3)]
                out.putpixel((x, y), min(colors, key=lambda q: sum((q[i] - m[i]) ** 2 for i in range(3))))
    for y in range(h):                              # 양옆 외곽선
        out.putpixel((0, y), INK)
        out.putpixel((w - 1, y), INK)
    return out


def lean(im, caps):                                 # 가파른 벽(약 63도): 윗돌 줄은 2칸 내려갈 때 1칸 옆으로, 맨 아래 앞면은 곧게
    out = Image.new("RGBA", (im.width + caps // 2, im.height), (0, 0, 0, 0))
    for y in range(im.height):
        out.paste(im.crop((0, y, im.width, y + 1)), (min(y, caps) // 2, y))
    return out


def save(im, name, up):
    big = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST)
    pad = Image.new("RGBA", (big.width + 12, big.height + 12), (0, 0, 0, 0))
    pad.paste(big, (6, 6))
    pad.save(DIR + name + ".png")
    print(name, pad.size, "위로", up, "칸")
    return im


wall = half(Image.open(DIR + "town-wall.png").convert("RGBA"))
wall = wall.crop(wall.getbbox())
colors = sorted({q for q in wall.getdata() if q[3]})
d1, d2, v = shear(wall, 1, 2), shear(wall, 1, 1), upright((935, 122, 1103, 664), 12.9, colors)
d3 = lean(v, CAPS)
save(d1, "town-wall-d1", (wall.width - 1) // 4)
save(d2, "town-wall-d2", (wall.width - 1) // 2)
save(d3, "town-wall-d3", CAPS // 2)
save(v, "town-wall-v", CAPS // 2)
if len(sys.argv) > 1:
    s = Image.new("RGBA", (230, 70), (133, 170, 89, 255))
    x = 4
    for im in (wall, d1, d2, d3, v):
        s.paste(im, (x, 4), im)
        x += im.width + 12
    s.resize((s.width * 8, s.height * 8), Image.Resampling.NEAREST).save(sys.argv[1])
