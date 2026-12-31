# 아이콘 합본(투명 배경, 칸마다 하나) → 게임용 픽셀 아이콘. Pillow만 쓴다(numpy 없음).
# 칸으로 나눔 → 옅은 번짐 지움 → 긴 변을 칸 수(--size)로 줄임 → 색 수 줄임 → 짙은 외곽선 한 칸 → 여백 6px
#   python -I tools/art/icon_sheet.py 합본.png 저장폴더 이름1,이름2,... --xs 0,322,622,922,1254 --ys 0,320,618,925,1254 [--size 30] [--colors 24]
# 이름 자리가 "-"이면 그 칸은 건너뛴다.
import os
import sys
from PIL import Image, ImageChops, ImageFilter

INK = (38, 28, 30, 255)


def convert(cell, size, colors):
    alpha = cell.getchannel("A").point(lambda v: 255 if v > 200 else 0)
    solid = alpha.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MaxFilter(9))      # 외톨이 점·얇은 번짐을 뺀다
    alpha = ImageChops.multiply(alpha, solid)
    x0, y0, x1, y1 = alpha.getbbox()
    body = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
    body.paste(cell.crop((x0, y0, x1, y1)), (0, 0), alpha.crop((x0, y0, x1, y1)))
    body.putalpha(alpha.crop((x0, y0, x1, y1)))
    inner = size - 2                                   # 외곽선 두 칸 자리
    k = inner / max(body.size)
    small = body.resize((max(1, round(body.width * k)), max(1, round(body.height * k))), Image.Resampling.BOX)
    mask = small.getchannel("A").point(lambda v: 255 if v >= 110 else 0)
    rgb = small.convert("RGB").quantize(colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    out = Image.new("RGBA", (small.width + 14, small.height + 14), (0, 0, 0, 0))
    full = Image.new("L", out.size, 0)
    full.paste(mask, (7, 7))
    ring = Image.new("L", out.size, 0)
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        ring = ImageChops.lighter(ring, ImageChops.offset(full, dx, dy))
    out.paste(INK, (0, 0), ring)
    out.paste(rgb.convert("RGBA"), (7, 7), mask)
    out = out.crop(out.getchannel("A").getbbox())
    pad = Image.new("RGBA", (out.width + 12, out.height + 12), (0, 0, 0, 0))
    pad.paste(out, (6, 6))
    return pad


def main():
    a = sys.argv[1:]
    opt = lambda k, d: a[a.index(k) + 1] if k in a else d
    im = Image.open(a[0]).convert("RGBA")
    names = a[2].split(",")
    xs = [int(v) for v in opt("--xs", f"0,{im.width}").split(",")]
    ys = [int(v) for v in opt("--ys", f"0,{im.height}").split(",")]
    size, colors = int(opt("--size", "30")), int(opt("--colors", "24"))
    if len(names) != (len(xs) - 1) * (len(ys) - 1):
        sys.exit("이름 수와 칸 수가 다름")
    os.makedirs(a[1], exist_ok=True)
    for n, name in enumerate(names):
        if name == "-":
            continue
        c, r = n % (len(xs) - 1), n // (len(xs) - 1)
        icon = convert(im.crop((xs[c], ys[r], xs[c + 1], ys[r + 1])), size, colors)
        icon.save(os.path.join(a[1], name + ".png"))
        print(name, icon.size)


main()
