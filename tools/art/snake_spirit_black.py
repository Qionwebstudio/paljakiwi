# 뱀 영수의 하얀 살색만 까맣게 바꾼다(2027-01-02 사용자 결정). 금빛 무늬·불꽃·눈·보석·구슬·외곽선은 그대로.
#   python tools/art/snake_spirit_black.py 원본.png 결과.png
import sys
import numpy as np, cv2
from PIL import Image
LIGHT, MID, DARK = np.array([55., 50, 61]), np.array([37., 33, 42]), np.array([25., 22, 29])      # 밝은 살 · 그늘 · 깊은 그늘(외곽선보다는 밝다)
a = np.asarray(Image.open(sys.argv[1]).convert("RGBA")).astype(np.float32); c, al = a[..., :3], a[..., 3]; h, w = al.shape
lum = c @ np.array([.3, .59, .11], np.float32); r = np.maximum(c[..., 0], 1)
pale = np.clip((c[..., 2] / r - .33) / .14, 0, 1)                                                  # 1 = 하양·크림, 0 = 금빛·불꽃
n, lab, st, mid = cv2.connectedComponentsWithStats(((pale > .8) & (lum > 110) & (al > 128)).astype(np.uint8), connectivity=4)
skin = np.zeros(n, bool)
for i in range(1, n):
    x, y, ww, hh, area = st[i]; cx, cy = mid[i][0] / w, mid[i][1] / h
    eye = .28 < cx < .42 and .15 < cy < .24 and area < 700
    skin[i] = area > 45 and not eye
    if area > 150: print(i, (int(x), int(y), int(ww), int(hh), int(area)), round(cx, 2), round(cy, 2), "눈" if eye else "살" if skin[i] else "그대로")
near = cv2.distanceTransformWithLabels((lab == 0).astype(np.uint8), cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL); ids = np.zeros(near[1].max() + 1, int); ids[near[1][lab > 0]] = lab[lab > 0]
own = skin[ids[near[1]]] & (near[0] < 4)                                                           # 살 바로 곁의 번진 칸까지
t = lum[..., None]
tone = np.where(t > 205, MID + (LIGHT - MID) * np.clip((t - 205) / 40, 0, 1), np.where(t > 130, DARK + (MID - DARK) * (t - 130) / 75, DARK * np.clip(t / 130, 0, 1)))
k = np.where((lum < 60) | (pale > .6), 1, pale)[..., None]
gold = np.array([236., 165, 40]) * np.clip(t / 190, 0, 1)                                          # 금빛과 맞닿아 번진 칸은 금빛 쪽으로
out = np.where(own[..., None], k * tone + (1 - k) * np.where((pale[..., None] > .05) & (pale[..., None] < .6), gold, c), c)
Image.fromarray(np.dstack([np.clip(out, 0, 255), al]).astype(np.uint8)).save(sys.argv[2])
