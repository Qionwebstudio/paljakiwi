"""아기 호랑이 걷기 여덟 장면(2027-01-02 사용자 요청 "네 발로 잘 걸어가게"): 서 있는 그림(assets/art/cubs/tiger.png)의 머리·몸통·꼬리를 그대로 쓰고
네 다리만 떼어 내 실제 네발짐승의 걸음 차례(뒤 → 같은 쪽 앞 → 반대쪽 뒤 → 반대쪽 앞, 늘 두세 발이 땅을 딛는다)로 움직인다.
결과: assets/art/motion/cubs/tiger.png = 걷기 8장면 + 공격 4장면(전 그림 그대로). 장면 수는 src/view/motion.lua의 Mo.WALKS가 안다.
쓰는 법(저장소 루트): python tools/art/tiger_cub_walk.py [확인용.png]"""
import sys
import numpy as np
from PIL import Image
ART = "PaljakiwiLove/assets/art/"
OLD = "ArtConcepts/2027-01-02_동물굴과연못/호랑이새끼-전동작/cubs.png"      # 공격 네 장면(5~8)
INK, N, UNDER = (3, 3, 2), 8, 6
LIGHT, MID, DARK, STRIPE = (147, 204, 110), (137, 202, 103), (80, 144, 57), (5, 82, 45)
CREAM, PALE, TAN = (253, 228, 192), (251, 236, 215), (222, 182, 130)
W, H = 60, 46                                       # 한 장면 칸
OX, OY = (W - 47) // 2, H - 45                      # 서 있는 그림(47×45)이 놓이는 자리: 발끝 높이·가운데가 같다
GROUND = 37                                         # 디딘 발의 맨 아랫줄(외곽선 바로 위, 서 있는 그림의 칸)
S, LIFT, DUTY = 4.3, 3.2, .62                       # 보폭의 반(칸) · 발을 드는 높이 · 한 걸음에서 땅을 딛는 몫
# 다리: 엉덩이·어깨 x, 발 x, 걸음 차례(0~1), 밝기, 앞다리인가
#       앞다리는 같은 쪽 뒷다리보다 LAG만큼 늦다(고양잇과는 같은 쪽 두 다리가 거의 이어서 나간다)
LAG = .17
LEGS = { "farHind": (30.0, 30.4, .50, .76, False), "farFront": (14.0, 12.6, .50 + LAG, .9, True), "nearHind": (33.8, 36.0, 0., 1., False), "nearFront": (24.8, 23.2, LAG, 1., True) }
PAW = { 1.: (CREAM, PALE, TAN), .9: ((244, 214, 172), (249, 226, 192), (212, 170, 118)), .76: ((214, 172, 120), (224, 186, 138), (184, 140, 92)) }      # 먼 발일수록 어두운 살구색
def body():
    """머리 · 몸통 · 꼬리 세 겹. 다리는 지우고 배 아래 선을 새로 긋는다"""
    a = np.asarray(Image.open(ART + "cubs/tiger.png").convert("RGBA")).copy()
    yy, xx = np.mgrid[:a.shape[0], :a.shape[1]]
    tail = (xx >= 33) & (yy <= 24) & ((xx >= 35) | (yy <= 20)) | (xx >= 37) & (yy <= 26) | (xx >= 36) & (yy == 25)
    head = (yy <= 26) & (xx <= 21) | (yy <= 25) & (xx <= 23) | (yy <= 24) & (xx <= 24) | (yy <= 23) & (xx <= 25) | (yy <= 22) & (xx <= 26) | (yy <= 21) & (xx <= 27) | (yy <= 19) & (xx <= 30)
    head &= ~((yy >= 25) & (xx <= 12)) & ~((yy == 26) & (xx <= 12))
    t = a.copy(); t[head | tail | (yy >= 31) | (xx <= 14)] = 0
    t[27:31, 21] = (*MID, 255); t[29:31, 29:31] = (*MID, 255); t[28:31, 15] = (*CREAM, 255)      # 다리 사이에 있던 선을 몸 색으로 메운다
    t[21:28, 15:22][t[21:28, 15:22, 3] == 0] = (*TAN, 255)                                    # 고개가 오르내려도 목이 비지 않게
    for x in range(22, 36):                                                               # 꼬리·머리 밑에 가려졌던 등
        for y in range(21, 31):
            if not t[y, x, 3] and y >= 22 + max(0, 27 - x) // 2: t[y, x] = (*MID, 255)
    on = t[..., 3] > 0; p = np.pad(on, 1)
    ring = ~on & (p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]) & (yy >= 20); t[ring] = (*INK, 255)
    return np.where(head[..., None], a, 0), t, np.where(tail[..., None], a, 0)
def put(c, im, dx, dy):
    ys, xs = np.nonzero(im[..., 3]); Y, X = ys + OY + dy, xs + OX + dx; ok = (Y >= 0) & (Y < H) & (X >= 0) & (X < W); c[Y[ok], X[ok]] = im[ys[ok], xs[ok]]
def seg(px, py, ax, ay, bx, by, r0, r1):
    dx, dy = bx - ax, by - ay; t = np.clip(((px - ax) * dx + (py - ay) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1); return np.hypot(px - ax - t * dx, py - ay - t * dy) <= r0 + (r1 - r0) * t, t
def foot(phase):
    """걸음 차례 0~1에서 발이 앞(-)·뒤(+)로 간 거리와 든 높이. 디딘 동안은 고르게 뒤로 밀리고, 든 동안은 빠르게 앞으로 나온다"""
    phase %= 1
    if phase < DUTY: return -S + 2 * S * phase / DUTY, 0.
    u = (phase - DUTY) / (1 - DUTY); e = u * u * (3 - 2 * u); return S - 2 * S * e, LIFT * np.sin(np.pi * u) ** .8
def leg(c, name, k, dy):
    hx, fx, at, tone, front = LEGS[name]; off, up = foot(k / N + 1 - at); fx, fy = fx + off, GROUND - up
    yy, xx = np.mgrid[:H, :W].astype(float); px, py = xx - OX, yy - OY                         # 서 있는 그림의 칸으로
    hip, ank = (hx, 27.5 + dy), (fx + .9, fy - 4.2)
    bend = (-1.1 if front else 1.3) * up / LIFT                                               # 든 발: 앞다리는 무릎이 앞으로, 뒷다리는 뒤꿈치가 뒤로
    kn = ((hip[0] + ank[0]) / 2 + bend, (hip[1] + ank[1]) / 2)
    a, _ = seg(px, py, *hip, *kn, 3.9, 3.5); b, _ = seg(px, py, *kn, *ank, 3.5, 3.1); limb = a | b
    qx, qy = np.abs(px - (fx - .2)) - 2.6, np.abs(py - (fy - 1.6)) - .5; paw = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) <= 1.6      # 둥근 네모 발
    limb &= (py <= fy - 3) & ~paw; on = limb | paw
    col = np.zeros((H, W, 3)); col[limb] = MID
    edge = limb & ~np.roll(limb, -1, 1) & (py > 29 + dy); col[edge] = DARK                         # 뒤쪽 가장자리 그늘
    mark = limb & (np.abs(py - (31 + dy)) < .6) & ~np.roll(limb, -3, 1); col[mark] = STRIPE          # 줄무늬 하나
    col *= tone; cr, pa, ta = PAW[tone]; col[paw] = cr; col[paw & ~np.roll(paw, 1, 0)] = pa; col[paw & ~np.roll(paw, -1, 0)] = ta
    low = np.nonzero(paw.any(1))[0].max()
    for d in (-1, 2): x = int(round(fx + OX + d)); col[low - 1:low + 1, x] = INK                # 발가락 금 둘
    p = np.pad(on, 1); ring = ~on & (p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]); top = 26 + dy
    ring &= py >= top
    wrist = limb & np.roll(paw, -1, 0); col[wrist] = INK                                        # 발목 선(서 있는 그림처럼). 뒤 두 칸은 이어진다
    join = wrist & (px > fx + 1.4); col[join] = np.array(MID) * tone
    keep = (c[..., 3] > 0) & (py < 30 + dy) if tone == 1 else np.zeros_like(on)                 # 몸통의 줄무늬와 등 선은 그대로 둔다
    on &= ~keep; ring &= ~keep
    c[on] = np.concatenate([col, np.full((H, W, 1), 255.)], -1)[on].astype(np.uint8); c[ring] = (*INK, 255)
def frame(k, parts):
    head, torso, tail = parts; c = np.zeros((H, W, 4), np.uint8)
    bob = (0, -1, -1, 0)[k % 4]; nod = (0, 0, 1, 1)[k % 4]; wag = (0, 1, 1, 1, 0, -1, -1, -1)[k]      # 몸은 한 바퀴에 두 번 오르내리고, 고개는 반 박자 늦게, 꼬리는 좌우로
    leg(c, "farHind", k, bob); leg(c, "farFront", k, bob)
    hi = tail.copy(); hi[21:] = 0; lo = tail.copy(); lo[:21] = 0
    put(c, lo, 0, bob); put(c, hi, wag, bob); put(c, torso, 0, bob)
    leg(c, "nearHind", k, bob); leg(c, "nearFront", k, bob); put(c, head, 0, bob + nod); return c
def main():
    parts = body(); walk = [frame(k, parts) for k in range(N)]
    old = Image.open(OLD).convert("RGBA"); ow = old.width // 8; out = Image.new("RGBA", (W * (N + 4), H))
    for k, f in enumerate(walk): out.paste(Image.fromarray(f), (k * W, 0))
    for k in range(4): out.paste(old.crop(((k + 4) * ow, 0, (k + 5) * ow, old.height)), ((N + k) * W + W // 2 - ow // 2, H - old.height))
    out.save(ART + "motion/cubs/tiger.png", optimize=True); print(out.size)
    if len(sys.argv) > 1:
        bg = Image.new("RGBA", (W * 4, H * 4), (150, 190, 120, 255)); st = Image.open(ART + "cubs/tiger.png").convert("RGBA"); bg.alpha_composite(st, (OX, OY))
        for n, p in enumerate(parts): bg.alpha_composite(Image.fromarray(p), (W * (n + 1) + OX, OY))
        for k in range(N + 4): bg.alpha_composite(out.crop((k * W, 0, k * W + W, H)), (k % 4 * W, (k // 4 + 1) * H))
        bg.resize((bg.width * 7, bg.height * 7), 0).convert("RGB").save(sys.argv[1])
if __name__ == "__main__": main()
