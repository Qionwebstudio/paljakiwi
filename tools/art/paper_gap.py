# 종이 바탕에서 떼어 낸 그림의 다리·꼬리 사이에 남은 종이색을 지운다: 바깥과 맞닿고 외곽선이 없는 종이색에서 시작해 번져 나간다.
#   python tools/art/paper_gap.py 그림.png [x,y ...]     (x,y = 몸에 완전히 둘러싸인 종이색의 점)
import sys
import numpy as np, cv2
def main(path, holes):
    a = cv2.imdecode(np.fromfile(path, np.uint8), cv2.IMREAD_UNCHANGED); h, w = a.shape[:2]; v = cv2.medianBlur(a[..., :3].copy(), 3).astype(int)
    b, g, r = v[..., 0], v[..., 1], v[..., 2]; solid = a[..., 3] > 100
    paper = solid & (r > 195) & (g > 165) & (b > 120) & (r - b > 18) & (r - b < 105)                       # 종이 + 바닥 그림자 가장자리
    brown = solid & (r > 140) & (r - b > 30) & (r - b < 110) & (g > b + 8) & (r > g + 14); brown[:int(h * .8)] = False
    core = cv2.erode((paper | brown).astype(np.uint8), np.ones((3, 3), np.uint8)); n, lab, st, _ = cv2.connectedComponentsWithStats(core, connectivity=4)
    out = cv2.dilate((~solid).astype(np.uint8), np.ones((5, 5), np.uint8)) > 0; kill = np.zeros((h, w), np.uint8)
    for i in range(1, n):
        m = lab == i; x, y, ww, hh, area = st[i]; touch = (m & out).sum()
        if area > 20 and y > h * .55 and touch > max(4, ww * .45) or any(m[max(0, q - 4):q + 5, max(0, p - 4):p + 5].any() for p, q in holes): kill |= m.astype(np.uint8)
    kill = cv2.dilate(kill, np.ones((5, 5), np.uint8)) & ((paper | brown | ~solid) | (v.sum(-1) > 330)).astype(np.uint8)
    a[..., 3] = np.where(kill > 0, 0, a[..., 3]); cv2.imencode(".png", a)[1].tofile(path); print(path[-8:], int((kill > 0).sum()))
if __name__ == "__main__": main(sys.argv[1], [tuple(map(int, p.split(","))) for p in sys.argv[2:]])
