"""투명 합본에서 붙은 덩어리(캐릭터)를 찾아 한 마리씩 자른다(AGENTS.md 그림 분리 기준 2). scipy 없이 numpy만 쓴다.

python -I tools/art/split_blobs.py 합본.png 저장폴더 이름1,이름2,... [--rows 2] [--grow 2]
- 알파 128 넘는 칸을 4분의 1로 줄여(가까운 조각은 붙게 2칸 넓힘) 덩어리를 센다. 작은 조각(가장 큰 것의 2% 미만)은 가까운 덩어리에 붙인다.
- 덩어리 수가 이름 수와 다르면 저장하지 않고 멈춘다.
- 번호는 왼쪽 위부터 행 우선(--rows 줄로 나눠 줄마다 왼쪽부터). 자른 그림은 투명 여백 6px(원본 해상도 그대로).
"""
import os
import sys
from collections import deque

import numpy as np
from PIL import Image


def label(mask):
    h, w = mask.shape
    lab = np.zeros((h, w), np.int32)
    n = 0
    for y in range(h):
        for x in range(w):
            if mask[y, x] and not lab[y, x]:
                n += 1
                q = deque([(y, x)])
                lab[y, x] = n
                while q:
                    cy, cx = q.popleft()
                    for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                        if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not lab[ny, nx]:
                            lab[ny, nx] = n
                            q.append((ny, nx))
    return lab, n


def main():
    args = sys.argv[1:]
    src, out, names = args[0], args[1], args[2].split(",")
    rows = int(args[args.index("--rows") + 1]) if "--rows" in args else 2
    im = Image.open(src).convert("RGBA")
    a = np.asarray(im)
    solid = a[..., 3] > 128
    f = 4
    h, w = solid.shape[0] // f, solid.shape[1] // f
    small = solid[:h * f, :w * f].reshape(h, f, w, f).any(axis=(1, 3))
    grow = int(args[args.index("--grow") + 1]) if "--grow" in args else 2
    grown = small.copy()                          # grow칸 넓혀 가까운 조각을 붙인다(붙은 그림은 --grow 0)
    for _ in range(grow):
        g = grown.copy()
        g[1:] |= grown[:-1]; g[:-1] |= grown[1:]; g[:, 1:] |= grown[:, :-1]; g[:, :-1] |= grown[:, 1:]
        grown = g
    lab, n = label(grown)
    boxes = []
    for k in range(1, n + 1):
        ys, xs = np.nonzero(lab == k)
        boxes.append([xs.min() * f, ys.min() * f, (xs.max() + 1) * f, (ys.max() + 1) * f, len(xs)])
    big = max(b[4] for b in boxes)
    main_boxes = [b for b in boxes if b[4] >= big * .02]
    for b in boxes:                               # 작은 조각은 가장 가까운 큰 덩어리에 붙인다
        if b[4] >= big * .02:
            continue
        cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
        m = min(main_boxes, key=lambda o: ((o[0] + o[2]) / 2 - cx) ** 2 + ((o[1] + o[3]) / 2 - cy) ** 2)
        m[0], m[1], m[2], m[3] = min(m[0], b[0]), min(m[1], b[1]), max(m[2], b[2]), max(m[3], b[3])
    print(f"덩어리 {len(main_boxes)}개(이름 {len(names)}개)")
    if len(main_boxes) != len(names):
        print("덩어리 수가 다르다: 저장하지 않음")
        return 1
    main_boxes.sort(key=lambda b: (b[1] + b[3]) / 2)
    per = len(main_boxes) // rows
    ordered = []
    for r in range(rows):
        ordered += sorted(main_boxes[r * per:(r + 1) * per], key=lambda b: b[0])
    os.makedirs(out, exist_ok=True)
    for b, name in zip(ordered, names):
        x0, y0 = max(0, b[0] - 2 * f), max(0, b[1] - 2 * f)
        x1, y1 = min(im.width, b[2] + 2 * f), min(im.height, b[3] + 2 * f)
        part = im.crop((x0, y0, x1, y1))
        bb = part.getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox()
        part = part.crop(bb)
        pad = Image.new("RGBA", (part.width + 12, part.height + 12), (0, 0, 0, 0))
        pad.paste(part, (6, 6))
        pad.save(os.path.join(out, name + ".png"))
        print(f"{name}: {part.width}×{part.height}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
