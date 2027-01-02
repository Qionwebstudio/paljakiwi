"""아기 호랑이 걷기(2027-01-02 사용자 요청): 새 걷기 시트에서 다리가 바르게 번갈아 나가는 네 장면(1·2·3·6)을 골라
전 시트의 걷기 줄만 바꾼다(공격 줄은 그대로). 먼 쪽 다리의 발은 네 장면 모두 어둡게 칠해 가까운 다리와 구별되게 한다.
쓰는 법(저장소 루트): python ArtConcepts/2027-01-02_동물굴과연못/호랑이걷기합치기.py → python tools/art/motion_sheet.py 호랑이1"""
import sys
import numpy as np, cv2
from PIL import Image
sys.path.insert(0, "tools/art")
from motion_sheet import key
NEW = "ArtConcepts/2027-01-02_동물굴과연못/원본/호랑이1걷기.png"
D = "ArtConcepts/2027-01-02_걷기공격동작/원본/"
new = np.asarray(Image.open(NEW).convert("RGBA")).copy(); old = np.asarray(Image.open(D + "호랑이1-걷기바꾸기전.png").convert("RGBA")).copy()
rgb, solid = key(new); _, was = key(old)
def cell(m, k): r, c = divmod(k, 4); return m[r*512:r*512+512, c*384:c*384+384]
PAWS = {2: (50, 138, 300, 400), 5: (130, 205, 318, 400)}      # 장면: 먼 쪽인데 밝게 그려진 발(칸 안 x0, x1, y0, y1)
area = lambda m: np.median([cell(m, k).sum() for k in range(4)])
k = (area(was) / np.median([cell(solid, q).sum() for q in (0, 1, 2, 5)])) ** .5
row = np.zeros((512, 1536, 3), np.uint8); row[:] = (255, 0, 255)
for i, q in enumerate((0, 1, 2, 5)):
    im, m = cell(rgb, q).copy().astype(float), cell(solid, q)
    if q in PAWS:
        x0, x1, y0, y1 = PAWS[q]; p = im[y0:y1, x0:x1]; beige = (p[..., 0] > 190) & (p[..., 0] - p[..., 2] > 15) & (p[..., 1] > 150); p[beige] *= (.70, .70, .74)
    f = np.where(m[..., None], im, (255, 0, 255)).astype(np.uint8)
    h = cv2.resize(f, None, fx=k, fy=k, interpolation=cv2.INTER_AREA); mm = cv2.resize(m.astype(np.float32), None, fx=k, fy=k, interpolation=cv2.INTER_AREA) > .5
    ys, xs = np.nonzero(mm); foot = np.nonzero(cell(was, 0).any(1))[0].max()
    X, Y = 192 - (xs.min() + xs.max()) // 2, foot - ys.max()
    yy, xx = ys + Y, xs + X + i * 384; row[yy, xx] = h[ys, xs]
out = old[..., :3].copy(); out[:512] = row
Image.fromarray(out).save(D + "호랑이1.png"); print("배율 %.3f" % k)
