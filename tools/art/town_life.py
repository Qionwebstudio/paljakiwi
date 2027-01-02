# 배꽃 마을의 새 건물 여섯과 살림살이 여덟, 나무 울타리(2027-01-02 사용자 결정 "담벼락 말고 나무 울타리", "건물 몇 개 더, 마을 느낌 나게").
#   python tools/art/town_life.py      (저장소 루트에서)
# 원본은 Codex 합본 둘(ArtConcepts/2027-01-02_배꽃마을울타리와포탈/원본/). 한 칸 2px. 결과: PaljakiwiLove/assets/art/town/
import numpy as np, cv2
from PIL import Image
from town_hanok import put, OUT

DIR = "ArtConcepts/2027-01-02_배꽃마을울타리와포탈/원본/"
SHEETS = {                                             # 합본: 가로 칸, [이름, 게임 속 너비(px), 색 수]
    "건물1.png": (3, [("mill", 316, 28), ("giwa", 300, 24), ("barn", 272, 20), ("fruit", 206, 24), ("cloth", 206, 26), ("pavilion", 262, 26)]),
    "살림1.png": (4, [("jars", 128, 16), ("stack", 104, 14), ("cart", 150, 18), ("laundry", 156, 18), ("garden", 168, 18), ("table", 150, 20), ("lamp", 84, 16), ("sotdae", 110, 12)]),
}


def tidy(im):                                          # 그림에서 떨어진 작은 점은 지운다
    a = np.array(im); n, lab, st, _ = cv2.connectedComponentsWithStats((a[..., 3] > 40).astype(np.uint8), connectivity=8)
    a[~np.isin(lab, [i for i in range(1, n) if st[i, 4] >= 400])] = 0
    return Image.fromarray(a)


def post():
    """울타리 말뚝: 둥근 머리, 왼쪽 밝고 오른쪽 어두운 통나무, 가로대가 묶인 두 곳에 새끼줄"""
    W, H = 11, 37
    ink, wood = (52, 33, 22), [(214, 160, 100), (184, 128, 76), (156, 104, 60), (120, 78, 46)]
    rope = [(238, 212, 146), (206, 172, 102), (152, 118, 66)]
    a = np.zeros((H, W, 4), np.uint8)
    for y in range(H):
        half = 2 if y == 0 else 3 if y == 1 else 4
        for x in range(W):
            d = x - W // 2
            if abs(d) > half: continue
            if abs(d) == half or y == 0 or y == H - 1: c = ink
            elif y < 4: c = wood[0] if d < 2 else wood[1]           # 잘린 머리
            elif y == 4: c = wood[3]
            else: c = wood[0 if d <= -3 else 1 if d <= 0 else 2 if d <= 1 else 3]
            if y > 6 and abs(d) < half and (x * 7 + y * 3) % 23 == 0: c = wood[3]      # 나뭇결
            a[y, x] = (*c, 255)
    for top in (9, 22):                                              # 새끼줄 두 곳(가로대 높이)
        for y in range(5):
            for d in range(-5, 6):
                edge = abs(d) == 5 or y in (0, 4)
                a[top + y, W // 2 + d] = (*(ink if edge else rope[(d + y) % 3]), 255)
    return Image.fromarray(a)


def rail():
    """가로대 단면 한 줄(4가지 나뭇결 × 6칸 높이): 게임이 말뚝 사이를 이 줄로 잇는다"""
    ink, wood = (52, 33, 22), [(208, 154, 96), (184, 128, 76), (156, 104, 60), (128, 84, 50)]
    a = np.zeros((6, 4, 4), np.uint8)
    for x in range(4):
        col = [ink, wood[0], wood[1 if x != 2 else 2], wood[1 if x % 2 else 2], wood[3], ink]
        for y in range(6): a[y, x] = (*col[y], 255)
    return Image.fromarray(a)


if __name__ == "__main__":
    for f, (cols, items) in SHEETS.items():
        im = Image.open(DIR + f).convert("RGBA"); w, h = im.width // cols, im.height // 2
        for k, (name, width, colors) in enumerate(items):
            put(tidy(im.crop((k % cols * w, k // cols * h, k % cols * w + w, k // cols * h + h))), name, width, colors, True)
    post().save(OUT + "town/post.png"); rail().save(OUT + "town/rail.png")
