# 십이지 창 초상화(2027-01-02 사용자 결정): 줄이기 전의 큰 원본에서 화질 좋은 초상화를 만들어 한 장에 모은다.
#  · 등급마다 크기가 다르다(SIZE) → 그림만 봐도 새끼 < 성체 < 왕 < 영수
#  · 아주 살짝만 픽셀풍: 게임 1px 칸의 픽셀 그림과 매끈한 그림을 섞고(MIX), 가장자리만 칸 모양으로 딱 떨어지게
# 사용: python tools/art/portraits.py   (저장소 루트에서)
#   뒤에 "출석"을 붙이면 7일 출석 창의 큰 용(ui/attend-dragon.png)만 만든다
#   → PaljakiwiLove/assets/art/ui/portraits.png, PaljakiwiLove/src/view/portraitdata.lua
import os
import sys
import cv2
import numpy as np
from PIL import Image
from zodiac_pixel import NAMES

ANIMALS = "ArtConcepts/2027-01-01_12동물새디자인/최종"
DIVINE = "ArtConcepts/2026-12-29_픽셀풍-임시변환/원본-손그림/divine"      # 신수 넷(계절 신수는 코드 그림이라 없다)
HOLY = ["azure-dragon", "vermilion-bird", "white-tiger", "black-tortoise"]
SIZE = [44, 60, 76, 100, 100]      # 새끼·성체·왕·영수·신수: √(가로×세로), 게임 px
BOX = (116, 106)                   # 카드 그림 칸에서 쓸 수 있는 가장 큰 가로·세로
DENSE = 2                          # 게임 1px = 그림 2칸(폰 화면에서도 또렷하게)
MIX = .5                           # 픽셀 그림의 몫
COLORS, WIDTH, PAD = 64, 2048, 4


def load(path):
    im = Image.open(path).convert("RGBA")
    return im.crop(im.getchannel("A").point(lambda v: 255 * (v > 60)).getbbox())


def shrink(im, w, h):              # 투명한 곳 색이 번지지 않게 알파를 곱해서 줄이고, 조금 또렷하게
    a = np.asarray(im).astype(np.float32)
    a[..., :3] *= a[..., 3:] / 255
    b = cv2.resize(a, (w, h), interpolation=cv2.INTER_AREA)
    b[..., :3] = np.where(b[..., 3:] > 0, b[..., :3] * 255 / np.maximum(b[..., 3:], 1), 0)
    b[..., :3] = np.clip(b[..., :3] * 1.6 - cv2.GaussianBlur(b[..., :3], (0, 0), .9) * .6, 0, 255)
    return b


def portrait(im, size, box=BOX):
    s = size / (im.width * im.height) ** .5
    s = min(s, box[0] / im.width, box[1] / im.height)
    w, h = round(im.width * s), round(im.height * s)
    px, hi = shrink(im, w, h), shrink(im, w * DENSE, h * DENSE)
    rgb = Image.fromarray(px[..., :3].astype(np.uint8)).quantize(COLORS, kmeans=2).convert("RGB")
    px = np.dstack([np.asarray(rgb), np.where(px[..., 3] > 120, 255, 0)]).astype(np.float32)
    px = cv2.resize(px, (w * DENSE, h * DENSE), interpolation=cv2.INTER_NEAREST)
    fine = np.where(hi[..., 3:] > 40, hi[..., :3], px[..., :3])
    px[..., :3] = px[..., :3] * MIX + fine * (1 - MIX)
    return px.clip(0, 255).astype(np.uint8)


def bleed(a):                      # 투명한 칸에 가까운 그림 색을 채운다(부드럽게 그릴 때 흰 테가 안 생기게)
    a[a[..., 3] == 0] = 0
    for _ in range(PAD):
        on = (a[..., 3] > 0) | (a[..., :3].sum(2) > 0)
        k = np.ones((3, 3), np.float32)
        n = cv2.filter2D(on.astype(np.float32), -1, k, borderType=cv2.BORDER_CONSTANT)
        c = cv2.filter2D(a[..., :3].astype(np.float32) * on[..., None], -1, k, borderType=cv2.BORDER_CONSTANT)
        new = ~on & (n > 0)
        a[new, :3] = (c[new] / n[new][:, None]).astype(np.uint8)
    return a


def big():                         # 7일 출석 창의 큰 용 영수(2027-01-02): 초상화와 같은 그림·같은 만듦새로 크게
    a = portrait(load(f"{ANIMALS}/용4.png"), 212, (1e9, 1e9))
    Image.fromarray(bleed(np.pad(a, ((PAD, PAD), (PAD, PAD), (0, 0))))).save("PaljakiwiLove/assets/art/ui/attend-dragon.png")
    print("attend-dragon.png", a.shape[1], a.shape[0])


def main():
    items = [(t, i, load(f"{ANIMALS}/{ko}{t}.png")) for t in range(1, 5) for i, ko in enumerate(NAMES, 1)]
    items += [(5, 12 + i, load(f"{DIVINE}/{n}.png")) for i, n in enumerate(HOLY, 1)]
    x = y = tall = 0
    spots = []
    for t, i, im in items:         # 왼쪽부터 놓고 차면 다음 줄
        a = portrait(im, SIZE[t - 1])
        h, w = a.shape[:2]
        if x + w + PAD * 2 > WIDTH:
            x, y, tall = 0, y + tall, 0
        spots.append((t, i, x + PAD, y + PAD, w, h, a))
        x, tall = x + w + PAD * 2, max(tall, h + PAD * 2)
    sheet = np.zeros((y + tall, WIDTH, 4), np.uint8)
    for _, _, x, y, w, h, a in spots:
        sheet[y:y + h, x:x + w] = a
    out = "PaljakiwiLove/assets/art/ui/portraits.png"
    Image.fromarray(bleed(sheet)).save(out)
    lua = ["-- tools/art/portraits.py가 만든 초상화 자리표(손으로 고치지 않는다): [등급][동물 번호 + 1] = { x, y, 가로, 세로 }", f"return {{ dense = {DENSE},"]
    for t in range(1, 6):
        lua.append("  { " + ", ".join(f"[{i}] = {{ {x}, {y}, {w}, {h} }}" for tt, i, x, y, w, h, _ in spots if tt == t) + " },")
    with open("PaljakiwiLove/src/view/portraitdata.lua", "w", encoding="utf-8", newline="\r\n") as f:
        f.write("\n".join(lua + ["}"]) + "\n")
    for t in range(1, 6):
        s = [(w / DENSE, h / DENSE) for tt, _, _, _, w, h, _ in spots if tt == t]
        print(t, "가로×세로 길이 평균", round(sum((w * h) ** .5 for w, h in s) / len(s), 1), "가장 작은·큰 키", min(h for _, h in s), max(h for _, h in s))
    print(out, sheet.shape[1], sheet.shape[0], os.path.getsize(out) // 1024, "KB")


if __name__ == "__main__":
    big() if "출석" in sys.argv else main()
