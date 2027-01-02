# 12동물 새 그림(최종/<동물><단계>.png) 48장을 게임용 픽셀로 줄인다: 색을 섞지 않고 칸마다 가장 많은 색을 고르고, 가장자리는 짙은 외곽선을 살린다.
#   python tools/art/zodiac_pixel.py 최종폴더 결과폴더 [동물단계 …]      결과: <결과폴더>/cubs|adults|kings|spirits/<영어 이름>.png
# 같은 단계 크기 규칙: 새끼는 √(가로×세로) 34칸(가로·세로가 얼추 비슷하게, line_even.py가 비율을 미리 맞춘다), 나머지는 몸 면적(불투명 칸 수) 성체 1685 · 왕 3094 · 영수 3274 (±1%). 반투명 없음, 색 28 이하, 여백 6칸.
import os, sys
import numpy as np, cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from zodiac_sheet import GROW
NAMES = dict(쥐="rat", 소="ox", 호랑이="tiger", 토끼="rabbit", 용="dragon", 뱀="snake", 말="horse", 양="goat", 원숭이="monkey", 닭="rooster", 개="dog", 돼지="pig")
# 줄이면서 뭉개진 곳(토끼 왕의 눈, 토끼 영수의 작은 나비)을 칸으로 다시 찍는다: 그림 → (왼쪽 위 칸, 줄마다 색 글자. . 그대로, _ 투명). 그 그림을 새로 그리면 자리를 다시 잡는다
INKS = dict(A=(14, 5, 0), W=(253, 253, 252), G=(100, 160, 28), I=(96, 152, 29), C=(253, 241, 205), Y=(255, 225, 0), L=(255, 240, 110), O=(247, 165, 0))
TOUCH = {"토끼3": ((31, 35), ("IAWAWWI", "IAAAWWA", "CAGGWWA", "CCAA...")),
         "토끼4": ((64, 26), ("..___________", "..______AAA__", "..A_A__ALYYA_", ".._A_AALLYYA_", "..__AAYYYYAA_", ".._AWAYYYYYYA", ".._AAAYYYOOYA", "..__AAAOOOOA_", "..___AAAAAA__"))}
DIRS, AREA, COLORS = ("cubs", "adults", "kings", "spirits"), (0, 1685, 3094, 3274), (20, 24, 28, 28)
CUB = 34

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

def convert(path, tier):
    grow = GROW.get(os.path.basename(path)[:-4], 1); goal = AREA[tier] * grow ** 2
    a = np.asarray(Image.open(path).convert("RGBA")).copy()
    x0, y0, x1, y1 = Image.fromarray(np.where(a[..., 3] > 128, 255, 0).astype(np.uint8)).getbbox(); a = a[y0:y1, x0:x1]
    lab, col = palette(a, COLORS[tier])
    px = cv2.cvtColor(a[..., :3].astype(np.float32) / 255, cv2.COLOR_RGB2LAB)
    idx = np.stack([((px - c) ** 2).sum(-1) for c in lab]).argmin(0)
    solid = (a[..., 3] > 128).astype(np.float32)
    dark = lab[:, 0] < min(22, lab[:, 0].min() + 7)          # 외곽선 색만(검은 몸은 선이 아니다)
    size = CUB * grow * (max(a.shape[:2]) / min(a.shape[:2])) ** .5 if tier == 0 else 60.
    for _ in range(12):                                # 면적이 맞을 때까지 긴 변을 고친다
        k = size / max(a.shape[:2]); w, h = max(1, round(a.shape[1] * k)), max(1, round(a.shape[0] * k))
        cover = cv2.resize(solid, (w, h), interpolation=cv2.INTER_AREA); m = cover > .5; got = int(m.sum())
        if tier == 0: break
        if abs(got - goal) <= goal * .008: break
        size *= (goal / got) ** .5
    cut = .5
    if tier and abs(got - goal) > goal * .01:       # 크기 한 칸 차이로도 면적이 안 맞으면 가장자리 기준을 조금 옮긴다
        cut = min(np.arange(.4, .601, .005), key=lambda t: abs(int((cover > t).sum()) - goal)); m = cover > cut; got = int(m.sum())
    vote = np.stack([cv2.resize((idx == i) * solid, (w, h), interpolation=cv2.INTER_AREA) for i in range(len(col))])
    ink = vote[dark].sum(0) / np.maximum(cover, 1e-6)
    pad = np.pad(m, 1); rim = m & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    line = m & ((ink > .5) | rim & (ink > .22))
    light = vote.copy(); light[dark] = 0
    # 가는 선은 굵은 쪽 이웃으로 이어지게: 속의 선은 이웃보다 진할 때만 남긴다
    inner = m & ~line & (ink > .34)
    up = np.pad(ink, 1); ridge = (ink >= np.maximum(up[:-2, 1:-1], up[2:, 1:-1])) | (ink >= np.maximum(up[1:-1, :-2], up[1:-1, 2:]))
    line |= inner & ridge
    pick = light.argmax(0); none = light.max(0) < 1e-4
    inkc = col[dark][np.argsort(-vote[dark].sum((1, 2)))[0]] if dark.any() else np.array([20, 16, 20])
    out = np.zeros((h, w, 4), np.uint8); out[..., :3] = col[pick]; out[line | none] = [*inkc, 255]; out[..., 3] = np.where(m, 255, 0); out[~m] = 0
    return Image.fromarray(np.pad(out, ((6, 6), (6, 6), (0, 0)))), got

def main(src, dst, *only):
    for ko, en in NAMES.items():
        for t in range(4):
            n = f"{ko}{t + 1}"
            if only and n not in only: continue
            im, got = convert(os.path.join(src, n + ".png"), t); os.makedirs(os.path.join(dst, DIRS[t]), exist_ok=True)
            if n in TOUCH:
                (x0, y0), rows = TOUCH[n]
                for y, r in enumerate(rows):
                    for x, c in enumerate(r):
                        if c == "_": im.putpixel((x0 + x, y0 + y), (0, 0, 0, 0))
                        elif c != ".": im.putpixel((x0 + x, y0 + y), (*INKS[c], 255))
            im.save(os.path.join(dst, DIRS[t], en + ".png")); print(n, im.size, got, "칸")
if __name__ == "__main__": main(*sys.argv[1:])
