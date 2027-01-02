# 바깥 외곽선 굵기를 같게 맞춘다: 가늘면 바깥에 같은 색 띠를 두르고, 굵으면 바깥을 깎는다. 안쪽 그림은 건드리지 않는다.
#   python tools/art/line_even.py 분리폴더 결과폴더 [목표굵기=7] [동물단계 ...]     (굵기는 단계 크기로 맞춘 그림에서 잰 칸. 7 = 사용자 소·호랑이)
import os, sys
import numpy as np, cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from zodiac_sheet import ROWS, FLOAT, NATURAL, fit
from style_check import measure
def even(path, out, k, goal):
    w = measure(path, k)[0]; a = np.asarray(Image.open(path).convert("RGBA")); ys, xs = np.nonzero(a[..., 3] > 60)
    a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    if k == 0 and os.path.basename(path)[:-4] not in NATURAL:                                         # 새끼: 옆으로 길거나 위로 긴 그림을 절반만큼만 네모에 가깝게(찌그러져 보이지 않는 만큼)
        r = (a.shape[1] / a.shape[0]) ** .25; a = np.asarray(Image.fromarray(a).resize((round(a.shape[1] / r), round(a.shape[0] * r)), Image.LANCZOS))
    s = fit(k, a.shape[1], a.shape[0])
    goal -= k == 0; d = float(np.clip((goal - w) / s, -9, 9)) if abs(goal - w) >= 1.5 else 0      # 새끼는 작게 보이므로 한 칸 가늘게
    pad = 16; a = cv2.copyMakeBorder(a, pad, pad, pad, pad, cv2.BORDER_CONSTANT).astype(np.float32)
    soft = cv2.GaussianBlur(a[..., 3], (0, 0), 1.1); m = (soft > 128).astype(np.uint8)               # 톱니 가장자리를 다듬는다
    part = .0015 if os.path.basename(path)[:-4] in FLOAT else .03
    n, lab, st, _ = cv2.connectedComponentsWithStats(m); m = np.isin(lab, [i for i in range(1, n) if st[i, 4] > m.sum() * part]).astype(np.uint8)      # 떠다니는 조각·그림자 얼룩은 뺀다(땅에 선 기본 자세)
    open_ = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)); pale = (a[..., :3].min(-1) > 150) & (a[..., 0] > a[..., 2] + 12)      # 몸에 붙은 가늘고 옅은 그림자 선
    low = np.zeros_like(m); low[int(m.shape[0] * .86):] = 1; m = np.where((m > 0) & (cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((7, 7), np.uint8)) == 0) & (low > 0) & pale, 0, m | open_).astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(m); m = np.isin(lab, [i for i in range(1, n) if st[i, 4] > m.sum() * part]).astype(np.uint8)
    inn, outd = cv2.distanceTransform(m, cv2.DIST_L2, 5), cv2.distanceTransform(1 - m, cv2.DIST_L2, 5)
    lum = a[..., :3] @ np.array([.3, .59, .11], np.float32); ring = (inn > .8) & (inn < 3); ink = np.median(a[..., :3][ring & (lum <= np.median(lum[ring]))], axis=0)
    near = np.clip((2.2 - inn) / 1.2, 0, 1)[..., None] if d > 0 else 0                                # 옛 가장자리의 바탕색 섞임을 먹색으로 덮는다
    rgb = a[..., :3] * (1 - near) + ink * near; rgb[m == 0] = ink
    alpha = np.clip(d + np.where(m > 0, inn, 1 - outd) , 0, 1) * 255
    r = np.dstack([rgb, alpha]).round().clip(0, 255).astype(np.uint8); ys, xs = np.nonzero(r[..., 3] > 0)
    Image.fromarray(r[max(0, ys.min() - 6):ys.max() + 7, max(0, xs.min() - 6):xs.max() + 7]).save(out); return w, measure(out, k)[0]
def job(t): n, k, src, out, goal = t; return (n,) + even(os.path.join(src, n + ".png"), os.path.join(out, n + ".png"), k, goal)
if __name__ == "__main__":
    from multiprocessing import Pool
    src, out, rest = sys.argv[1], sys.argv[2], sys.argv[3:]; goal = float(rest.pop(0)) if rest and rest[0].replace(".", "").isdigit() else 7
    os.makedirs(out, exist_ok=True)
    with Pool(min(6, os.cpu_count() or 2)) as pool:
        for n, b, c in pool.map(job, [(f"{r[0]}{k + 1}", k, src, out, goal) for r in ROWS for k in range(4) if not rest or f"{r[0]}{k + 1}" in rest]): print(f"{n} {b:.0f}→{c:.0f}")
