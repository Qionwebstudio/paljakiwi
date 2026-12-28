# 픽셀아트 격자 맞추기: GPT 그림에서 진짜 픽셀 간격을 찾아 한 칸 = 1픽셀로 줄인다.
# Pixel Snapper가 격자를 잘못 읽었을 때(너무 촘촘하게) 쓴다. 스내퍼 결과 다듬기(--clean)도 한다.
#   python -I tools/art/pixel_grid.py 원본.png 결과.png [--block 21.2] [--colors 32]
#   python -I tools/art/pixel_grid.py 스내퍼.png 결과.png --clean
#   python -I tools/art/pixel_grid.py 원본.png 결과.png --size 40   (격자가 고르지 않은 그림: 몸 긴 변을 40칸으로 바로 줄인다)
#   python -I tools/art/pixel_grid.py 원본.png 결과.png --area 1685 (몸 면적(불투명 칸 수)을 1685칸에 맞춰 줄인다. 같은 단계 크기 규칙)
# 결과: 반투명 없음(알파 128 기준), 색 수 제한, 투명 여백 잘라 사방 6px.
import sys
import numpy as np
from PIL import Image


def edges(a):
    m = a[..., 3] > 128
    c = a[..., :3].astype(int)
    dx = (np.abs(np.diff(c, axis=1)).sum(-1) > 80) & m[:, 1:] & m[:, :-1]
    dy = (np.abs(np.diff(c, axis=0)).sum(-1) > 80) & m[1:, :] & m[:-1, :]
    return np.nonzero(dx)[1] + 1, np.nonzero(dy)[0] + 1


def detect(a):
    """색이 바뀌는 자리가 가장 고르게 겹치는 간격 = 픽셀 한 칸"""
    ex, ey = edges(a)
    best = None
    for b10 in range(80, 400):
        b = b10 / 10
        zx, zy = np.exp(2j * np.pi * ex / b).mean(), np.exp(2j * np.pi * ey / b).mean()
        s = abs(zx) + abs(zy)
        if not best or s > best[0]:
            best = (s, b, (np.angle(zx) / (2 * np.pi) * b) % b, (np.angle(zy) / (2 * np.pi) * b) % b)
    return best[1], best[2], best[3], best[0]


def resample(a, b, ox, oy):
    h, w, _ = a.shape
    xs = np.arange(ox, w, b)
    ys = np.arange(oy, h, b)
    if xs[0] > 0: xs = np.concatenate([[xs[0] - b], xs])
    if ys[0] > 0: ys = np.concatenate([[ys[0] - b], ys])
    out = np.zeros((len(ys), len(xs), 4), np.uint8)
    r = max(1, int(b * .3))                       # 칸 가운데 부분만 본다(경계 번짐 제외)
    for j, y0 in enumerate(ys):
        cy = int(y0 + b / 2)
        for i, x0 in enumerate(xs):
            cx = int(x0 + b / 2)
            if cx < 0 or cy < 0 or cx >= w or cy >= h: continue   # 캔버스 밖 칸
            p = a[max(0, cy - r):min(h, cy + r + 1), max(0, cx - r):min(w, cx + r + 1)].reshape(-1, 4)
            if len(p) == 0: continue
            solid = p[p[:, 3] > 128]
            if len(solid) * 2 < len(p): continue      # 반 넘게 투명이면 빈 칸
            out[j, i, :3] = np.median(solid[:, :3], axis=0)
            out[j, i, 3] = 255
    return out


def finish(a, colors):
    a = a.copy()
    a[..., 3] = np.where(a[..., 3] > 128, 255, 0)
    im = Image.fromarray(a, "RGBA")
    if colors:
        rgb = Image.fromarray(a[..., :3], "RGB").quantize(colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
        im = Image.fromarray(np.dstack([np.asarray(rgb), a[..., 3]]), "RGBA")
    box = im.getchannel("A").getbbox()
    im = im.crop(box)
    pad = Image.new("RGBA", (im.width + 12, im.height + 12), (0, 0, 0, 0))
    pad.paste(im, (6, 6))
    return pad


def shrink(a, size):
    """몸 긴 변을 size칸으로 칸 평균으로 줄인다(미리 곱한 알파로 가장자리 번짐 방지)"""
    im = Image.fromarray(a, "RGBA")
    im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox())   # 희미한 번짐은 몸 크기에서 뺀다
    k = size / max(im.size)
    w, h = max(1, round(im.width * k)), max(1, round(im.height * k))
    f = np.asarray(im).astype(np.float32) / 255
    f[..., :3] *= f[..., 3:4]
    r = np.asarray(Image.fromarray((f * 255 + .5).astype(np.uint8)).resize((w, h), Image.BOX)).astype(np.float32) / 255
    al = r[..., 3:4]
    rgb = np.where(al > 0, r[..., :3] / np.maximum(al, 1e-6), 0)
    return np.dstack([np.clip(rgb * 255, 0, 255), np.where(al[..., 0] > .5, 255, 0)]).astype(np.uint8)


def main():
    args = sys.argv[1:]
    src, dst = args[0], args[1]
    colors = int(args[args.index("--colors") + 1]) if "--colors" in args else 32
    a = np.asarray(Image.open(src).convert("RGBA")).copy()
    a[:4, :, 3] = a[-4:, :, 3] = a[:, :4, 3] = a[:, -4:, 3] = 0   # 캔버스 끝에 붙은 희미한 선은 버린다
    if "--clean" in args:
        im = finish(a, 0)
    elif "--area" in args:
        target = int(args[args.index("--area") + 1])
        size, im = 60, None
        for _ in range(6):                        # 면적은 긴 변의 제곱에 비례: 몇 번 고쳐 맞춘다
            im = finish(shrink(a, size), colors)
            got = sum(1 for p in im.getdata() if p[3])
            if abs(got - target) <= target * .01: break
            size = max(4, round(size * (target / got) ** .5))
        print(f"긴 변 {size}칸, 면적 {got}칸(목표 {target})")
    elif "--size" in args:
        im = finish(shrink(a, int(args[args.index("--size") + 1])), colors)
    else:
        b, ox, oy, score = detect(a)
        if "--block" in args: b = float(args[args.index("--block") + 1])
        print(f"한 칸 {b:.1f}px (시작 {ox:.1f},{oy:.1f}, 고름 {score:.2f})")
        im = finish(resample(a, b, ox, oy), colors)
    im.save(dst)
    cols = len({p[:3] for p in im.getdata() if p[3]})
    print(f"{dst}: {im.width}×{im.height}, 색 {cols}")


if __name__ == "__main__":
    main()
