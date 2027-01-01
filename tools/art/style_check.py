# 48장의 그림체가 같은지 숫자로 견준다: 같은 단계 크기로 맞춘 뒤 바깥 외곽선 굵기·밝기, 색 수, 채도, 픽셀 여부, 가로세로 비율(4:3 넘으면 ★),
# 잔무늬(안쪽에서 색이 바뀌는 칸의 비율. 클수록 선과 무늬가 빽빽하다. 31을 넘으면 ☆), 얼룩(평평해야 할 색면의 흔들림. 클수록 수채화·질감).
#   python tools/art/style_check.py 분리폴더 [동물 ...]
import os, sys
import numpy as np, cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from zodiac_sheet import ROWS, TALL, WIDE
def measure(path, k):
    a = Image.open(path).convert("RGBA"); raw = np.asarray(a); ys, xs = np.nonzero(raw[..., 3] > 60)
    a = a.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)); w, h = a.size
    step = np.asarray(a).astype(int)[h // 4:3 * h // 4, w // 4:3 * w // 4, :3]
    flat = (np.abs(np.diff(step, axis=1)).sum(-1) < 6).mean()               # 이웃 칸이 똑같은 비율(픽셀·민무늬일수록 큼)
    s = min(TALL[k] / h, WIDE[k] / w); a = a.resize((round(w * s), round(h * s)), Image.LANCZOS)
    b = np.pad(np.asarray(a).astype(np.float32), ((8, 8), (8, 8), (0, 0)))
    m = (b[..., 3] > 128).astype(np.uint8); dist = cv2.distanceTransform(m, cv2.DIST_L2, 5)
    lum = b[..., :3] @ np.array([.3, .59, .11], np.float32)
    near = (dist > .5) & (dist < 2.5); line = float(np.median(lum[near]))
    dark = (lum < min(95, line + 35)) & (m > 0); gx, gy = cv2.Sobel(dist, cv2.CV_32F, 1, 0), cv2.Sobel(dist, cv2.CV_32F, 0, 1)
    edge = np.argwhere((dist > .5) & (dist < 1.6))[::7]; width = []
    for y, x in edge:
        g = np.array([gy[y, x], gx[y, x]]); n = np.hypot(*g)
        if n < .1: continue
        g /= n
        for t in range(0, 26):
            yy, xx = int(round(y + g[0] * t)), int(round(x + g[1] * t))
            if not dark[yy, xx] and t > 1: break
        if 1 < t < 22: width.append(t)
    q = Image.fromarray(np.asarray(a.convert("RGB"))).quantize(32); c = np.sort(np.bincount(np.asarray(q)[np.asarray(a)[..., 3] > 128], minlength=32))[::-1]
    hsv = cv2.cvtColor(np.asarray(a.convert("RGB")), cv2.COLOR_RGB2HSV)[np.asarray(a)[..., 3] > 128]
    gray = np.pad(np.asarray(Image.alpha_composite(Image.new("RGBA", a.size, (128, 128, 128, 255)), a).convert("RGB")), ((8, 8), (8, 8), (0, 0)))
    step = np.abs(cv2.Sobel(gray, cv2.CV_32F, 1, 0)).max(-1) + np.abs(cv2.Sobel(gray, cv2.CV_32F, 0, 1)).max(-1); inner = dist > 9
    busy = float((step[inner] > 150).mean() * 100)
    calm = inner & (cv2.dilate((step > 150).astype(np.uint8), np.ones((5, 5), np.uint8)) == 0); stain = float(step[calm].mean()) if calm.any() else 0
    return np.median(width) if width else 0, line, int((c > c.sum() * .01).sum()), hsv[:, 1].mean(), flat, w / h, busy, stain
if __name__ == "__main__":
    pick = sys.argv[2:]
    for name, _ in ROWS:
        if pick and name not in pick: continue
        for k in range(4):
            v = measure(os.path.join(sys.argv[1], f"{name}{k + 1}.png"), k); q = max(v[5], 1 / v[5])
            print(f"{name}{k + 1}  선굵기 {v[0]:4.1f}  선밝기 {v[1]:5.0f}  색 {v[2]:2d}  채도 {v[3]:4.0f}  평평 {v[4]:.2f}  비율 {v[5]:.2f}  잔무늬 {v[6]:4.1f}  얼룩 {v[7]:4.1f}{'  ★' if q > 1.345 else ''}{'  ☆' if v[6] > 31 else ''}")
