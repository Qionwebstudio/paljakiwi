# VfxSmith 공격 이펙트(MIT)를 게임 그림체로 바꿔 모은다: 고른 장면만, 번진 빛·연기를 지우고(반투명 없음), 색 수를 줄이고, 오행 색·짙은 테두리를 입힌다.
#   python tools/art/vfx_sheet.py [확인용.png]      (저장소 루트에서)
# 원본: ArtConcepts/2027-01-02_공격이펙트/원본/   결과: PaljakiwiLove/assets/art/fx/vfx-<쪽>.png · PaljakiwiLove/src/view/vfxdata.lua(장면 자리표)
import json, sys
import numpy as np, cv2
from PIL import Image
SRC, OUT, LUA = "ArtConcepts/2027-01-02_공격이펙트/원본/", "PaljakiwiLove/assets/art/fx/", "PaljakiwiLove/src/view/vfxdata.lua"
PAGE = 2048
RAMP = dict(fire=[(112, 26, 26), (232, 77, 51), (255, 148, 51), (255, 219, 92), (255, 250, 209)], gold=[(128, 82, 24), (207, 146, 42), (246, 196, 74), (255, 227, 122), (255, 252, 214)],
            green=[(26, 74, 46), (51, 136, 78), (92, 199, 110), (154, 232, 122), (222, 255, 198)], stone=[(64, 61, 66), (108, 105, 106), (150, 147, 143), (196, 193, 186), (238, 235, 226)],
            amber=[(104, 62, 18), (214, 128, 30), (255, 178, 51), (255, 226, 112), (255, 250, 222)])
INK = dict(fire=(70, 18, 22), gold=(66, 40, 14), green=(20, 50, 34), stone=(24, 21, 30), amber=(56, 34, 16), water=(20, 38, 82))
def L(*a):                                             # 장면 번호: 수는 그대로, (처음, 끝, 간격)은 펼친다
    r = []
    for q in a: r += list(range(q[0], q[1] + 1, q[2])) if isinstance(q, tuple) else [q]
    return r
# 이름: 원본 · 장면 · fps · 기준점(땅·맞는 자리) · 테두리 · [바꿀 색(blue·warm·pink·all), 새 색] · 남길 네모 · 되풀이
E = {
    "wave": dict(src="wave-crash", f=L((22, 62, 2)), fps=24, at=(128, 86), ink="water", base=82),
    "icespike": dict(src="ice-spikes", f=L((9, 15, 1), 20, 30, 40, 46, (48, 64, 2)), fps=24, at=None, ink="water", box=(163, 20, 208, 112)),
    "icicle": dict(src="icicle-fall", f=L((24, 34, 1), (36, 52, 3)), fps=24, at=(76, 100), ink="water", box=(0, 29, 152, 120), drop=(5, 20)),
    "frost": dict(src="frost-nova", f=L((14, 24, 2), (27, 60, 5), (62, 78, 3)), fps=20, at=(144, 150), ink="water"),
    "lance": dict(src="ice-lance-throw", f=[29, 31, 33], fps=12, at="tip", ink="water", loop=1),
    "lancehit": dict(src="ice-lance-throw", f=L((38, 46, 1), (48, 60, 3), (64, 100, 6)), fps=20, at=(256, 60), ink="water", box=(190, 10, 310, 120)),
    "missile": dict(src="arcane-missiles-86294eef", f=[22], fps=12, at="tip", ink="water", box=(76, 42, 117, 62), loop=1),
    "missilehit": dict(src="arcane-missiles-86294eef", f=L(30, 33, 34, (36, 46, 2)), fps=24, at=(178, 62), ink="water", box=(157, 20, 226, 110)),
    "portal": dict(src="portal-86294eef", f=L((0, 66, 6)), fps=12, at=(76, 106), ink="water", loop=1),
    "arrow": dict(src="arrow-shot", f=[20, 23], fps=12, at="tip", ink="green", to=[("all", "green")], loop=1),
    "arrowhit": dict(src="arrow-shot", f=L((25, 34, 1)), fps=30, at=(213, 36), ink="green", to=[("all", "green")]),
    "thorns": dict(src="thorns", f=L((4, 18, 2), 21, 26, 34, 44, 54, (58, 70, 3)), fps=24, at=(128, 78), ink="green"),
    "heal": dict(src="heal-aoe", f=L((8, 20, 2), (23, 50, 4), 56), fps=20, at=(128, 104), ink="green"),
    "clawG": dict(src="claw-swipe", f=L((1, 10, 1), 12, 14), fps=30, at="mid", ink="green", to=[("all", "green")]),
    "clawY": dict(src="claw-swipe", f=L((1, 10, 1), 12, 14), fps=30, at="mid", ink="gold", to=[("all", "gold")]),
    "clawS": dict(src="claw-swipe", f=L((1, 10, 1), 12, 14), fps=30, at="mid", ink="stone", to=[("all", "amber")]),
    "slashF": dict(src="sword-slash", f=L((1, 9, 1), 11), fps=30, at=(72, 62), ink="fire", to=[("blue", "fire")]),
    "slashY": dict(src="sword-slash", f=L((1, 9, 1), 11), fps=30, at=(72, 62), ink="gold", to=[("all", "gold")]),
    # 말 왕 불칼 베기(2027-01-02 사용자 요청 "더 크고 멋있게"): 같은 세 번 베기를 2.1배 칸으로 키우고, 기준점을 마지막 내려치기의 땅 고리 한가운데(몬스터 발밑)로
    "blaze": dict(src="sword-combo", f=[2, 4, 6, 7, 17, 18, 20, 22, 39, 40, 41, 42, 43, 44, 45, 46, 48, 50], fps=30, at=(123, 131), ink="fire", to=[("all", "fire")], zoom=2.1),
    "fissure": dict(make="fissure", f=list(range(12)), fps=12, at=(95, 52), ink="fire"),      # 그 발밑에서 갈라지는 땅(이 파일이 그린다)
    "comboY": dict(src="sword-combo", f=L((1, 7, 1), 9, (15, 26, 1), (38, 50, 1)), fps=36, at=(123, 131), ink="gold", to=[("all", "gold")]),
    "dash": dict(src="dash-strike", f=L((6, 17, 1)), fps=24, at=(233, 108), ink="fire", to=[("blue", "fire")]),
    "breath": dict(src="fire-breath", f=L((0, 44, 2)), fps=15, at=(12, 72), ink="fire", loop=1),
    "thrower": dict(src="flamethrower", f=L((0, 20, 2), (34, 46, 2)), fps=15, at=(30, 60), ink="fire", loop=1),
    "fireball": dict(src="fireball", f=L((0, 32, 4)), fps=15, at=(112, 28), ink="fire", loop=1),
    "firering": dict(src="fire-ring", f=L((10, 24, 2), (27, 60, 4)), fps=24, at=(112, 92), ink="fire"),
    "pillar": dict(src="flame-pillar", f=L((14, 26, 2), (29, 74, 4), 80), fps=24, at=(92, 232), ink="fire"),
    "tornado": dict(src="fire-tornado", f=L((0, 56, 4)), fps=15, at=(60, 136), ink="fire", loop=1),
    "meteor": dict(src="meteor-call", f=L((46, 60, 2)), fps=20, at=(262, 212), ink="fire", box=(120, 0, 380, 240), cut=(0, 150, 180, 240)),
    "meteorhit": dict(src="meteor-call", f=L((62, 70, 1), (72, 90, 3)), fps=24, at=(262, 212), ink="fire", box=(160, 110, 380, 240)),
    "stone": dict(src="earth-spike", f=L((8, 16, 1), 19, 24, 31, 38, 45, (52, 76, 3)), fps=24, at=(136, 132), ink="stone", to=[("warm", "stone")]),
    "rockhit": dict(src="boulder", f=L((15, 24, 1), (26, 44, 3)), fps=24, at=(150, 104), ink="stone", to=[("warm", "stone")]),
    "bolt": dict(src="lightning-call", f=L((20, 30, 1), (32, 54, 3)), fps=24, at=(172, 231), ink="amber", to=[("blue", "amber")]),
    "smite": dict(src="holy-smite", f=L((12, 22, 1), (24, 54, 4)), fps=24, at=(160, 151), ink="gold"),
    "thunder": dict(src="thunderclap-53df1a37", f=L((2, 12, 1), (14, 28, 2)), fps=24, at=(144, 124), ink="gold", to=[("blue", "gold")]),
}
def cells(n):
    p = json.load(open(SRC + n + ".json", encoding="utf-8"))["meta"]["pixelfx"]; a = np.asarray(Image.open(SRC + n + ".png").convert("RGBA")); w, h = p["frameSize"]; c = p["columns"]
    return lambda i: a[i // c * h:i // c * h + h, i % c * w:i % c * w + w].copy()
def hue(rgb):
    q = cv2.cvtColor(rgb.astype(np.float32)[None] / 255, cv2.COLOR_RGB2HSV)[0]; return q[:, 0], q[:, 1], q[:, 2]
def recolor(col, rules):
    """색표(k개)의 색을 밝기에 맞는 새 색으로"""
    col = col.copy(); h, s, v = hue(col); lum = col @ np.array([.3, .59, .11])
    for what, to in rules:
        m = dict(all=np.ones(len(col), bool), blue=(h > 165) & (h < 265) & (s > .1), pink=((h > 290) | (h < 14)) & (s > .2) & (col[:, 2] > col[:, 1] + 12), warm=((h < 62) | (h > 330)) & (s > .12))[what]
        r = np.array(RAMP[to], float); lo, hi = (26, 190) if to == "stone" else (40, 236); pos = np.clip((lum - lo) / (hi - lo), 0, 1) * (len(r) - 1); i = np.round(pos).astype(int)
        col[m] = r[i[m]]
    return col
def fissure():
    """땅이 갈라지는 장면 열둘: 1~3 쩍 벌어짐 · 4~7 속이 벌겋게 달아오름 · 8~12 식으며 가늘어짐. 납작하게(세로 .5배) 땅에 눕힌다"""
    W, H, S = 190, 104, 4; rng = np.random.default_rng(11); arms = []
    for k in range(9):                                 # 큰 금 아홉 갈래와 잔금
        a = k * 2 * np.pi / 9 + rng.uniform(-.16, .16); L = rng.uniform(58, 88); p = [(0., 0.)]; b = a; n = 7
        for i in range(n): b = a + rng.uniform(-.55, .55); p.append((p[-1][0] + np.cos(b) * L / n, p[-1][1] + np.sin(b) * L / n))
        arms.append((p, 11, 0))
        for i in (2, 4): c = b + rng.choice([-1, 1]) * rng.uniform(.7, 1.1); q = p[i]; arms.append(([q, (q[0] + np.cos(c) * 9, q[1] + np.sin(c) * 9), (q[0] + np.cos(c + .4) * 17, q[1] + np.sin(c + .4) * 17)], 5, i / n))
    def layer(reach, wide):                            # reach: 금이 뻗은 만큼, wide: 벌어진 너비
        m = np.zeros((H * S, W * S), np.uint8)
        for p, w, start in arms:
            n = len(p) - 1
            for i in range(n):
                t = start + (1 - start) * i / n
                if t > reach: break
                th = w * wide * (1 - .8 * t)
                if th < .5: continue
                x0, y0, x1, y1 = [int(round(v * S)) for v in (p[i][0] + W / 2, p[i][1] * .5 + H / 2, p[i + 1][0] + W / 2, p[i + 1][1] * .5 + H / 2)]
                cv2.line(m, (x0, y0), (x1, y1), 255, max(1, int(th * S)))
        if wide > .2: cv2.ellipse(m, (W * S // 2, H * S // 2), (int(21 * wide * S * min(1, reach * 2)), int(10.5 * wide * S * min(1, reach * 2))), 0, 0, 360, 255, -1)
        return cv2.resize(m, (W, H), interpolation=cv2.INTER_AREA) > 110
    dark, deep, red, orange, yellow, white = (44, 20, 22), (112, 26, 26), (196, 52, 36), (246, 128, 44), (255, 212, 88), (255, 250, 214)
    plan = [(.35, 1, 3), (.75, 1.1, 3), (1, 1.15, 3), (1, 1.1, 3), (1, 1.05, 2), (1, 1.1, 3), (1, 1, 2), (1, .95, 1), (1, .85, 1), (1, .72, 0), (1, .55, 0), (1, .36, 0)]
    out = []
    for reach, wide, hot in plan:
        a = np.zeros((H, W, 4), np.uint8)
        lip = np.roll(layer(reach, wide * 1.15), 1, 0)                   # 아래쪽 벽: 벌어진 깊이
        cols = [(1, dark), (.72, deep), (.5, red), (.34, orange), (.2, yellow)] if hot > 1 else [(1, dark), (.66, deep), (.42, red), (.2, orange)] if hot == 1 else [(1, dark), (.5, deep)]
        if hot > 2: cols = cols[:3] + [(.42, orange), (.3, yellow), (.16, white)]
        a[lip] = (*deep, 255)
        for w, c in cols: a[layer(reach, wide * w)] = (*c, 255)
        out.append(a)
    return out
def convert(e):
    if "make" in e:                                    # 이 파일이 직접 그린 것: 색은 그대로, 여백만 자른다
        res = []
        for b in globals()[e["make"]]():
            ys, xs = np.nonzero(b[..., 3]); x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
            res.append((b[y0:y1, x0:x1], e["at"][0] - x0, e["at"][1] - y0))
        return res
    get = cells(e["src"]); fr = [get(i) for i in e["f"]]
    for a in fr:
        a[..., 3] = np.where(a[..., 3] >= 246, 255, 0)
        if "cut" in e: x0, y0, x1, y1 = e["cut"]; a[y0:y1, x0:x1] = 0
        if "box" in e: x0, y0, x1, y1 = e["box"]; m = np.zeros(a.shape[:2], bool); m[y0:y1, x0:x1] = 1; a[~m] = 0
        if "base" in e:                                # 물결 밑에 길게 깔린 줄은 물결 너비만큼만
            xs = np.nonzero((a[:e["base"], :, 3] > 0).sum(0) > 2)[0]; l, r = (xs.min() - 6, xs.max() + 7) if len(xs) else (0, 0); a[e["base"]:, :max(0, l)] = 0; a[e["base"]:, max(0, r):] = 0
        # 연기(색 없는 어두운 덩이)와 외톨이 점은 지운다
        n, lab, st, _ = cv2.connectedComponentsWithStats((a[..., 3] > 0).astype(np.uint8), connectivity=8)
        for i in range(1, n):
            if st[i, 4] < 2: a[lab == i] = 0
        a[a[..., 3] == 0] = 0
    if "zoom" in e:                                    # 칸 수를 늘려 크게: 부드럽게 키운 뒤 다시 또렷한 칸으로
        z = e["zoom"]; big_ = []
        for a in fr:
            f = a.astype(np.float32) / 255; f[..., :3] *= f[..., 3:]
            g = cv2.resize(f, None, fx=z, fy=z, interpolation=cv2.INTER_CUBIC); m = g[..., 3] >= .5
            b = np.zeros(g.shape, np.uint8); b[m, :3] = np.clip(g[m, :3] / g[m, 3:], 0, 1) * 255; b[m, 3] = 255; big_.append(b)
        fr = big_; e = dict(e, at=(round(e["at"][0] * z), round(e["at"][1] * z)))
    px = np.concatenate([a[a[..., 3] > 0][:, :3] for a in fr]).astype(np.float32)
    k = min(14, len(np.unique(px, axis=0))); cv2.setRNGSeed(3); rng = np.random.default_rng(2)
    _, _, c = cv2.kmeans(px[rng.choice(len(px), min(50000, len(px)), False)], k, None, (3, 30, .5), 2, cv2.KMEANS_PP_CENTERS)
    new = recolor(c, e.get("to", [])); ink = INK[e["ink"]]; out = []
    for a in fr:
        m = a[..., 3] > 0; idx = ((a[..., :3].astype(np.float32)[:, :, None] - c[None, None]) ** 2).sum(-1).argmin(-1)
        b = np.zeros_like(a); b[m, :3] = np.round(new[idx[m]]); b[m, 3] = 255
        b = np.pad(b, ((1, 1), (1, 1), (0, 0))); m = b[..., 3] > 0
        n, lab, st, _ = cv2.connectedComponentsWithStats(m.astype(np.uint8), connectivity=8)
        big = np.isin(lab, [i for i in range(1, n) if st[i, 4] >= 9])         # 덩이만 테두리(작은 불티는 그대로)
        rim = cv2.dilate(big.astype(np.uint8), np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]], np.uint8)).astype(bool) & ~m
        b[rim] = (*ink, 255); out.append(b)
    at = e["at"]
    res = []
    for i, b in enumerate(out):
        ys, xs = np.nonzero(b[..., 3])
        if len(xs) == 0: res.append((None, 0, 0)); continue
        x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        if at == "tip":                                # 날아가는 것: 가장 큰 덩이만, 기준점은 앞쪽(오른쪽) 가운데
            n, lab, st, _ = cv2.connectedComponentsWithStats((b[..., 3] > 0).astype(np.uint8), connectivity=8); q = 1 + int(st[1:, 4].argmax()); x0, y0, w, h = st[q, :4]; x1, y1 = x0 + w, y0 + h; b = np.where((lab == q)[..., None], b, 0); px_, py_ = x1 - w * .25, (y0 + y1) / 2
        elif at == "mid": ref = out[min(7, len(out) - 1)]; ry, rx = np.nonzero(ref[..., 3]); px_, py_ = np.median(rx), np.median(ry)
        elif at is None: bx = e["box"]; px_, py_ = (bx[0] + bx[2]) / 2 + 1, 96 + 1
        else: px_, py_ = at[0] + 1, at[1] + 1
        up = (e["drop"][0] - i) * e["drop"][1] if "drop" in e and i < e["drop"][0] else 0
        res.append((b[y0:y1, x0:x1], int(round(px_ - x0)), int(round(py_ - y0 + up))))
    return res
def main(show=None):
    pages, recs = [], {}
    items = [(n, i, *r) for n, e in E.items() for i, r in enumerate(convert(e))]
    shelf = []                                         # 키 큰 것부터 선반에 쌓는다
    for n, i, im, ox, oy in sorted(items, key=lambda q: -(q[2].shape[0] if q[2] is not None else 0)):
        if im is None: recs[n, i] = (1, 0, 0, 1, 1, 0, 0); continue
        h, w = im.shape[:2]
        for s in shelf:
            if s[3] + w + 1 <= PAGE and h <= s[2]: break
        else:
            for pg in range(len(pages) + 1):
                if pg == len(pages): pages.append([0, np.zeros((PAGE, PAGE, 4), np.uint8)])
                if pages[pg][0] + h + 1 <= PAGE: break
            s = [pg, pages[pg][0], h, 0]; pages[pg][0] += h + 1; shelf.append(s)
        pages[s[0]][1][s[1]:s[1] + h, s[3]:s[3] + w] = im; recs[n, i] = (s[0] + 1, s[3], s[1], w, h, ox, oy); s[3] += w + 1
    for k, (used, a) in enumerate(pages): Image.fromarray(a[:used]).save(f"{OUT}vfx-{k + 1}.png", optimize=True); print("쪽", k + 1, used)
    with open(LUA, "w", encoding="utf-8", newline="\n") as f:
        f.write("-- tools/art/vfx_sheet.py가 만든 파일. 손으로 고치지 않는다. 장면 = { 쪽, x, y, 너비, 높이, 기준점 x, 기준점 y }\nreturn { pages = %d,\n" % len(pages))
        for n, e in E.items(): f.write("  %s = { fps = %d%s, %s },\n" % (n, e["fps"], ", loop = true" if e.get("loop") else "", ", ".join("{ %s }" % ", ".join(map(str, recs[n, i])) for i in range(len(e["f"])))))
        f.write("}\n")
    if show:
        rows = []
        for n, e in E.items():
            fr = [recs[n, i] for i in range(len(e["f"]))]; pick = [fr[round(k * (len(fr) - 1) / 8)] for k in range(9)] if len(fr) > 9 else fr
            l, r, t, b = (max(q) for q in zip(*[(max(0, q[5]), max(1, q[3] - q[5]), max(0, q[6]), max(1, q[4] - q[6])) for q in fr])); w, h = l + r + 4, t + b + 4; r_ = np.zeros((h, w * len(pick), 4), np.uint8); r_[...] = (104, 146, 84, 255)
            for k, (pg, x, y, fw, fh, ox, oy) in enumerate(pick):
                s = pages[pg - 1][1][y:y + fh, x:x + fw]; yy, xx = 2 + t - oy, k * w + 2 + l - ox; d = r_[yy:yy + fh, xx:xx + fw]; d[s[..., 3] > 0] = s[s[..., 3] > 0]; r_[2 + t, k * w + 2 + l] = (255, 0, 0, 255)
            rows.append((n, r_))
        import pickle; pickle.dump(rows, open(show, "wb"))
if __name__ == "__main__": main(*sys.argv[1:])
