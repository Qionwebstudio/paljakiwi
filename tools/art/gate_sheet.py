# 걸어서 건너가는 포탈의 켜짐 12장면 + 꺼짐 1장면(2027-01-02 사용자 결정: 쥐 영수 '쥐 떼'에 쓰던 푸른 소용돌이 문을 지도 포탈로).
#   python tools/art/gate_sheet.py      (저장소 루트에서)
# 원본: VfxSmith portal-86294eef(MIT). 결과: PaljakiwiLove/assets/art/fx/gate.png (칸 W×H, 왼쪽부터 켜짐 12 · 꺼짐 1. 한 칸 = 화면 2px)
# 꺼짐 = 같은 문을 짙은 회색으로 식히고 쇠사슬과 자물쇠를 걸었다.
import json
import numpy as np, cv2
from PIL import Image
SRC, OUT = "ArtConcepts/2027-01-02_공격이펙트/원본/portal-86294eef", "PaljakiwiLove/assets/art/fx/gate.png"
K, W, H, CX, FOOT = 1.4, 84, 104, 42, 98               # 키우는 배율 · 칸 · 기준점(가로 가운데, 바닥)
AT = (76, 106)                                         # 원본의 기준점
INK = (20, 38, 82)
RAMP = [(28, 58, 112), (38, 98, 176), (62, 146, 232), (126, 204, 255), (214, 244, 255), (255, 255, 255)]
GREY = [(44, 44, 54), (58, 58, 68), (76, 76, 86), (98, 98, 108), (122, 122, 130), (138, 138, 146)]


def frames():
    p = json.load(open(SRC + ".json", encoding="utf-8"))["meta"]["pixelfx"]
    a = np.asarray(Image.open(SRC + ".png").convert("RGBA")); w, h = p["frameSize"]; c = p["columns"]
    return [a[i // c * h:i // c * h + h, i % c * w:i % c * w + w].copy() for i in range(0, 67, 6)]


def big(mask, least):                                  # 떨어진 불티는 지우고 문과 바닥 줄만 남긴다(불티는 게임이 그린다)
    n, lab, st, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), connectivity=8)
    return np.isin(lab, [i for i in range(1, n) if st[i, 4] >= least])


def cell(a, ramp, ink):
    m = big(a[..., 3] >= 200, 40)
    f = a.astype(np.float32) / 255; f[~m] = 0
    f[..., :3] *= f[..., 3:]
    # 기준점이 칸의 (CX, FOOT)에 오게 K배로 옮겨 그린다
    M = np.float32([[K, 0, CX - AT[0] * K], [0, K, FOOT - AT[1] * K]])
    g = cv2.warpAffine(f, M, (W, H), flags=cv2.INTER_CUBIC)
    al = g[..., 3]; solid = big(al >= .5, 40)
    lum = (g[..., :3] @ np.array([.3, .59, .11], np.float32)) / np.maximum(al, .01)
    lo, hi = np.percentile(lum[solid], [4, 97])
    i = np.clip((lum - lo) / (hi - lo) * len(ramp), 0, len(ramp) - 1).astype(int)
    out = np.zeros((H, W, 4), np.uint8)
    out[solid, :3] = np.array(ramp)[i[solid]]; out[solid, 3] = 255
    rim = cv2.dilate(solid.astype(np.uint8), np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]], np.uint8)).astype(bool) & ~solid
    out[rim] = (*ink, 255)
    return out


def chain(out, x0, y0, x1, y1):                        # 고리를 하나는 앞, 하나는 옆으로 번갈아
    L = np.hypot(x1 - x0, y1 - y0); n = int(L / 4)
    dark, mid, lite = (34, 32, 42), (150, 150, 164), (212, 212, 224)
    for k in range(n + 1):
        x, y = round(x0 + (x1 - x0) * k / n), round(y0 + (y1 - y0) * k / n)
        if k % 2 == 0:
            for dy in range(-2, 3):
                for dx in range(-3, 4):
                    if abs(dx) + abs(dy) <= 4: out[y + dy, x + dx] = (*dark, 255)
            for dx, dy, c in ((-1, -1, lite), (0, -1, lite), (1, -1, mid), (-2, 0, lite), (2, 0, mid), (-1, 1, mid), (0, 1, mid), (1, 1, mid)): out[y + dy, x + dx] = (*c, 255)
        else:
            for dy in range(-1, 2):
                for dx in range(-2, 3): out[y + dy, x + dx] = (*dark, 255)
            for dx in range(-1, 2): out[y, x + dx] = (*lite, 255)


def lock(out, cx, cy):
    """자물쇠: 금빛 몸통에 열쇠 구멍, 위에 쇠고리"""
    d, body = (48, 32, 20), [(255, 232, 140), (244, 196, 78), (208, 148, 44), (160, 104, 30)]
    for y in range(-13, 1):                            # 고리
        for x in range(-7, 8):
            r = np.hypot(x, min(0, y + 6))
            if 3.2 <= r <= 7.4: out[cy + y, cx + x] = (*(d if r > 6.4 or r < 4.1 else (206, 206, 218)), 255)
    for y in range(0, 17):
        for x in range(-10, 11):
            edge = y in (0, 16) or abs(x) == 10
            if edge and abs(x) == 10 and y in (0, 16): continue
            c = d if edge else body[0] if y == 1 or x == -9 else body[3] if y == 15 or x == 9 else body[2] if y > 10 else body[1]
            out[cy + y, cx + x] = (*c, 255)
    for y in range(4, 13):
        for x in range(-2, 3):
            if (y < 9 and np.hypot(x, y - 6) < 2.6) or (y >= 8 and abs(x) <= 1): out[cy + y, cx + x] = (*d, 255)


if __name__ == "__main__":
    fr = frames(); sheet = np.zeros((H, W * 13, 4), np.uint8)
    for k, a in enumerate(fr): sheet[:, k * W:k * W + W] = cell(a, RAMP, INK)
    off = cell(fr[0], GREY, (30, 28, 36))
    ys, xs = np.nonzero(off[:FOOT - 8, :, 3]); x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max(); mid = (y0 + y1) // 2
    chain(off, x0 - 1, y0 + 16, x1 + 1, y1 - 14); chain(off, x1 + 1, y0 + 16, x0 - 1, y1 - 14)
    lock(off, (x0 + x1) // 2, mid - 5)
    sheet[:, 12 * W:] = off
    Image.fromarray(sheet).save(OUT, optimize=True); print("gate", sheet.shape)
