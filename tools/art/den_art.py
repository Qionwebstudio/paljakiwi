# 열두 동물 굴 그림(2027-01-02): 코덱스 합본(ArtConcepts/2027-01-02_동물굴과연못/원본)을 게임용 픽셀 그림(한 칸 = 화면 2px)으로 바꾼다.
#   python tools/art/den_art.py [연못|바닥]      (저장소 루트에서. 연못 = 수 섬 연못 물과 연꽃만, 바닥 = 굴 바닥만)
# 결과: PaljakiwiLove/assets/art/den/<동물>/cave · sign · gate · lamp · d1~d3(장식) · floor(이어 붙는 바닥, 크기는 저마다) · wall(가로로 이어지는 벽 앞면 FACE칸).png
#       PaljakiwiLove/src/view/dendata.lua (동물마다 바닥·벽 평균색, 표지판 빈 판 자리)
#       PaljakiwiLove/assets/art/field/water-lotus1~5.png, ground/pond.png의 1px 원본(연못)
import os, re, sys
import numpy as np, cv2
from PIL import Image
SRC, ART = "ArtConcepts/2027-01-02_동물굴과연못/원본/", "PaljakiwiLove/assets/art/"
KO = ["쥐", "소", "호랑이", "토끼", "용", "뱀", "말", "양", "원숭이", "닭", "개", "돼지"]
EN = ["rat", "ox", "tiger", "rabbit", "dragon", "snake", "horse", "goat", "monkey", "rooster", "dog", "pig"]
ENTRY = [["쥐", "토끼", "말", "개"], ["돼지", "호랑이", "뱀", "용"], ["소", "양", "원숭이", "닭"]]
FACE, INK = 56, (30, 22, 30)                        # 벽 앞면 높이(칸) · 바깥 외곽선
def read(n): return np.asarray(Image.open(SRC + n + ".png").convert("RGB")).astype(np.float32)
def mask(a, yellow=False):
    """한 가지 배경색(자홍·노랑)이 아닌 곳. 가장자리에 번진 배경색도 배경으로 친다"""
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    bg = np.abs(a - a[4, -5]).max(-1) < 40 if yellow else np.minimum(r, b) - g > 110      # 노랑 배경: 꽃 가운데의 주황빛 노랑은 남긴다
    bg = bg.astype(np.uint8); soft = np.abs(a - a[4, -5]).max(-1) < 90 if yellow else np.minimum(r, b) - g > 50
    for _ in range(2): bg = ((cv2.dilate(bg, np.ones((3, 3), np.uint8)) > 0) & (soft | (bg > 0))).astype(np.uint8)
    return bg == 0
def pieces(name, cols, rows, yellow=False):
    """칸마다 하나씩: 붙은 덩어리를 찾아 가운데가 든 칸에 넣는다(칸을 조금 넘은 그림도 잘리지 않게)"""
    a = read(name); m = mask(a, yellow); H, W = m.shape; h, w = H / rows, W / cols
    n, lab, st, cen = cv2.connectedComponentsWithStats(m.astype(np.uint8), connectivity=8)
    keep = [[] for _ in range(cols * rows)]
    for k in range(1, n):
        if st[k, 4] > 60: keep[int(cen[k][1] // h) * cols + int(cen[k][0] // w)].append(k)
    out = []
    for ks in keep:
        q = np.isin(lab, ks); ys, xs = np.nonzero(q); s = np.s_[ys.min():ys.max() + 1, xs.min():xs.max() + 1]; out.append((a[s], q[s]))
    return out
def palette(px, n):
    px = px[np.random.default_rng(1).choice(len(px), min(len(px), 40000), replace=False)].astype(np.float32)
    _, lab, cen = cv2.kmeans(px, n, None, (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 30, .5), 2, cv2.KMEANS_PP_CENTERS); return cen
def nearest(img, pal):
    f = img.reshape(-1, 3); k = np.concatenate([((f[i:i + 50000, None] - pal[None]) ** 2).sum(-1).argmin(1) for i in range(0, len(f), 50000)])
    return pal[k].reshape(img.shape)
def small(a, m, k, colors, soft=1.5):
    """k배로 줄인다: 계단을 살짝 눌러 펴고(soft) 평균한 뒤 원래 색 가운데 가장 가까운 색으로. 둘레에 짙은 한 칸"""
    pal = palette(a[m], colors); p = 8; f = m.astype(np.float32)
    im = np.pad(a * f[..., None], ((p, p), (p, p), (0, 0))); f = np.pad(f, p)
    im, f = cv2.GaussianBlur(im, (0, 0), soft), cv2.GaussianBlur(f, (0, 0), soft)
    W, H = int(np.ceil(f.shape[1] * k)), int(np.ceil(f.shape[0] * k))
    im, f = cv2.resize(im, (W, H), interpolation=cv2.INTER_AREA), cv2.resize(f, (W, H), interpolation=cv2.INTER_AREA)
    on = f > .5; out = np.zeros((H, W, 4), np.uint8)
    out[..., :3] = np.where(on[..., None], nearest(im / np.maximum(f, 1e-4)[..., None], pal), 0); out[..., 3] = on * 255
    q = np.pad(on, 1); ring = ~on & (q[:-2, 1:-1] | q[2:, 1:-1] | q[1:-1, :-2] | q[1:-1, 2:]); out[ring] = (*INK, 255)
    ys, xs = np.nonzero(out[..., 3]); return out[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
def centred(o, mid):
    """기준 가로 자리(mid칸)가 그림 가운데에 오게 좌우를 채운다: 게임은 그림 가로 가운데를 문에 맞춘다"""
    w = o.shape[1]; half = int(np.ceil(max(mid, w - mid))); c = np.zeros((o.shape[0], half * 2, 4), np.uint8); x = int(round(half - mid)); x = min(max(0, x), half * 2 - w); c[:, x:x + w] = o; return c
def door(a, m):
    """캄캄한 입의 가로 가운데(원본 px)"""
    n, lab, st, cen = cv2.connectedComponentsWithStats(((a.max(-1) < 30) & m).astype(np.uint8), connectivity=4); return cen[1 + st[1:, 4].argmax()][0]
def save(o, path): os.makedirs(os.path.dirname(path), exist_ok=True); Image.fromarray(o).save(path, optimize=True)
def loop(t, e, axis):
    """가장자리 e칸을 반대편과 섞어 이음매를 없앤다"""
    t = np.moveaxis(t, axis, 0); n = len(t) - e; w = ((np.arange(e) + .5) / e).reshape(-1, *[1] * (t.ndim - 1)); o = t[:n].copy(); o[:e] = o[:e] * w + t[n:] * (1 - w); return np.moveaxis(o, 0, axis)
def strips(a):
    """벽 띠 여섯: 띠 경계를 찾는다(고르게 나눈 자리 가까이에서 위아래 색이 가장 크게 바뀌는 줄)"""
    d = np.abs(np.diff(a, axis=0)).mean((1, 2)); H = len(a); cut = [0]
    for k in range(1, 6): c = int(H * k / 6); w = np.arange(c - 26, c + 27); cut.append(int(w[d[w].argmax()]) + 1)
    return cut + [H]
def main():
    data = {}
    for s, group in enumerate(ENTRY):
        for ko, (a, m) in zip(group, pieces(f"굴입구{s + 1}", 2, 2)):
            k = 272 / a.shape[1]; o = small(a, m, k, 40); save(centred(o, door(a, m) * k + 1), f"{ART}den/{EN[KO.index(ko)]}/cave.png")
    for i, (a, m) in enumerate(pieces("굴안문", 4, 3)): k = 104 / a.shape[1]; save(centred(small(a, m, k, 28), door(a, m) * k + 1), f"{ART}den/{EN[i]}/gate.png")
    for i, (a, m) in enumerate(pieces("굴표지판", 4, 3)):
        k = 92 / a.shape[0]; cream = (np.abs(a - (252, 240, 212)).max(-1) < 24) & m
        n, lab, st, cen = cv2.connectedComponentsWithStats(cream.astype(np.uint8), connectivity=4); q = 1 + st[1:, 4].argmax(); x, y, w, h = st[q, :4]
        post = np.nonzero(m[-8:].any(0))[0]; o = small(a, m, k, 28); mid = (x + w / 2) * k + 1; save(centred(o, mid), f"{ART}den/{EN[i]}/sign.png")
        data.setdefault(i, {})["sign"] = (round(o.shape[0] - ((y + h / 2) * k + 1), 1), round(min(w, h) * k, 1))
    for s in range(4):
        for i, (a, m) in enumerate(pieces(f"굴장식{s + 1}", 4, 3)):
            n = i % 4; k = (46 if n == 0 else 62) / max(a.shape[0], a.shape[1] * .85); save(small(a, m, k, 26), f"{ART}den/{EN[s * 3 + i // 4]}/{'lamp' if n == 0 else 'd%d' % n}.png")
    for i in range(12): data.setdefault(i, {})["floor"] = ground(i)
    for s in range(2):
        a = read(f"굴벽{s + 1}"); cut = strips(a)
        for i in range(6):
            t = a[cut[i] + 3:cut[i + 1] - 3, 512:1024]; k = FACE / len(t); w = int(round(512 * k / 8)) * 8      # 코덱스가 512px 무늬를 세 번 되풀이해 그렸다: 가운데 한 번만
            t = cv2.GaussianBlur(np.pad(t, ((0, 0), (8, 8), (0, 0)), mode="wrap"), (0, 0), 1.1)[:, 8:-8]
            t = cv2.resize(t.astype(np.float32), (w, FACE), interpolation=cv2.INTER_AREA); t = nearest(t, palette(t.reshape(-1, 3), 26)).astype(np.uint8)
            save(t, f"{ART}den/{EN[s * 6 + i]}/wall.png"); data[s * 6 + i]["wall"] = t.reshape(-1, 3).mean(0); print(KO[s * 6 + i], "벽", cut[i + 1] - cut[i], w)
    f = lambda c: "{ " + ", ".join("%.3f" % (v / 255) for v in c) + " }"
    with open("PaljakiwiLove/src/view/dendata.lua", "w", encoding="utf-8", newline="\r\n") as h:
        h.write("-- 열두 동물 굴 그림의 값(tools/art/den_art.py가 만듦. 손으로 고치지 않는다)\n-- floor·wall = 바닥·벽의 평균색, signUp = 표지판 맨 아래에서 빈 판 가운데까지(칸), signBox = 빈 판 한 변(칸)\nreturn {\n")
        for i in range(12): d = data[i]; h.write("  { floor = %s, wall = %s, signUp = %s, signBox = %s },   -- %s\n" % (f(d["floor"]), f(d["wall"]), *d["sign"], KO[i]))
        h.write("}\n")
# 바닥(2027-01-02 저녁 사용자 요청 "굴은 굴답게 동굴 느낌, 벽과 어울리게 바닥만"): 그림을 받지 않고 여기서 만든다. 네 켜로 울퉁불퉁한 바위 바닥에 금이 가 있고, 색은 그 굴 벽의 색을 눌러서 쓴다.
# 물결·대나무·마루·벽돌처럼 보이던 전의 바닥은 ArtConcepts/2027-01-02_굴바닥과호랑이걷기/전바닥/
CAVE_N = 320                                       # 이어 붙는 한 장의 크기(칸)
CAVE = [(60, 88, 118), (96, 90, 90), (72, 82, 54), (112, 80, 56), (88, 87, 96), (62, 54, 63), (114, 58, 49), (80, 80, 88), (134, 98, 52), (84, 64, 52), (101, 91, 82), (106, 140, 168)]
def noise(rng, k):
    """이어 붙는 부드러운 잡음(-1~1 쯤), k = 한 변의 덩어리 수"""
    a = rng.random((k, k)) * 2 * np.pi; gx, gy = np.cos(a), np.sin(a)
    p = np.arange(CAVE_N) * k / CAVE_N; i = p.astype(int); f = p - i; s = f * f * f * (f * (f * 6 - 15) + 10); j = (i + 1) % k
    fx, fy, sx, sy = f[None, :], f[:, None], s[None, :], s[:, None]
    d = lambda y, x, oy, ox: gx[y][:, x] * (fx - ox) + gy[y][:, x] * (fy - oy)
    return ((d(i, i, 0, 0) * (1 - sx) + d(i, j, 0, 1) * sx) * (1 - sy) + (d(j, i, 1, 0) * (1 - sx) + d(j, j, 1, 1) * sx) * sy) * 1.5
def clean(l, times=2):
    """홀로 튀는 칸을 없앤다(점·부스러기 무늬가 되지 않게)"""
    for _ in range(times): l = cv2.medianBlur(np.pad(l.astype(np.uint8), 4, mode="wrap"), 3)[4:-4, 4:-4]
    return l.astype(int)
def rocks(rng, k, wx, wy):
    """큰 바위로 나눈다: 바위 사이까지의 거리(0 = 틈)와 바위 번호. wx·wy만큼 구불거린다"""
    n = CAVE_N; g = (np.stack(np.meshgrid(np.arange(k), np.arange(k)), -1).reshape(-1, 2) + .5 + (rng.random((k * k, 2)) - .5) * .9) * n / k
    y, x = np.mgrid[0:n, 0:n]; best = np.full((n, n), 1e9); second = best.copy(); who = np.zeros((n, n), int)
    for q, (px, py) in enumerate(g):
        dx, dy = np.abs(x - px), np.abs(y - py); d = np.hypot(np.minimum(dx, n - dx), np.minimum(dy, n - dy) * 1.35); near = d < best
        second = np.where(near, best, np.minimum(second, d)); who = np.where(near, q, who); best = np.minimum(best, d)
    at = ((y + np.round(wy)) % n).astype(int), ((x + np.round(wx)) % n).astype(int); return (second - best)[at], who[at]
def ground(i):
    rng = np.random.default_rng(40 + i); c = np.array(CAVE[i], np.float32)
    wx, wy = noise(rng, 10) * 9 + noise(rng, 24) * 4, noise(rng, 10) * 7 + noise(rng, 24) * 3
    lev = clean(np.digitize(noise(rng, 4) + .5 * noise(rng, 9) + .22 * noise(rng, 20), [-.42, -.02, .4]), 3)      # 네 켜의 높이
    gap, who = rocks(rng, 7, wx, wy)
    tone = lev + (rng.random(64)[who] - .5) * .9 + .45 * clean(noise(rng, 26) + .5 * noise(rng, 50) > .22) - .45 * clean(noise(rng, 22) > .3)
    v = (tone - 1.5) * .055                        # 밝기(평균 색에서 몇 배)
    up, up2, up3 = (np.roll(lev, k, 0) for k in (1, 2, 3))
    v[up > lev] -= .2; v[(up2 > lev) & (up <= lev)] -= .12; v[(up3 > lev) & (up2 <= lev) & (up <= lev)] -= .07      # 높은 켜가 드리우는 그늘
    v[up < lev] += .13; v[(np.roll(lev, 1, 1) < lev) & (up >= lev)] += .06; v[np.roll(lev, -1, 0) < lev] += .03      # 높은 켜의 모서리 빛
    crack = (gap < 2.2) & (noise(rng, 7) > -.12) & (up >= lev); v[crack] = -.27; v[np.roll(crack, 1, 0) & ~crack] += .1
    v = np.round(v / .05) * .05                    # 색 수를 줄인다
    t = np.clip(c * (1 + v[..., None]) + np.clip(-v, 0, .3)[..., None] * np.array([-10, -2, 14], np.float32), 0, 255).astype(np.uint8)      # 그늘은 살짝 푸르게
    save(t, f"{ART}den/{EN[i]}/floor.png"); return t.reshape(-1, 3).mean(0)
def floors():
    """바닥만 다시 만들고 dendata.lua의 바닥 색만 고친다"""
    path = "PaljakiwiLove/src/view/dendata.lua"; text = open(path, encoding="utf-8", newline="").read(); mean = iter([ground(i) for i in range(12)])
    text = re.sub(r"floor = \{[^}]*\}", lambda _: "floor = { " + ", ".join("%.3f" % (v / 255) for v in next(mean)) + " }", text); open(path, "w", encoding="utf-8", newline="").write(text)
def pond():
    S = "연못-버림"                                   # 두 장 가운데 물결과 연꽃이 더 고운 첫 장을 쓴다
    a = read(S)[6:506, 6:506]; base = np.median(a.reshape(-1, 3), 0); v = (cv2.GaussianBlur(a, (0, 0), 1.5) - base).mean(-1)      # 물결의 밝기만 가져와 사용자 그림의 하늘색에 입힌다
    v = loop(loop(v, 40, 0), 40, 1); v = cv2.resize(v.astype(np.float32), (512, 512), interpolation=cv2.INTER_CUBIC)
    c = np.zeros((512, 512, 3), np.uint8); c[:] = (132, 204, 234); c[v > 4] = (143, 211, 238); c[v > 11] = (160, 220, 243); c[v < -5] = (121, 196, 229); Image.fromarray(c).save("ArtConcepts/2027-01-01_중간픽셀/원본-1px/ground/pond.png")
    for i, (a, m) in enumerate(pieces(S, 3, 2, True)[1:]): save(small(a, m, LOTUS[i] / a.shape[1], 20), f"{ART}field/water-lotus{i + 1}.png")
LOTUS = (48, 58, 44, 46, 32)                       # 연꽃 다섯의 너비(칸)
if __name__ == "__main__": (pond if "연못" in sys.argv else floors if "바닥" in sys.argv else main)()
