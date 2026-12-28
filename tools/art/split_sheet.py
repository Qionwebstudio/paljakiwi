# 격자 맞춘 시트를 덩어리로 나눈다: 가까운(3칸 이내) 조각은 한 그림으로 묶고, 줄(밑동 높이)·왼쪽부터 번호
import sys, numpy as np
from PIL import Image

def dilate(m, r):
    o = m.copy()
    for _ in range(r):
        p = np.pad(o, 1); o = p[1:-1,1:-1] | p[:-2,1:-1] | p[2:,1:-1] | p[1:-1,:-2] | p[1:-1,2:] | p[:-2,:-2] | p[2:,2:] | p[:-2,2:] | p[2:,:-2]
    return o
def label(m):
    lab = np.zeros(m.shape, int); n = 0; H, W = m.shape
    for y in range(H):
        for x in range(W):
            if m[y, x] and not lab[y, x]:
                n += 1; st = [(y, x)]; lab[y, x] = n
                while st:
                    cy, cx = st.pop()
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            yy, xx = cy + dy, cx + dx
                            if 0 <= yy < H and 0 <= xx < W and m[yy, xx] and not lab[yy, xx]:
                                lab[yy, xx] = n; st.append((yy, xx))
    return lab, n
def boxes_of(lab, n):
    r = []
    for k in range(1, n + 1):
        ys, xs = np.nonzero(lab == k); r.append((slice(ys.min(), ys.max() + 1), slice(xs.min(), xs.max() + 1)))
    return r
src, out, names = sys.argv[1], sys.argv[2], sys.argv[3].split(",")
a = np.array(Image.open(src).convert("RGBA")); m = a[..., 3] > 0
lab, n = label(dilate(m, int(sys.argv[4]) if len(sys.argv) > 4 else 0))
boxes = boxes_of(lab, n)
items = []
H = m.shape[0]
for k, sl in enumerate(boxes):
    items.append([sl[0].start, sl[0].stop, sl[1].start, sl[1].stop, [k + 1], int((lab[sl] == k + 1).sum())])
rows = [[], []]
for it in items: rows[0 if (it[0] + it[1]) / 2 < H * .62 else 1].append(it)
order = []
for r in rows:
    r.sort(key=lambda t: t[2]); g = []
    for it in r:
        if g and it[2] - g[-1][3] < 6 and min(it[5], g[-1][5]) < 300:
            p = g[-1]; p[0] = min(p[0], it[0]); p[1] = max(p[1], it[1]); p[3] = max(p[3], it[3]); p[4] += it[4]; p[5] += it[5]
        else: g.append(list(it))
    order += g
order = [(None, None, (slice(t[0], t[1]), slice(t[2], t[3])), np.isin(lab[t[0]:t[1], t[2]:t[3]], t[4])) for t in order]
print(src, "덩어리", len(order), "이름", len(names))
for it in order: print("   ", it[2][1].start, it[2][0].start, it[3].shape, int(it[3].sum()))
if len(order) != len(names): sys.exit(1)
for nm, (_, _, s, mm) in zip(names, order):
    c = a[s].copy(); c[~mm] = 0
    h, w = mm.shape; o = np.zeros((h + 12, w + 12, 4), np.uint8); o[6:6 + h, 6:6 + w] = c
    Image.fromarray(o).save(f"{out}/{nm}.png"); print(" ", nm, w, h)
