# 원숭이 성체·왕의 주황 갈색 털을 새끼와 같은 밝은 금색으로 바꾼다(2027-01-02 사용자 결정 "성체랑 왕이랑 피부색 맞춰줘"). 모양·얼굴·배·금 장신구·외곽선은 그대로.
#   python tools/art/monkey_gold.py 원본.png 결과.png
import sys
import numpy as np, cv2
from PIL import Image
OLD = np.array([(0, 0, 0), (96, 44, 6), (190, 101, 16), (224, 137, 22), (236, 150, 34), (255, 190, 90)], np.float32)      # 지금 털의 어두운 쪽 → 밝은 쪽
NEW = np.array([(0, 0, 0), (104, 52, 2), (207, 117, 4), (244, 158, 8), (253, 177, 20), (255, 205, 80)], np.float32)       # 새끼 털의 같은 밝기 자리
def gold(path):
    a = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32); c = a[..., :3]
    hsv = cv2.cvtColor(c / 255, cv2.COLOR_RGB2HSV); h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    w = np.clip((h - 21) / 4, 0, 1) * np.clip((43 - h) / 4, 0, 1) * np.clip((s - .62) / .14, 0, 1) * np.clip((v - .3) / .2, 0, 1)      # 1 = 털(주황 갈색), 0 = 크림·분홍 귀·노란 금·보라·외곽선
    lum = c @ np.array([.3, .59, .11], np.float32); at = OLD @ np.array([.3, .59, .11], np.float32)
    shift = np.stack([np.interp(lum, at, NEW[:, i] - OLD[:, i]) for i in range(3)], -1)
    w = cv2.GaussianBlur(w, (0, 0), .7)[..., None]; a[..., :3] = c + shift * w
    return Image.fromarray(a.round().clip(0, 255).astype(np.uint8))
if __name__ == "__main__": gold(sys.argv[1]).save(sys.argv[2])
