"""쥐 영수가 평타로 던지는 달 물방울(2027-01-02 사용자 요청: 들고 있는 물방울이 3분의 2 크기로 날아간다).
   python tools/art/moon_drop.py      → PaljakiwiLove/assets/art/fx/moondrop.png (왼쪽 칸 대장 · 오른쪽 칸 소환 동물)
손에 든 것은 아래쪽이 손에 가려 잘라 쓸 수 없어서, 그 그림에서 잰 꼴·색·초승달 자리 그대로 한 칸씩 다시 찍는다."""
import numpy as np, cv2
from PIL import Image
INK, LIGHT, MID, BLUE, DEEP, RIM, MOON, WHITE = (0, 7, 18), (24, 240, 255), (0, 212, 236), (0, 188, 226), (0, 160, 210), (6, 222, 248), (255, 234, 92), (240, 252, 255)
def drop(w, h, edge):
    """w×h칸(테두리 빼고). u·v = -1~1 · 0~1"""
    out = np.zeros((h + edge * 2, w + edge * 2, 4), np.uint8); inside = np.zeros(out.shape[:2], bool)
    for y in range(h):
        for x in range(w):
            u, v = (x + .5) / w * 2 - 1, (y + .5) / h
            half = (v / .6) ** .8 if v < .6 else (1 - ((v - .6) / .4) ** 2) ** .5      # 위는 뾰족, 아래는 둥글게
            if abs(u) > max(half, .8 / w): continue
            big = w > 12
            c = LIGHT if v < .3 or u < -.52 and v < .62 else MID if v < .42 else BLUE if v < .6 and u < .1 else DEEP
            if big and v > .5 and (abs(u) > half - .14 or v > .92): c = RIM                     # 아래쪽 밝은 테
            if (u + .05) ** 2 + ((v - .6) * 2.5) ** 2 < .3 and (u - .28) ** 2 + ((v - .55) * 2.5) ** 2 > .22: c = MOON
            if big and ((u + .34) / .2) ** 2 + ((v - .33) / .05) ** 2 < 1: c = WHITE
            out[y + edge, x + edge] = (*c, 255); inside[y + edge, x + edge] = True
    line = cv2.dilate(inside.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_CROSS, (3, 3)), iterations=edge) > 0
    out[line & ~inside] = (*INK, 255); return Image.fromarray(out)
one, two = drop(24, 30, 2), drop(9, 11, 1)                 # 손에 든 것은 42×51칸: 그 3분의 2. 소환 동물은 몸 넓이(1500칸)만큼 작게
sheet = Image.new("RGBA", (one.width + 2 + two.width, one.height)); sheet.paste(one, (0, 0)); sheet.paste(two, (one.width + 2, 0))
sheet.save("PaljakiwiLove/assets/art/fx/moondrop.png"); print(one.size, two.size, sheet.size)
