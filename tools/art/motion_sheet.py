# 걷기·공격 동작 시트(코덱스, 가로 4 × 세로 2: 걷기 1~4 · 공격 1~4)를 게임용 픽셀 띠로 바꾼다.
#   python tools/art/motion_sheet.py [--show 확인용폴더] [동물단계 …]      (저장소 루트에서)
#   python tools/art/motion_sheet.py 둘째 [동물단계 …]      둘째 공격 네 장면(2027-01-02): ArtConcepts/2027-01-02_공격동작둘/원본/<윗줄>-<아랫줄>.png(한 장에 두 마리) → motion/<단계>/<이름>-2.png
#   호랑이·토끼·소 영수와 용 왕의 걷기는 다시 받은 시트(WALK, ArtConcepts/2027-01-02_걷기다시/)를 쓴다
# 원본: ArtConcepts/2027-01-02_걷기공격동작/원본/<동물><단계>.png   기준: 게임의 지금 그림(assets/art/<단계>/<이름>.png)과 그 고화질(최종/)
# 결과: PaljakiwiLove/assets/art/motion/<단계>/<이름>.png      8장면 한 줄(대장·몬스터, 한 칸 = 화면 1px. 2027-01-02부터 FINE = 2배로 촘촘하게). 칸 너비 = 그림 너비 / 8, 기준점 = 칸 가로 가운데 · 아래에서 UNDER칸 위가 발끝
#       PaljakiwiLove/assets/art/motion/pal-<단계>/<이름>.png  부하용(몸 넓이 1500칸, art.lua Art.sized와 같은 방법. 발끝은 아래에서 PAL_UNDER칸 위)
# 지키는 것: 서 있는 그림과 같은 색표·같은 몸 크기·같은 외곽선. 얼굴이 덜 깜빡이게 칸을 나누는 자리(반 칸)를 서 있는 그림과 가장 닮게 고른다.
import os, sys
import numpy as np, cv2
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from zodiac_pixel import NAMES, DIRS, FINE
TWO, AGAIN_WALK = "ArtConcepts/2027-01-02_공격동작둘/원본/", "ArtConcepts/2027-01-02_걷기다시/원본/"      # 둘째 공격 시트 · 다시 받은 걷기 시트
WALK = {"호랑이4": ("호랑이4-토끼4", 0), "토끼4": ("호랑이4-토끼4", 1), "소4": ("소4-소4둘", 0), "용3": ("용3-용3둘", 1)}              # 걷기를 바꾼 동물(시트, 줄)
SRC, HI, ART = "ArtConcepts/2027-01-02_걷기공격동작/원본/", "ArtConcepts/2027-01-01_12동물새디자인/최종/", "PaljakiwiLove/assets/art/"
UNDER, PAL_UNDER, PAL_AREA = 6 * FINE, 10, 1500
FLY = {"소4", "용4", "원숭이4", "돼지4"}          # 공중에 뜬 영수: 발끝이 아니라 몸통 높이를 맞춘다
ORDER = {"용3": (0, 1, 2, 1)}                       # 다시 받은 걷기 시트에서 쓸 장면의 차례. 용 왕은 꼬리가 위 → 뒤 → 아래 → 뒤로 오간다(넷째 그림은 뒷다리 자세가 달라 안 쓴다)
LIFT = {"용3": 26}                                 # 서거나 때릴 때는 땅에 앉고 움직일 때만 떠서 나는 동물: 걷기 네 장면을 몸통 높이로 맞추고 이만큼(칸) 띄운다
GROW = {"뱀4": .93, "양3": 1.07}                                          # 둘째 공격의 크기를 눈으로 보고 고친 배율(이름: 배)
ALONE = {"닭2"}                                     # 둘째 공격 시트에 날아가는 것까지 그려진 동물: 몸에서 떨어진 조각을 버린다
AGAIN = {"쥐2": ("쥐2다시-쥐2다시둘", 0)}            # 다시 받은 둘째 공격(시트, 줄)
MIRROR = {}                                        # 이름: 뒤집을 장면(오른쪽을 보게 그려진 것)
def read(p): return np.asarray(Image.open(p).convert("RGBA")).copy()
def key(a):
    """한 가지 색 배경(초록·자홍)을 지운다. 진한 배경에서 번진 가장자리까지만 먹어 들어가 분홍 꽃 같은 몸 색은 남긴다"""
    r, g, b = (a[..., i].astype(int) for i in range(3)); c = a[4, 4, :3].astype(int)
    m = g - np.maximum(r, b) if c[1] > c[0] else np.minimum(r, b) - g
    bg, soft = (m > 120).astype(np.uint8), m > 36
    for _ in range(5): bg = (cv2.dilate(bg, np.ones((3, 3), np.uint8)) > 0) & (soft | (bg > 0)); bg = bg.astype(np.uint8)
    solid = bg == 0
    out = a[..., :3].astype(int)                    # 남은 가장자리의 물든 빛을 뺀다
    edge = solid & (cv2.dilate(bg, np.ones((5, 5), np.uint8)) > 0) & (m > 8)
    if c[1] > c[0]: out[..., 1][edge] = np.maximum(r, b)[edge]
    else: out[..., 0][edge] = np.minimum(r, g)[edge]; out[..., 2][edge] = np.minimum(b, g)[edge]
    return out.astype(np.uint8), solid
def frames(name, folder=SRC, alone=-1):
    """시트를 여덟 장면으로: 가장 큰 덩어리 여덟이 몸, 떨어진 조각(잎·구슬·물방울)은 가장 가까운 몸에 붙인다"""
    rgb, solid = key(read(folder + name + ".png"))
    n, lab, st, _ = cv2.connectedComponentsWithStats(solid.astype(np.uint8), connectivity=8)
    big = sorted(range(1, n), key=lambda i: -st[i, 4])[:8]
    assert len(big) == 8 and st[big[7], 4] > st[big[0], 4] * .3, f"{name}: 몸이 여덟이 아니다 {[int(st[i, 4]) for i in big]}"
    mid = lambda i: (st[i, 0] + st[i, 2] / 2, st[i, 1] + st[i, 3] / 2)
    big.sort(key=lambda i: mid(i)[1]); big = sorted(big[:4], key=lambda i: mid(i)[0]) + sorted(big[4:], key=lambda i: mid(i)[0])
    own = {i: k for k, i in enumerate(big)}
    for i in range(1, n):
        if i in own or st[i, 4] < 30: continue
        x, y = mid(i)
        near = min(range(8), key=lambda k: np.hypot(max(st[big[k], 0] - x, 0, x - st[big[k], 0] - st[big[k], 2]), max(st[big[k], 1] - y, 0, y - st[big[k], 1] - st[big[k], 3])))
        if near // 4 != alone: own[i] = near
    table = np.full(n, -1); table[list(own)] = list(own.values()); who = table[lab]
    res = []
    for k in range(8):
        m = who == k; ys, xs = np.nonzero(m); x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        im, mm = rgb[y0:y1, x0:x1], m[y0:y1, x0:x1]
        res.append([im, mm, x0, y0])
    return res
def swirl(fr):
    """토끼 영수: 다시 받은 걷기 시트에 빠진 허벅지의 소용돌이 무늬를 기준 그림에서 옮겨 그린다. 팔이 몸 옆에 내려온 장면(2·4)은 손에 가려 안 보인다"""
    b = Image.open(HI + "토끼4.png").convert("RGBA"); b = b.crop(b.getbbox())
    for k, top in ((0, .75), (2, .668)):
        im, m = fr[k][0], fr[k][1]; h, w = m.shape; q = np.asarray(b.resize((round(b.width * h / b.height), h), Image.LANCZOS)).astype(int)[:, :w, :3]; q = np.pad(q, ((0, 0), (0, w - q.shape[1]), (0, 0)))
        box = np.zeros((h, w), bool); box[int(h * .668):int(h * .825), int(h * .467):int(h * .605)] = True
        n, lab, st, _ = cv2.connectedComponentsWithStats((box & (q[..., 2] > 120) & (q[..., 0] > 195)).astype(np.uint8), connectivity=8); cream = (lab == 1 + st[1:, 4].argmax()) & m & (np.arange(h)[:, None] > h * top)
        c = im.astype(int); hand = (c.min(-1) > 150) & (np.arange(h)[:, None] < h * .78) if k == 0 else np.zeros((h, w), bool); hand = cv2.dilate(hand.astype(np.uint8), np.ones((9, 9), np.uint8)) > 0
        if k == 2: clean = cv2.dilate(cream.astype(np.uint8), np.ones((15, 15), np.uint8)) > 0; clean &= box & m & (c.min(-1) > 60); im[clean] = np.median(c[box & m & (c[..., 2] < 90) & (c[..., 1] > 150)], 0)      # 시트에 있던 밝은 얼룩을 몸 색으로 메운 뒤 그린다
        im[cream & ~hand] = q[cream & ~hand].clip(0, 255)
# 쥐 영수가 물방울을 놓는 순간(때림 장면): 손에 남은 작은 물방울을 지운다. 물방울은 게임이 앞으로 날린다(2027-01-02 사용자 요청). 상자 = 장면 안의 가로·세로 자리(0~1)
LOOSE = {("쥐4", False): (6, (0, .45, .12, .63)), ("쥐4", True): (6, (0, .66, .16, .9))}
def let_go(f, box):
    im, m = f[0], f[1]; h, w = m.shape; x0, y0, x1, y1 = int(w * box[0]), int(h * box[1]), int(w * box[2]), int(h * box[3]); where = np.zeros((h, w), bool); where[y0:y1, x0:x1] = True; c = im.astype(int)
    def big(a): n, lab, st, _ = cv2.connectedComponentsWithStats(a.astype(np.uint8), connectivity=8); return lab == 1 + st[1:, 4].argmax()
    wide = np.zeros((h, w), bool); wide[y0:y1, x0:x1 + 30] = True
    hand = big(wide & m & (c.min(-1) > 205) & (c[..., 0] >= c[..., 2] + 4)); keep = cv2.dilate(hand.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (11, 11))) > 0
    drop = big(where & m & ((c[..., 2] > 120) & (c[..., 1] > 100) & (c[..., 0] < 130) | (c[..., 0] > 190) & (c[..., 1] > 180) & (c[..., 2] < 130)))
    drop = cv2.morphologyEx(np.pad(drop, 20).astype(np.uint8), cv2.MORPH_CLOSE, np.ones((15, 15), np.uint8))[20:-20, 20:-20]; drop = cv2.dilate(drop, np.ones((11, 11), np.uint8)) > 0
    im[drop & keep & ~hand] = (8, 14, 26); m[drop & ~keep & (np.arange(w) < x1 + 6)] = False
def core(m):
    """몸의 가운데: 두꺼운 곳일수록 무겁게(꼬리·무기는 거의 안 친다)"""
    d = cv2.distanceTransform(np.pad(m, 1).astype(np.uint8), cv2.DIST_L2, 5)[1:-1, 1:-1] ** 2
    return (d.sum(0) * (np.arange(m.shape[1]) + .5)).sum() / d.sum(), (d.sum(1) * (np.arange(m.shape[0]) + .5)).sum() / d.sum()
def lab_of(c): return cv2.cvtColor(np.asarray(c, np.float32).reshape(1, -1, 3) / 255, cv2.COLOR_RGB2LAB)[0]
def shrink(idx, m, k, fx, fy, pal, dark, ink):
    """k배로 줄여 칸마다 가장 넓은 색을 고른다(zodiac_pixel과 같은 방법). fx·fy = 칸을 나누는 자리(0~1칸)"""
    h, w = m.shape; W, H = int(np.ceil(w * k + 1)) + 1, int(np.ceil(h * k + 1)) + 1
    T = np.float32([[k, 0, fx + .5 * k - .5], [0, k, fy + .5 * k - .5]])
    s = 4                                            # 4배로 옮겨 그린 뒤 평균: 넓이 비율이 정확하다
    def area(x): return cv2.resize(cv2.warpAffine(x, np.float32([[k * s, 0, fx * s + .5 * k * s - .5], [0, k * s, fy * s + .5 * k * s - .5]]), (W * s, H * s), flags=cv2.INTER_AREA if k * s < .5 else cv2.INTER_LINEAR), (W, H), interpolation=cv2.INTER_AREA)
    if k * s < .8: b = max(1, int(round(.5 / (k * s)))) * 2 + 1; blur = lambda x: cv2.blur(x, (b, b))
    else: blur = lambda x: x
    cover = area(blur(m.astype(np.float32))); vote = np.stack([area(blur(((idx == i) & m).astype(np.float32))) for i in range(len(pal))])
    on = cover > .5
    inkv = vote[dark].sum(0) / np.maximum(cover, 1e-6)
    p = np.pad(on, 1); rim = on & ~(p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:])
    deep = np.pad(on & ~rim, 1); near = on & ~rim & ~(deep[:-2, 1:-1] & deep[2:, 1:-1] & deep[1:-1, :-2] & deep[1:-1, 2:])
    line = on & ((inkv > .5) | rim & (inkv > .22) | near & (inkv > .3)); light = vote.copy(); light[dark] = 0
    up = np.pad(inkv, 1); ridge = (inkv >= np.maximum(up[:-2, 1:-1], up[2:, 1:-1])) | (inkv >= np.maximum(up[1:-1, :-2], up[1:-1, 2:]))
    line |= on & ~line & (inkv > .34) & ridge
    pick = light.argmax(0); pick[line | (light.max(0) < 1e-4)] = ink; pick[~on] = -1
    return pick
def match(a, b, reach=3):
    """a를 b에 겹칠 때 같은 색 칸이 가장 많은 자리와 그 수. a·b = 같은 크기의 색 번호 판(-1 = 빈 곳). 두 칸씩 훑고 한 칸씩 다듬는다"""
    R = reach * FINE; ys, xs = np.nonzero(b >= 0); y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1; part = b[y0:y1, x0:x1]; on = part >= 0
    def at(dx, dy): return int(((a[y0 - dy:y1 - dy, x0 - dx:x1 - dx] == part) & on).sum()), dx, dy
    best = max((at(dx, dy) for dy in range(-R, R + 1, FINE) for dx in range(-R, R + 1, FINE)), key=lambda t: t[0])
    return max((at(best[1] + dx, best[2] + dy) for dy in (-1, 0, 1) for dx in (-1, 0, 1)), key=lambda t: t[0])
def pal_strip(strip, cw, foot, base):
    """부하용으로 줄이기: art.lua Art.sized와 같다(키울 때는 Scale2x 먼저, 그다음 평균에 가장 가까운 원래 색)"""
    bh, bw = base.shape[:2]; on = base[..., 3] > 128; ys, xs = np.nonzero(on); cx, fy = (xs.min() + xs.max() + 1) // 2, ys.max() + 1; s = (PAL_AREA / on.sum()) ** .5
    def twice(a):
        p = np.pad(a.astype(int), ((1, 1), (1, 1), (0, 0))); v = np.where(p[..., 3] > 128, p[..., 0] * 65536 + p[..., 1] * 256 + p[..., 2], -1); c, u, d, l, r = v[1:-1, 1:-1], v[:-2, 1:-1], v[2:, 1:-1], v[1:-1, :-2], v[1:-1, 2:]
        o = np.empty((a.shape[0] * 2, a.shape[1] * 2), int)
        o[::2, ::2] = np.where((l == u) & (l != d) & (u != r), u, c); o[::2, 1::2] = np.where((u == r) & (u != l) & (r != d), r, c)
        o[1::2, ::2] = np.where((d == l) & (d != r) & (l != u), l, c); o[1::2, 1::2] = np.where((r == d) & (r != u) & (d != l), d, c); return o
    def code(a): a = a.astype(int); return np.where(a[..., 3] > 128, a[..., 0] * 65536 + a[..., 1] * 256 + a[..., 2], -1)
    sc = 2 if s > 1 else 1; v = twice(strip) if sc == 2 else code(strip); s /= sc; k = 1 / s
    ax, ay = np.floor(cx * sc * s + .5), np.ceil(fy * sc * s); ox, oy = ax * k - cx * sc, ay * k - fy * sc      # 서 있는 부하 그림과 같은 칸 자리
    half, up, dn = int(np.ceil(cw / 2 * sc * s)) + 1, int(np.ceil(foot * sc * s)) + 1, PAL_UNDER
    many = strip.shape[1] // cw; out = np.zeros((up + dn, half * 2 * many, 4), np.uint8); colors = np.unique(v[v >= 0]); pal = np.stack([colors >> 16, colors >> 8 & 255, colors & 255], 1).astype(float)
    R = np.where(v >= 0, v >> 16, 0), np.where(v >= 0, v >> 8 & 255, 0), np.where(v >= 0, v & 255, 0), (v >= 0).astype(float)
    S = [np.pad(c.astype(float), ((1, 0), (1, 0))).cumsum(0).cumsum(1) for c in R]
    def integral(c, x0, x1, y0, y1):                 # 소수 자리까지 정확한 네모 합
        def at(y, x): y, x = np.clip(y, 0, c.shape[0] - 1.0001), np.clip(x, 0, c.shape[1] - 1.0001); i, j = np.floor(y).astype(int), np.floor(x).astype(int); f, g = y - i, x - j; return (c[i, j] * (1 - f) + c[i + 1, j] * f) * (1 - g) + (c[i, j + 1] * (1 - f) + c[i + 1, j + 1] * f) * g
        return at(y1, x1) - at(y0, x1) - at(y1, x0) + at(y0, x0)
    for f in range(many):
        X, Y = np.meshgrid(np.arange(half * 2), np.arange(up + dn)); L = f * cw * sc; cen = L + cw // 2 * sc
        x0, y0 = cen + ox + (X - half) * k, foot * sc + oy + (Y - up) * k; x1, y1 = x0 + k, y0 + k; lo, hi = L, L + cw * sc
        x0, x1 = np.clip(x0, lo, hi), np.clip(x1, lo, hi); q = [integral(c, x0, x1, y0, y1) for c in S]; full = q[3]; on = full >= k * k * .5
        mean = np.stack([c / np.maximum(full, 1e-6) for c in q[:3]], -1)[on]; near = ((mean[:, None] - pal[None]) ** 2).sum(-1).argmin(1)
        cell = out[:, f * half * 2:(f + 1) * half * 2]; cell[on, :3] = pal[near]; cell[on, 3] = 255
    return out
def speck(part):
    """초록 바탕이 갈기 틈에 남아 노랗게 바뀐 점(여섯 칸까지)을 둘레에서 가장 많은 색으로 메운다."""
    n, lab = cv2.connectedComponents(((part[..., 3] > 0) & (part[..., 0] > 200) & (part[..., 1] > 150) & (part[..., 2] < 60)).astype(np.uint8), connectivity=8)
    for i in range(1, n):
        on = lab == i
        if on.sum() > 6: continue
        ring = (cv2.dilate(on.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0) & ~on & (part[..., 3] > 0) & (part[..., :3].sum(-1) > 120)
        if ring.any(): c, k = np.unique(part[ring], axis=0, return_counts=True); part[on] = c[k.argmax()]
def convert(job):
    ko, t, second = job; name, en = f"{ko}{t + 1}", NAMES[ko]
    pair = next((f[:-4] for f in sorted(os.listdir(TWO)) if f.endswith(".png") and not f.endswith("버림.png") and name in f[:-4].split("-")), None) if second else None
    if not os.path.exists(SRC + name + ".png") or second and not pair: return name + " 없음"
    base = read(f"{ART}{DIRS[t]}/{en}.png"); on = base[..., 3] > 128
    n, lab, st, _ = cv2.connectedComponentsWithStats(on.astype(np.uint8), connectivity=8)
    if name == "토끼4": on = lab == 1 + st[1:, 4].argmax()                                              # 따로 나는 나비는 몸이 아니다(flutter.lua)
    ys, xs = np.nonzero(base[..., 3] > 128); bcx, bfoot = (xs.min() + xs.max() + 1) // 2, ys.max() + 1
    cols, cnt = np.unique(base[on][:, :3], axis=0, return_counts=True); pal = lab_of(cols); dark = pal[:, 0] < min(22, pal[:, 0].min() + 7); ink = int(np.nonzero(dark)[0][cnt[dark].argmax()])
    bidx = np.full(on.shape, -1); bidx[on] = ((base[on][:, None, :3].astype(int) - cols[None].astype(int)) ** 2).sum(-1).argmin(1)
    fr = frames(name)
    for k in MIRROR.get(name, ()): fr[k - 1][0], fr[k - 1][1] = fr[k - 1][0][:, ::-1], fr[k - 1][1][:, ::-1]
    size = lambda part: np.median([f[1].sum() for f in part])
    k = (on.sum() / size(fr[:4])) ** .5              # 걷는 네 장면의 몸 넓이 = 서 있는 그림의 몸 넓이
    scale = [k, k]
    if second:                                       # 둘째 공격: 첫째 공격의 몸 넓이에 맞춘다(같은 동물이 커졌다 작아지지 않게)
        was = size(fr[4:]) * k * k; pair, row = AGAIN[name] if name in AGAIN and os.path.exists(TWO + AGAIN[name][0] + ".png") else (pair, pair.split("-").index(name)); new = frames(pair, TWO, row if name in ALONE else -1)[row * 4:row * 4 + 4]
        fr = [None] * 4 + new; scale[1] = (was / size(new)) ** .5 * GROW.get(name, 1)
    elif name in WALK:
        new = frames(WALK[name][0], AGAIN_WALK)[WALK[name][1] * 4:][:4]; scale[0] = (on.sum() / size(new)) ** .5; fr[:4] = [list(new[i]) for i in ORDER.get(name, range(4))]
    if name == "토끼4" and not second: swirl(fr[:4])
    if (name, second) in LOOSE: let_go(fr[LOOSE[name, second][0]], LOOSE[name, second][1])
    bx, by = core(on); got, info = [], []
    for row in ((1,) if second else (0, 1)):
        k = scale[row]
        part = fr[row * 4:row * 4 + 4]; low = [(f[3] + f[1].shape[0]) * k for f in part]; base_y = np.sort(low)[1:].mean() if row == 0 else max(low[0], low[3]) if second else np.median(low)
        cy = [(f[3] + core(f[1])[1]) * k for f in part]
        for i, (im, m, x0, y0) in enumerate(part):
            px = lab_of(im.reshape(-1, 3)); idx = np.empty(len(px), int)
            for q in range(0, len(px), 60000): idx[q:q + 60000] = ((px[q:q + 60000, None] - pal[None]) ** 2).sum(-1).argmin(1)
            idx = idx.reshape(m.shape); mx, my = core(m)
            fly = name in FLY or row == 0 and name in LIFT
            if fly: top = by - LIFT.get(name, 0) + (cy[i] - np.mean(cy)) * .8 - my * k          # 몸통 높이 + 시트에서 오르내린 만큼
            else:
                off = low[i] - base_y; off = 0 if abs(off) < max(2.2 * FINE, on.shape[0] * .035) else off; top = bfoot + min(off, UNDER - 2) - m.shape[0] * k      # 뛰어오른 장면만 띄운다
            left = bx - mx * k
            best = None
            for fy in (0, .5):
                for fx in (0, .5):
                    p = shrink(idx, m, k, fx, fy, pal, dark, ink); X, Y = int(round(left - fx)), int(round(top - fy)) 
                    if not fly:                       # 발끝 줄을 정확히
                        r = np.nonzero((p >= 0).any(1))[0]; Y = int(round(top + m.shape[0] * k)) - r.max() - 1
                    else: Y = min(Y, bfoot + UNDER - 2 - np.nonzero((p >= 0).any(1))[0].max())      # 길게 몸을 편 장면이 칸 아래로 잘리지 않게
                    board = np.full((on.shape[0] + 160, on.shape[1] + 160), -1); ya, xa = Y + 80, X + 80
                    sub = p[max(0, -ya):, max(0, -xa):]; ya, xa = max(0, ya), max(0, xa); sub = sub[:board.shape[0] - ya, :board.shape[1] - xa]; board[ya:ya + sub.shape[0], xa:xa + sub.shape[1]] = sub
                    ref = np.pad(bidx, 80, constant_values=-1); score, dx, dy = match(board, ref, 3 if row == 0 else 4)
                    if best is None or score > best[0]: best = (score, p, X + (dx if row == 0 else 0), Y, dx)
            got.append(best[1:4]); info.append((best[0] / on.sum(), best[4]))
    # 모두 같은 칸에: 기준점 = 서 있는 그림의 기준점(가로 가운데·발끝)
    half = max(max(bcx - X, X + p.shape[1] - bcx) for p, X, Y in got) + 1; up = max(bfoot - Y for p, X, Y in got) + 1; cw = half * 2
    strip = np.zeros((up + UNDER, cw * len(got), 4), np.uint8)
    for f, (p, X, Y) in enumerate(got):
        yy, xx = np.nonzero(p >= 0); dy, dx = yy + Y - bfoot + up, xx + X - bcx + half; keep = dy < strip.shape[0]
        strip[dy[keep], f * cw + dx[keep], :3] = cols[p[yy[keep], xx[keep]]]; strip[dy[keep], f * cw + dx[keep], 3] = 255
    if name in LIFT and not second: speck(strip[:, :cw * 4])
    a = strip[..., 3] > 0                                                                                # 위쪽 빈 줄을 줄인다
    cut = np.nonzero(a.any(1))[0].min() - 1; strip = strip[max(0, cut):]; foot = strip.shape[0] - UNDER
    pal_ = pal_strip(strip, cw, foot, base)
    for d, im in ((DIRS[t], strip), ("pal-" + DIRS[t], pal_)):
        os.makedirs(f"{ART}motion/{d}", exist_ok=True); Image.fromarray(im).save(f"{ART}motion/{d}/{en}{'-2' if second else ''}.png", optimize=True)
    return f"{name} 칸 {cw}×{strip.shape[0]} 배율 {k:.3f} 닮음 {' '.join(f'{s:.2f}' for s, _ in info)}"
def main(*args):
    args = list(args); second = "둘째" in args; only = [a for a in args if a != "둘째"]
    jobs = [(ko, t, second) for t in range(4) for ko in NAMES if not only or f"{ko}{t + 1}" in only]
    with ProcessPoolExecutor(8) as ex:
        for r in ex.map(convert, jobs): print(r, flush=True)
if __name__ == "__main__": main(*sys.argv[1:])
