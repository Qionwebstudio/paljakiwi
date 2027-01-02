"""전장 메뉴 아이콘 11개와 머리판 다이아(2027-01-02 사용자 요청: 조금 작게, 조금 덜 픽셀스럽게). 동물과 같은 한 칸 = 화면 1px.
   python tools/art/menu_icons.py      → PaljakiwiLove/assets/art/menu/<단추 이름>.png (긴 변 50칸)
받아 둔 원본에서 그대로 줄인다(그림은 바꾸지 않는다). 운세 구슬·VIP 금패·다이아는 원본이 없어 같은 모양을 계산으로 찍는다.
창 안에서 쓰는 icons/·items/의 같은 그림(한 칸 2px)은 그대로 둔다."""
import sys, os, numpy as np, cv2
from PIL import Image
sys.path.insert(0, "tools/art")
from zodiac_pixel import palette, paint
LONG, OUT = 50, "PaljakiwiLove/assets/art/menu/"
UI, TOY, QUEST = "ArtConcepts/2026-12-28_UI-아이콘/원본-icons-GPT.png", "ArtConcepts/2026-12-30_마을장신구/원본-장신구아이콘.png", "ArtConcepts/2026-12-31_퀘스트아이콘/"
PICK = {"settings": (UI, (0, 512, 384, 1024)), "mail": (UI, (768, 512, 1152, 1024)), "gear": (TOY, None), "swift": (QUEST + "원본-축지부.png", (0, 0, 9999, 9999)),
        "shop": (UI, (384, 0, 768, 512)), "pillars": (UI, (0, 0, 384, 512)), "book": (UI, (1152, 512, 1536, 1024)), "tasks": (QUEST + "원본-퀘스트아이콘.png", (0, 0, 322, 320)),
        "week": ("ArtConcepts/2027-01-01_요일던전아이콘/원본-요일던전문.png", (0, 0, 9999, 9999))}
def solid(a):
    """또렷한 곳만(옅은 번짐·외톨이 점을 뺀다): 가장 큰 덩어리와 그 20분의 1이 넘는 조각"""
    m = (a[..., 3] > 200).astype(np.uint8); n, lab, st, _ = cv2.connectedComponentsWithStats(m, connectivity=8)
    return np.isin(lab, [i for i in range(1, n) if st[i, 4] > st[1:, 4].max() / 20])
def small(a, long, colors=26):
    m = solid(a); ys, xs = np.nonzero(m); a, m = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1].copy(), m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    a[..., 3] = m * 255; lab, col = palette(a, colors)
    px = cv2.cvtColor(a[..., :3].astype(np.float32) / 255, cv2.COLOR_RGB2LAB); idx = np.stack([((px - c) ** 2).sum(-1) for c in lab]).argmin(0)
    dark = lab[:, 0] < min(22, lab[:, 0].min() + 7); k = long / max(m.shape); w, h = round(m.shape[1] * k), round(m.shape[0] * k)
    cover = cv2.resize(m.astype(np.float32), (w, h), interpolation=cv2.INTER_AREA); return paint(idx, col, dark, m.astype(np.float32), cover, cover > .5)
INK = (20, 17, 28)
def plot(w, h, f):
    """f(x, y) → 색(없으면 빈칸). 한 칸을 아홉 점으로 재어 가장 많은 색"""
    out = np.zeros((h + 12, w + 12, 4), np.uint8)
    for y in range(h):
        for x in range(w):
            got = [f(x + i / 3 + 1 / 6, y + j / 3 + 1 / 6) for i in range(3) for j in range(3)]; c = max(set(got), key=got.count)
            if c: out[y + 6, x + 6] = (*c, 255)
    return Image.fromarray(out)
def orb(x, y):                                             # 보랏빛 구슬 + 네 갈래 별 + 금 받침
    dx, dy = x - 25, y - 20.5; d = np.hypot(dx, dy); ax, ay = abs(dx), abs(dy)
    if y > 38:
        half = 12 if y < 43 else 15 if y < 46 else 17
        if ax < half and y < 50: return INK if ax > half - 2 or y > 48 or y < 39.5 else (204, 140, 51) if y < 43 else (250, 199, 87) if dx < 6 else (222, 160, 60)
        if y > 41: return None
    if d > 20.5: return None
    if d > 18.5: return INK
    if ax < 11 and ay < 11 and ((ax + .6) * (ay + .6) < 9): return (255, 232, 120) if dx + dy < 3 else (244, 196, 70)
    if (dx + 9) ** 2 / 9 + (dy + 10) ** 2 / 14 < 1: return (255, 255, 255)
    return (168, 120, 232) if dx + dy < -13 else (140, 92, 209) if dx + dy < 11 else (99, 61, 161)
def vip(x, y):                                              # 금패: 먹 테두리 · 금 테 · 붉은 바탕(글자 貴는 코드가 얹는다)
    dx, dy = x - 25, y - 25; d = np.hypot(dx, dy)
    return None if d > 25 else INK if d > 22.6 else ((255, 226, 130) if dx + dy < -14 else (250, 199, 87) if dx + dy < 15 else (206, 146, 48)) if d > 17.4 else INK if d > 16.2 else (222, 72, 56) if dx + dy < 10 else (190, 52, 46)
def gem(x, y):                                              # 다이아
    u = abs(x - 18); top = 11
    edge = 10 + y * .66 if y < top else 17.3 - (y - top) * .8
    if y < 0 or y > 32.5 or u > edge: return None
    if u > edge - 2 or y < 2 or abs(y - top) < .9: return INK
    if y < top: return (240, 255, 255) if x < 12 or 17 < x < 20 else (140, 224, 250) if x < 25 else (77, 168, 240)
    v = (x - 18) / max(1, edge); return (176, 238, 255) if v < -.4 else (120, 212, 248) if v < .1 else (77, 168, 240) if v < .55 else (46, 112, 199)
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, (path, box) in PICK.items():
        a = np.asarray(Image.open(path).convert("RGBA"))
        if box is None:                                     # 노리개: 한 줄 합본의 둘째 덩어리
            n, lab, st, _ = cv2.connectedComponentsWithStats((a[..., 3] > 128).astype(np.uint8), connectivity=8)
            big = sorted((i for i in range(1, n) if st[i, 4] > 6000), key=lambda i: st[i, 0])[1]; x, y, w, h = st[big, :4]; box = (x - 4, y - 4, x + w + 4, y + h + 4)
        im = small(a[max(0, box[1]):box[3], max(0, box[0]):box[2]], LONG); im.save(OUT + name + ".png"); print(name, im.size)
    plot(50, 50, orb).save(OUT + "fate.png"); plot(50, 50, vip).save(OUT + "vip.png"); plot(36, 33, gem).save(OUT + "gem.png")
