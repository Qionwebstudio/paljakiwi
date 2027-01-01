# 뱀 새끼의 주홍 피부만 조금 어둡게 바꾼다(2027-01-02 사용자 결정: 뱀은 음화라 말보다 짙게). 노란 불무늬·크림색 배·눈·외곽선은 그대로.
#   python tools/art/snake_cub_dark.py 원본.png 결과.png [어둡기 .8]
import sys
import numpy as np, cv2
from PIL import Image
def dark(path, k=.8):
    a = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32); c = a[..., :3]; r, g, b = c[..., 0], c[..., 1], c[..., 2]
    w = np.clip((.62 - g / np.maximum(r, 1)) / .18, 0, 1) * np.clip((r - 60) / 50, 0, 1)          # 1 = 주홍 피부, 0 = 노랑·크림·흰자·외곽선
    n, lab, st, _ = cv2.connectedComponentsWithStats((w > .6).astype(np.uint8), connectivity=4)
    small = np.isin(lab, [i for i in range(1, n) if st[i, 4] < a.shape[0] * a.shape[1] * .006]); big = ~cv2.dilate((small & (lab > 0)).astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool)      # 눈동자 같은 작은 조각은 뺀다
    w = (w * big)[..., None]; to = c * np.array([k, k * .9, k * .92], np.float32)                 # 살짝 붉게 가라앉힌다
    a[..., :3] = c * (1 - w) + to * w; return Image.fromarray(a.round().clip(0, 255).astype(np.uint8))
if __name__ == "__main__": dark(sys.argv[1], float(sys.argv[3]) if len(sys.argv) > 3 else .8).save(sys.argv[2])
