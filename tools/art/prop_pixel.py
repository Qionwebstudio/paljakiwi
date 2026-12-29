# 들판 장식을 진짜 픽셀아트로: 원본 그림을 칸 크기로 줄이고, 색 수를 줄이고, 외톨이 점을 지우고, 짙은 외곽선 한 칸을 두른다.
# (pixel_grid.py --size 결과는 줄이며 섞인 색이 수백~수천 개라 그림처럼 번져 보인다)
#   python -I tools/art/prop_pixel.py 원본.png 결과.png --size 80 [--colors 20] [--no-line]
# 결과: 반투명 없음, 색 수 제한, 투명 여백 사방 6px. 크기는 몸 긴 변(칸).
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, __file__.rsplit("\\", 1)[0].rsplit("/", 1)[0])
from pixel_grid import shrink  # noqa: E402


def quantize(a, colors):
    m = a[..., 3] > 0
    rgb = Image.fromarray(a[..., :3], "RGB").quantize(colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    idx = np.asarray(rgb).copy()
    pal = np.asarray(rgb.getpalette()[:colors * 3], np.uint8).reshape(-1, 3)
    return idx, pal, m


def despeckle(idx, m):
    """둘레 8칸 중 같은 색이 하나도 없는 외톨이 칸은 둘레에 가장 많은 색으로 바꾼다"""
    h, w = idx.shape
    out = idx.copy()
    for y in range(h):
        for x in range(w):
            if not m[y, x]: continue
            near = [idx[j, i] for j in range(max(0, y - 1), min(h, y + 2)) for i in range(max(0, x - 1), min(w, x + 2))
                    if (j, i) != (y, x) and m[j, i]]
            if near and idx[y, x] not in near:
                out[y, x] = max(set(near), key=near.count)
    return out


def main():
    args = sys.argv[1:]
    src, dst = args[0], args[1]
    size = int(args[args.index("--size") + 1])
    colors = int(args[args.index("--colors") + 1]) if "--colors" in args else 20
    a = np.asarray(Image.open(src).convert("RGBA")).copy()
    a[:4, :, 3] = a[-4:, :, 3] = a[:, :4, 3] = a[:, -4:, 3] = 0
    a = shrink(a, size)
    idx, pal, m = quantize(a, colors)
    idx = despeckle(idx, m)
    rgb = pal[idx]
    h, w = m.shape
    # 여백을 두고 외곽선 한 칸: 몸 바깥 둘레를 몸 가장자리 색보다 훨씬 짙게
    H, W = h + 14, w + 14
    out = np.zeros((H, W, 4), np.uint8)
    out[7:7 + h, 7:7 + w, :3] = rgb
    out[7:7 + h, 7:7 + w, 3] = np.where(m, 255, 0)
    if "--no-line" not in args:
        body = out[..., 3] > 0
        ring = np.zeros_like(body)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ring |= np.roll(np.roll(body, dy, 0), dx, 1)
        ring &= ~body
        ink = np.array([38, 28, 30], np.uint8)
        out[ring, :3] = ink
        out[ring, 3] = 255
    im = Image.fromarray(out, "RGBA")
    im = im.crop(im.getchannel("A").getbbox())
    pad = Image.new("RGBA", (im.width + 12, im.height + 12), (0, 0, 0, 0))
    pad.paste(im, (6, 6))
    pad.save(dst)
    print(f"{dst}: {pad.width}×{pad.height}, 색 {len({p[:3] for p in pad.getdata() if p[3]})}")


if __name__ == "__main__":
    main()
