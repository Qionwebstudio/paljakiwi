# 한지 바탕(또는 초록 바탕) 시안에서 동물을 한 마리씩 떼어 투명 PNG로 저장한다. 바닥 그림자도 지운다.
#   python tools/art/cut_sheet.py 시트.png 결과폴더 이름1 이름2 이름3 이름4 [--hole x,y x,y ...] [--keep x,y ...]
#   이름은 왼쪽부터. '-'이면 그 마리는 저장하지 않는다. --green 이면 초록(#00FF00), --magenta 이면 자홍(#FF00FF) 바탕.
#   --hole: 바탕이 몸에 둘러싸여 안 지워진 곳의 점. 확인용으로 결과폴더/확인-<시트>.png(자홍 바탕)를 남긴다.
import os, sys
import numpy as np, cv2
def load(p): return cv2.imdecode(np.fromfile(p, np.uint8), cv2.IMREAD_COLOR)
def save(p, a): cv2.imencode(".png", a)[1].tofile(p)
def paper(img, holes, d0=3):
    h, w = img.shape[:2]
    soft = cv2.bilateralFilter(cv2.medianBlur(img, 3), 7, 18, 5)
    mask = np.zeros((h + 2, w + 2), np.uint8)
    flags = 4 | (255 << 8) | cv2.FLOODFILL_MASK_ONLY
    def fill(x, y, d=d0):
        if mask[y + 1, x + 1] == 0: cv2.floodFill(soft, mask, (int(x), int(y)), 0, (d,) * 3, (d,) * 3, flags)
    for x in range(0, w, 12): fill(x, 0); fill(x, h - 1)
    for y in range(0, h, 12): fill(0, y); fill(w - 1, y)
    b, g, r = [soft[..., k].astype(int) for k in range(3)]
    if d0 < 3:                                           # 조심스럽게: 그림자는 번지지 않게 같은 색만 지운다
        low = np.zeros((h, w), bool); low[int(h * .88):] = True
        brown = low & (mask[1:-1, 1:-1] == 0) & (r > g + 15) & (g > b + 10) & (r > 70) & (r < 175)
        brown = cv2.morphologyEx(brown.astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
        return (mask[1:-1, 1:-1] > 0) | (cv2.dilate(brown, np.ones((5, 5), np.uint8)) > 0)
    for _ in range(3):                                   # 그림자: 바탕에 닿은 아래쪽 갈색
        near = cv2.dilate(mask[1:-1, 1:-1], np.ones((9, 9), np.uint8)) > 0
        brown = near & (mask[1:-1, 1:-1] == 0) & (r > g + 12) & (g > b - 12) & (r > 78) & (r < 225) & (r - b < 125)
        brown[:int(h * .8)] = False

        ys, xs = np.nonzero(cv2.erode(brown.astype(np.uint8), np.ones((3, 3), np.uint8)))
        for x, y in zip(xs[::5], ys[::5]): fill(x, y, d0 + 1)
    for x, y in holes: fill(x, y)
    return mask[1:-1, 1:-1] > 0
def green(img):
    b, g, r = [img[..., k].astype(int) for k in range(3)]
    return (g > 110) & (g > r + 45) & (g > b + 45)
def magenta(img):
    b, g, r = [img[..., k].astype(int) for k in range(3)]
    return (r > 130) & (b > 110) & (r > g + 70) & (b > g + 70) & (abs(r - b) < 90)
def main(a):
    pink = "--magenta" in a; isgreen = pink or "--green" in a; a = [x for x in a if x not in ("--green", "--magenta")]
    tight = "--tight" in a; a = [x for x in a if x != "--tight"]      # 모래바람처럼 바탕과 비슷한 색이 깎일 때
    holes = []
    if "--hole" in a:
        i = a.index("--hole"); holes = [tuple(map(int, p.split(","))) for p in a[i + 1:]]; a = a[:i]
    src, out, names = a[0], a[1], a[2:]
    img = load(src); bg = magenta(img) if pink else green(img) if isgreen else paper(img, holes, 2 if tight else 3)
    fg = cv2.morphologyEx((~bg).astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)) & (~bg).astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(fg, connectivity=8)
    big = sorted(range(1, n), key=lambda k: -st[k, 4])[:len(names)]
    big.sort(key=lambda k: st[k, 0])
    owner = np.zeros(n, int)
    for k in range(1, n):
        if st[k, 4] < 25: continue
        if k not in big and not isgreen:                 # 그림자 테두리·한지 얼룩
            b, g, r = img[lab == k].mean(0)
            i = min(big, key=lambda i: abs(st[i, 0] + st[i, 2] / 2 - st[k, 0] - st[k, 2] / 2))
            if r > g > b and (st[k, 1] + st[k, 3] > st[i, 1] + st[i, 3] * .88 and r > 90 or st[k, 4] < 260 and r > 225 and b > 120): continue
        cx0, cx1 = st[k, 0], st[k, 0] + st[k, 2]
        owner[k] = 1 + min(range(len(big)), key=lambda i: max(0, st[big[i], 0] - cx1, cx0 - st[big[i], 0] - st[big[i], 2]) * 10 + abs((cx0 + cx1) / 2 - st[big[i], 0] - st[big[i], 2] / 2))
    who = owner[lab]
    check = img.copy(); check[who == 0] = (255, 0, 255)
    os.makedirs(out, exist_ok=True)
    save(os.path.join(out, "확인-" + os.path.basename(src)), cv2.resize(check, None, fx=.5, fy=.5, interpolation=cv2.INTER_AREA))
    for i, name in enumerate(names):
        if name == "-": continue
        m = (who == i + 1).astype(np.uint8) * 255
        ys, xs = np.nonzero(m); y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        c = img[y0:y1, x0:x1].copy()
        if pink:                                         # 자홍 번짐: 가장자리에서 빨강·파랑이 초록보다 함께 튀면 누른다
            edge = cv2.erode(m[y0:y1, x0:x1], np.ones((9, 9), np.uint8)) == 0; v = c.astype(int); over = np.maximum(0, np.minimum(v[..., 0], v[..., 2]) - v[..., 1]) * edge
            v[..., 0] -= over; v[..., 2] -= over; c = np.clip(v, 0, 255).astype(np.uint8)
        elif isgreen: c[..., 1] = np.minimum(c[..., 1], np.maximum(c[..., 0], c[..., 2]))      # 초록 번짐 지우기
        alpha = cv2.GaussianBlur(cv2.erode(m[y0:y1, x0:x1], np.ones((3, 3), np.uint8)), (3, 3), 0)
        save(os.path.join(out, name + ".png"), cv2.copyMakeBorder(np.dstack([c, alpha]), 6, 6, 6, 6, cv2.BORDER_CONSTANT))
        print(name, x1 - x0, y1 - y0, x0, y0)
if __name__ == "__main__": main(sys.argv[1:])
