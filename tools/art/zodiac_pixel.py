# 12동물 새 그림(최종/<동물><단계>.png) 48장을 게임용 픽셀로 줄인다: 색을 섞지 않고 칸마다 가장 많은 색을 고르고, 가장자리는 짙은 외곽선을 살린다.
#   python tools/art/zodiac_pixel.py 최종폴더 결과폴더 [동물단계 …]      결과: <결과폴더>/cubs|adults|kings|spirits/<영어 이름>.png
# 같은 단계 크기 규칙: 새끼는 √(가로×세로) 34칸(가로·세로가 얼추 비슷하게, line_even.py가 비율을 미리 맞춘다), 나머지는 몸 면적(불투명 칸 수) 성체 1685 · 왕 3094 · 영수 3274 (±1%). 반투명 없음, 색 28 이하, 여백 6칸.
import os, sys
import numpy as np, cv2
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
sys.path.insert(0, os.path.dirname(__file__))
from zodiac_sheet import GROW
NAMES = dict(쥐="rat", 소="ox", 호랑이="tiger", 토끼="rabbit", 용="dragon", 뱀="snake", 말="horse", 양="goat", 원숭이="monkey", 닭="rooster", 개="dog", 돼지="pig")
DIRS, AREA, COLORS = ("cubs", "adults", "kings", "spirits"), (0, 1685, 3094, 3274), (24, 28, 32, 32)
CUB = 34
FINE = 2                                          # 2027-01-02 사용자 결정 "동물 픽셀풍 조금만 덜": 위 칸 수는 화면 2px 칸으로 센 것이고, 그림은 그 칸을 가로세로 FINE으로 더 잘게 나눈다(한 칸 = 화면 1px)

def palette(a, k):
    """평평한 곳(경계 번짐 아님)의 색을 k개로 묶는다"""
    rgb = a[..., :3]; solid = a[..., 3] > 250
    edge = cv2.morphologyEx(rgb, cv2.MORPH_GRADIENT, np.ones((3, 3), np.uint8)).max(-1)
    flat = rgb[solid & (edge < 24)].astype(np.float32)
    rng = np.random.default_rng(1); flat = flat[rng.choice(len(flat), min(60000, len(flat)), False)]
    lab = cv2.cvtColor(flat[None] / 255, cv2.COLOR_RGB2LAB)[0]
    cv2.setRNGSeed(7)
    _, lb, c = cv2.kmeans(lab, k, None, (3, 40, .3), 3, cv2.KMEANS_PP_CENTERS)
    return c, np.array([np.median(flat[lb[:, 0] == i], axis=0) for i in range(k)])

def paint(idx, col, dark, solid, cover, m):
    """칸마다 가장 많은 색을 고르고 외곽선을 두 칸으로 살린다(메뉴 아이콘 menu_icons.py도 쓴다)"""
    h, w = m.shape
    vote = np.stack([cv2.resize((idx == i) * solid, (w, h), interpolation=cv2.INTER_AREA) for i in range(len(col))])
    ink = vote[dark].sum(0) / np.maximum(cover, 1e-6)
    pad = np.pad(m, 1); rim = m & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    deep = np.pad(m & ~rim, 1); near = m & ~rim & ~(deep[:-2, 1:-1] & deep[2:, 1:-1] & deep[1:-1, :-2] & deep[1:-1, 2:])      # 가장자리에서 둘째 칸
    line = m & ((ink > .5) | rim & (ink > .22) | near & (ink > .3))                # 외곽선은 두 칸(화면 2px) 굵기를 지킨다
    light = vote.copy(); light[dark] = 0
    # 가는 선은 굵은 쪽 이웃으로 이어지게: 속의 선은 이웃보다 진할 때만 남긴다
    inner = m & ~line & (ink > .34)
    up = np.pad(ink, 1); ridge = (ink >= np.maximum(up[:-2, 1:-1], up[2:, 1:-1])) | (ink >= np.maximum(up[1:-1, :-2], up[1:-1, 2:]))
    line |= inner & ridge
    pick = light.argmax(0); none = light.max(0) < 1e-4
    inkc = col[dark][np.argsort(-vote[dark].sum((1, 2)))[0]] if dark.any() else np.array([20, 16, 20])
    out = np.zeros((h, w, 4), np.uint8); out[..., :3] = col[pick]; out[line | none] = [*inkc, 255]; out[..., 3] = np.where(m, 255, 0); out[~m] = 0
    return Image.fromarray(np.pad(out, ((6, 6), (6, 6), (0, 0))))

def convert(path, tier):
    grow = GROW.get(os.path.basename(path)[:-4], 1); goal = AREA[tier] * (grow * FINE) ** 2
    a = np.asarray(Image.open(path).convert("RGBA")).copy()
    x0, y0, x1, y1 = Image.fromarray(np.where(a[..., 3] > 128, 255, 0).astype(np.uint8)).getbbox(); a = a[y0:y1, x0:x1]
    lab, col = palette(a, COLORS[tier])
    px = cv2.cvtColor(a[..., :3].astype(np.float32) / 255, cv2.COLOR_RGB2LAB)
    idx = np.stack([((px - c) ** 2).sum(-1) for c in lab]).argmin(0)
    solid = (a[..., 3] > 128).astype(np.float32)
    dark = lab[:, 0] < min(22, lab[:, 0].min() + 7)          # 외곽선 색만(검은 몸은 선이 아니다)
    size = CUB * FINE * grow * (max(a.shape[:2]) / min(a.shape[:2])) ** .5 if tier == 0 else 60. * FINE
    for _ in range(12):                                # 면적이 맞을 때까지 긴 변을 고친다
        k = size / max(a.shape[:2]); w, h = max(1, round(a.shape[1] * k)), max(1, round(a.shape[0] * k))
        cover = cv2.resize(solid, (w, h), interpolation=cv2.INTER_AREA); m = cover > .5; got = int(m.sum())
        if tier == 0: break
        if abs(got - goal) <= goal * .008: break
        size *= (goal / got) ** .5
    cut = .5
    if tier and abs(got - goal) > goal * .01:       # 크기 한 칸 차이로도 면적이 안 맞으면 가장자리 기준을 조금 옮긴다
        cut = min(np.arange(.4, .601, .005), key=lambda t: abs(int((cover > t).sum()) - goal)); m = cover > cut; got = int(m.sum())
    return paint(idx, col, dark, solid, cover, m), got

def one(job):
    src, dst, ko, t = job; n = f"{ko}{t + 1}"; im, got = convert(os.path.join(src, n + ".png"), t)
    im.save(os.path.join(dst, DIRS[t], NAMES[ko] + ".png")); return n, im.size, got

def main(src, dst, *only):
    for d in DIRS: os.makedirs(os.path.join(dst, d), exist_ok=True)
    jobs = [(src, dst, ko, t) for ko in NAMES for t in range(4) if not only or f"{ko}{t + 1}" in only]
    with ProcessPoolExecutor(8) as ex:
        for n, size, got in ex.map(one, jobs): print(n, size, got, "칸")
if __name__ == "__main__": main(*sys.argv[1:])
