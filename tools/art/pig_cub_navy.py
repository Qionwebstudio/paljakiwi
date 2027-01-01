# 돼지 새끼의 분홍 살색을 성체·왕과 같은 남색으로 바꾼다(2027-01-02 사용자 결정). 코·발굽·눈·귀 끝 물빛과 선은 그대로.
#   python tools/art/pig_cub_navy.py 원본.png 결과.png
import sys
import numpy as np, cv2
from PIL import Image
LIGHT, SHADE, TIP = np.array([46., 67, 133]), np.array([28., 42, 92]), np.array([165., 224, 245])      # 성체의 밝은 살·그늘·갈기
a = np.asarray(Image.open(sys.argv[1]).convert("RGBA")).astype(np.float32); c, al = a[..., :3].copy(), a[..., 3]
lum = c @ np.array([.3, .59, .11], np.float32); big = np.maximum(c.max(-1), 1)
n, lab, st, mid = cv2.connectedComponentsWithStats(((lum > 62) & (al > 128)).astype(np.uint8), connectivity=4)
body = np.zeros(n, bool)
for i in range(1, n):
    m = lab == i; r, g, b = np.median(c[m], 0); x, y, w, h, area = st[i]
    nose = r > 180 and r - b > 40 and x < a.shape[1] * .12 and w < a.shape[1] * .33 and mid[i][1] > a.shape[0] * .35 and area > 2000
    body[i] = area > 30 and r - b > 30 and r > 150 and g < b + 12 and not nose or b > r + 20
    if r - b > 30 and r < 150 and g < b + 12: c[m] *= np.array([.78, .88, .82], np.float32)                               # 뒤쪽 발굽은 붉은 기를 뺀다
    if area > 300: print(i, (x, y, w, h, area), (int(r), int(g), int(b)), "코" if nose else "살" if body[i] else "그대로")
near = cv2.distanceTransformWithLabels((lab == 0).astype(np.uint8), cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)[1]     # 선은 가까운 면을 따른다
ids = np.zeros(near.max() + 1, int); ids[near[lab > 0]] = lab[lab > 0]; own = body[ids[near]]
w = np.clip(((c[..., 0] - c[..., 2]) / big + .15) / .38, 0, 1); w[lum < 40] = 1                                         # 1 = 분홍, 0 = 물빛
t = lum / 195.                                                                                                          # 밝은 살 1, 그늘 .74, 선 0
up = np.clip((t - .74) / .26, 0, 1)[..., None]; down = np.clip(t / .74, 0, 1)[..., None]
navy = np.where(t[..., None] > .74, SHADE + (LIGHT - SHADE) * up + np.clip(t[..., None] - 1, 0, 1) * 220, SHADE * down)
out = np.where(own[..., None], w[..., None] * navy + (1 - w[..., None]) * np.where(w[..., None] > 0.02, TIP * np.clip(lum / 225, 0, 1)[..., None], c), c)
Image.fromarray(np.dstack([np.clip(out, 0, 255), al]).astype(np.uint8)).save(sys.argv[2])
