# 바위 깨기의 거대한 바위 12개: Codex 원본 두 장(3×2칸)에서 붙은 덩어리를 찾아 하나씩 잘라 assets/art/rocks/1~12.png로(그림 1px = 화면 1px).
# 사용: python tools/art/rocks.py [확인용.png]   (저장소 루트에서)
import os, sys
import numpy as np
from PIL import Image
SRC, OUT = "ArtConcepts/2027-01-01_바위깨기/원본-바위%d.png", "PaljakiwiLove/assets/art/rocks"
os.makedirs(OUT, exist_ok=True)
done = []
for page in (1, 2):
    im = Image.open(SRC % page).convert("RGBA")
    a = np.array(im); a[a[..., 3] < 24] = 0
    solid = a[..., 3] > 128
    rows = np.flatnonzero(np.diff(np.r_[0, (solid.sum(1) > 2).astype(int), 0]))      # 줄: 빈 가로줄로 나눈다
    bands = [(s, e) for s, e in zip(rows[::2], rows[1::2]) if e - s > 100]
    assert len(bands) == 2, bands
    for top, bottom in bands:
        cols = np.flatnonzero(np.diff(np.r_[0, (solid[top:bottom].sum(0) > 2).astype(int), 0]))
        parts = [(s, e) for s, e in zip(cols[::2], cols[1::2]) if e - s > 100]
        assert len(parts) == 3, parts
        for s, e in parts:
            ys = np.flatnonzero(solid[top:bottom, s:e].any(1))
            r = Image.fromarray(a[top + ys[0]:top + ys[-1] + 1, s:e])
            k = min(470 / r.width, 430 / r.height)                                   # 모두 비슷하게 거대하게
            r = r.resize((round(r.width * k), round(r.height * k)), Image.LANCZOS)
            done.append(r); r.save(f"{OUT}/{len(done)}.png"); print(len(done), r.size)
assert len(done) == 12
if len(sys.argv) > 1:
    s = Image.new("RGB", (4 * 480, 3 * 440), (150, 175, 95))
    for i, r in enumerate(done): s.paste(r, (i % 4 * 480 + (480 - r.width) // 2, i // 4 * 440 + 436 - r.height), r)
    s.resize((960, 660)).save(sys.argv[1])
