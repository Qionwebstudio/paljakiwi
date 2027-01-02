# 돼지 영수(물고래)의 걷기·공격 시트: 새로 그리지 않고 원래 그림(최종/돼지4.png)을 조각(몸·꼬리·물기둥·앞지느러미·파도)으로 나눠 움직인다.
#   python tools/art/whale_motion.py      (저장소 루트에서. 그다음 motion_sheet.py 돼지4)
# 결과: ArtConcepts/2027-01-02_걷기공격동작/원본/돼지4.png (다른 동물의 코덱스 시트와 같은 4×2칸, 초록 배경)
# 물건이 꼬리·지느러미·파도뿐이라 조각 움직임이 자연스럽다. 코덱스로 새로 받고 싶으면 프롬프트/돼지4.txt를 쓰면 된다.
import numpy as np, cv2
from PIL import Image
D = "ArtConcepts/2027-01-02_걷기공격동작/"
A = np.asarray(Image.open("ArtConcepts/2027-01-01_12동물새디자인/최종/돼지4.png").convert("RGBA")).astype(np.float32)
H, W = A.shape[:2]; INK = (2, 6, 28)
def poly(*p): m = np.zeros((H, W), np.uint8); cv2.fillPoly(m, [np.int32(p)], 1); return m > 0
def part(m): o = A.copy(); o[~m] = 0; return o
wave = poly((70, 1030), (180, 962), (230, 938), (340, 938), (480, 985), (600, 1012), (700, 990), (752, 1000), (756, 900), (790, 872), (850, 848), (935, 838), (1000, 838), (1110, 900), (1110, 1168), (70, 1168))
spout = poly((240, 0), (775, 0), (775, 250), (570, 250), (570, 345), (470, 345), (470, 270), (240, 270))
tail = poly((790, 60), (1198, 60), (1198, 540), (905, 540), (902, 440), (887, 396), (857, 364), (820, 352), (790, 350))
fin = poly((412, 722), (424, 704), (508, 702), (560, 732), (630, 812), (676, 896), (722, 958), (700, 976), (640, 976), (560, 950), (492, 896), (440, 826), (414, 768)) & ~wave
wide = cv2.dilate(fin.astype(np.uint8), np.ones((19, 19), np.uint8)) > 0                  # 지느러미를 들어낸 자리에 외곽선이 남지 않게 조금 넓게
body = ~(wave | spout | tail | fin | wide)
def smooth(t): t = np.clip(t, 0, 1); return t * t * (3 - 2 * t)
# 지느러미와 파도에 가려 있던 배를 메운다
B = part(body); back = np.zeros((H, W, 3), np.uint8)
edge = np.int32([(470, 936), (520, 944), (600, 944), (690, 930), (780, 906), (870, 866), (950, 806)])
fill = poly(*[tuple(p) for p in edge], (950, 760), (760, 780), (580, 670), (390, 670), (380, 800), (440, 900)) & (B[..., 3] < 128) & ~tail & ~spout
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
low = np.interp(xx[0], edge[:, 0], edge[:, 1])[None].repeat(H, 0); deep = low - yy      # 배 아래선까지의 거리
col = np.where((deep < 62)[..., None], (183, 150, 248), np.where((deep < 190)[..., None], (250, 228, 250), (18, 52, 130))).astype(np.float32)
B[fill, :3] = col[fill]; B[fill, 3] = 255
ln = np.zeros((H, W), np.uint8); cv2.polylines(ln, [edge], False, 255, 15, cv2.LINE_AA); ln[(B[..., 3] > 128) & ~fill & (deep > 12)] = 0
t = ln[..., None] / 255.; B[..., :3] = B[..., :3] * (1 - t) + np.float32(INK) * t; B[..., 3] = np.maximum(B[..., 3], ln)
L = dict(body=B, tail=part(tail), spout=part(spout), fin=part(fin), wave=part(wave))
CW, CH, OX, OY = 1536, 2048, 150, 560                       # 한 장면의 큰 판과 그림을 놓는 자리
def rot(x, y, cx, cy, a): c, s = np.cos(a), np.sin(a); return cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c
rad = np.pi / 180
def whole(x, y, f):                                         # 몸 전체: 늘이기 → 돌리기 → 옮기기
    x, y = 560 + (x - 560) * f["sx"], 640 + (y - 640) * f["sy"]; x, y = rot(x, y, 560, 640, f["rot"] * rad); return x + f["dx"], y + f["dy"]
def F_body(x, y, f): return whole(x, y, f)
def F_tail(x, y, f): a = f["tail"] * rad * smooth((540 - y) / 300); return whole(*rot(x, y, 990, 560, a), f)
def F_spout(x, y, f): h = smooth((345 - y) / 200); return whole(515 + (x - 515) * (1 + (f["spx"] - 1) * h) + f["lean"] * h * (345 - y) / 300, 345 + (y - 345) * f["spy"], f)
def F_fin(x, y, f): return whole(*rot(x, y, 466, 726, f["fin"] * rad), f)
def F_wave(x, y, f):
    u = np.clip((x - 90) / 990, 0, 1); up = np.clip((1150 - y) / 300, 0, 1)
    y2 = 1150 + (y - 1150) * (f["wh"] + f["front"] * (1 - u)) + 15 * up * np.sin(2 * np.pi * (u * 1.5 + f["ph"]))
    return x + f["wx"] + 20 * up * np.cos(2 * np.pi * (u + f["ph"])), y2
def draw(board, im, F, f):
    g = 8; qy, qx = np.mgrid[0:CH + 1:g, 0:CW + 1:g].astype(np.float32); qx, qy = qx - OX, qy - OY; x, y = qx.copy(), qy.copy()      # 8칸마다만 계산하고 사이는 이어 준다(움직임이 매끈해서 같다)
    for _ in range(40): X, Y = F(x, y, f); x, y = x + (qx - X) * .8, y + (qy - Y) * .8         # 거꾸로 찾기
    my, mx = np.mgrid[0:CH, 0:CW].astype(np.float32) / g
    x, y = (cv2.remap(v.astype(np.float32), mx, my, cv2.INTER_LINEAR) for v in (x, y))
    pre = im.copy(); pre[..., :3] *= pre[..., 3:] / 255
    o = cv2.remap(pre, x.astype(np.float32), y.astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT); a = o[..., 3:] / 255
    board[..., :3] = board[..., :3] * (1 - a) + o[..., :3]; board[..., 3:] = np.maximum(board[..., 3:], a * 255)
Z = dict(rot=0, dx=0, dy=0, sx=1, sy=1, tail=0, spx=1, spy=1, lean=0, fin=0, wh=1, front=0, wx=0, ph=0)
FR = [dict(Z, rot=-3, dy=-14, tail=-15, spy=.84, spx=.94, lean=14, fin=-16, ph=0),                      # 걷기: 꼬리 위 → 가운데 → 아래 → 가운데
      dict(Z, rot=1, dy=-34, tail=4, spy=1.0, lean=22, fin=4, ph=.25, wh=1.06),
      dict(Z, rot=4, dy=-16, tail=22, spy=1.14, spx=1.05, lean=26, fin=20, ph=.5),
      dict(Z, rot=0, dy=4, tail=4, spy=1.0, lean=18, fin=2, ph=.75, wh=.94),
      dict(Z, rot=12, dx=10, dy=-6, sx=.95, sy=1.04, tail=24, spy=.5, spx=.8, lean=-10, fin=30, wh=.74, ph=.1, wx=20),        # 준비: 뒤로 당긴다
      dict(Z, rot=6, dx=-20, dy=-150, sx=1.05, sy=.98, tail=16, spy=1.05, lean=50, fin=-24, wh=1.3, ph=.35),                  # 나감: 파도가 밀어 올린다
      dict(Z, rot=-17, dx=-60, dy=-10, sx=1.07, sy=.95, tail=-24, spy=1.3, spx=1.16, lean=90, fin=-38, wh=.92, front=.75, wx=-70, ph=.6),   # 때림: 머리부터 내리꽂고 앞 파도가 솟는다
      dict(Z, rot=-4, dx=-10, dy=-20, tail=6, spy=.9, lean=24, fin=-8, wh=1.05, front=.2, wx=-20, ph=.85)]
def scene(f):
    b = np.zeros((CH, CW, 4), np.float32)
    for n, F in (("tail", F_tail), ("body", F_body), ("spout", F_spout), ("fin", F_fin), ("wave", F_wave)): draw(b, L[n], F, f)
    return cv2.resize(b, (CW // 2, CH // 2), interpolation=cv2.INTER_AREA)
if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    sheet = np.zeros((CH, CW * 2, 3), np.float32); sheet[:] = (0, 255, 0)
    with ProcessPoolExecutor(4) as pool:
        for i, s in enumerate(pool.map(scene, FR)):
            y, x = i // 4 * CH // 2, i % 4 * CW // 2; a = s[..., 3:] / 255; sheet[y:y + CH // 2, x:x + CW // 2] = sheet[y:y + CH // 2, x:x + CW // 2] * (1 - a) + s[..., :3]
    Image.fromarray(np.clip(sheet, 0, 255).astype(np.uint8)).save(D + "원본/돼지4.png"); print("원본/돼지4.png", sheet.shape)
