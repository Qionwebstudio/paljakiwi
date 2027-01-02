# 덜 픽셀스러운 전장 그림 만들기(2027-01-01): Codex 원본 → 중세 배꽃 마을(assets/art/town)과 바닥(assets/art/ground)
#   python tools/art/fine_land.py      (저장소 루트에서)
# 그림은 화면에 그릴 크기 그대로(1픽셀 = 화면 1px) 부드럽게 줄인다. 바닥 경계는 모서리 16가지 × 무늬 자리 16가지를 미리 구워 둔다.
import numpy as np
from PIL import Image, ImageDraw
T, W = "ArtConcepts/2027-01-01_중세배꽃마을/", "ArtConcepts/2027-01-01_수섬연못통나무/"
OUT = "PaljakiwiLove/assets/art/"

def resize(im, w, h):                                # 알파를 곱해 줄인다(가장자리에 다른 색이 번지지 않게)
    a = np.array(im.convert("RGBA")).astype(np.float32) / 255
    a[..., :3] *= a[..., 3:]
    ch = [np.array(Image.fromarray(a[..., k]).resize((w, h), Image.LANCZOS)) for k in range(4)]
    a = np.clip(np.stack(ch, -1), 0, 1)
    al = np.maximum(a[..., 3:], 1e-4)
    a[..., :3] = np.clip(a[..., :3] / al, 0, 1)
    a[a[..., 3] < .02] = 0
    return Image.fromarray((a * 255 + .5).astype(np.uint8))
def cut(im, box):
    c = im.crop(box); al = np.array(c)[..., 3] > 40; ys, xs = np.where(al)
    return c.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))

# ── 건물·소품: 이름과 화면 너비 ──
b = Image.open(T + "원본-중세건물.png").convert("RGBA"); s = Image.open(T + "원본-중세소품.png").convert("RGBA")
ITEMS = [(b, 3, 512, 512, [("castle", 470), ("smith", 236), ("guild", 262), ("house1", 230), ("house2", 230), ("portal", 176)]),
         (s, 4, 384, 1024 / 3, [("pear", 204), ("pear-s", 132), ("bush", 128), ("rock", 124), ("well", 128), ("lamp", 46), ("stall", 190), ("barrels", 150), ("planter", 156), ("flag", 98), ("hay", 146), ("fountain", 176)])]
for im, n, cw, ch, names in ITEMS:
    for k, (name, w) in enumerate(names):
        x, y = k % n * cw, k // n * ch
        c = cut(im, (int(x), int(round(y)), int(x + cw), int(round(y + ch))))
        resize(c, w, round(c.height * w / c.width)).save(OUT + "town/%s.png" % name, optimize=True)
# 이끼 돌담은 처음 것 그대로(사용자 결정), 모서리만 한 번 부드럽게(Scale2x: 2px 칸 → 1px 칸)
def scale2x(im):
    a = np.array(im.convert("RGBA")); p = np.pad(a, ((1, 1), (1, 1), (0, 0)), mode="edge").astype(int)
    key = (p[..., 0] << 24) + (p[..., 1] << 16) + (p[..., 2] << 8) + (p[..., 3] > 127) * 255; key[p[..., 3] < 128] = 0
    E, B, H, D, F = (p[1:-1, 1:-1], p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:])
    kE, kB, kH, kD, kF = (key[1:-1, 1:-1], key[:-2, 1:-1], key[2:, 1:-1], key[1:-1, :-2], key[1:-1, 2:])
    o = np.zeros((a.shape[0] * 2, a.shape[1] * 2, 4), int)
    def pick(c, v): return np.where(c[..., None], v, E)
    o[0::2, 0::2] = pick((kD == kB) & (kB != kF) & (kD != kH), D); o[0::2, 1::2] = pick((kB == kF) & (kB != kD) & (kF != kH), F)
    o[1::2, 0::2] = pick((kD == kH) & (kD != kB) & (kH != kF), D); o[1::2, 1::2] = pick((kH == kF) & (kD != kH) & (kB != kF), F)
    return Image.fromarray(o.astype(np.uint8))
for n in ("", "-d1", "-d2", "-d3", "-v"):
    scale2x(Image.open(OUT + "field/town-wall%s.png" % n)).save(OUT + "town/wall%s.png" % n, optimize=True)

# ── 바닥 ──
g = Image.open(T + "원본-중세바닥.png").convert("RGB")
def tile(k): return g.crop((k % 3 * 512, k // 3 * 512, k % 3 * 512 + 512, k // 3 * 512 + 512))
def seamless(im, m=28):                              # 가장자리 m칸을 반대편과 섞어 이음매를 없앤다
    a = np.array(im).astype(np.float32)
    for ax in (0, 1):
        a = np.moveaxis(a, ax, 0); n = len(a); t = (np.arange(m) + .5) / m
        over = a[n - m:].copy(); a = a[:n - m]
        a[:m] = a[:m] * t[:, None, None] + over * (1 - t[:, None, None]); a = np.moveaxis(a, 0, ax)
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))
def soften(im, sat, mul):
    a = np.array(im).astype(np.float32); l = a.mean(-1, keepdims=True)
    return Image.fromarray(((l + (a - l) * sat) * mul).clip(0, 255).astype(np.uint8))
def save(im, name): im.save(OUT + "ground/" + name + ".png", optimize=True)
grass = [soften(seamless(tile(k)).resize((512, 512), Image.LANCZOS), .86, .93) for k in (0, 1)]
one = np.array(grass[0]).astype(np.float32); two = np.array(grass[1]).astype(np.float32)
d = np.minimum.reduce([*np.meshgrid(np.minimum(np.arange(512), 511 - np.arange(512)), np.minimum(np.arange(512), 511 - np.arange(512)))])
k = np.clip(d / 40, 0, 1)[..., None]                 # 꽃 잔디도 가장자리는 민잔디와 같게(어떻게 놓아도 이어진다)
save(Image.fromarray(one.astype(np.uint8)), "grass"); save(Image.fromarray((one * (1 - k) + two * k).astype(np.uint8)), "grass-flower")
save(seamless(tile(5)).resize((512, 512), Image.LANCZOS), "pond")
# 길: 64px 칸 하나마다 네 모서리(길이면 1)를 부드럽게 이은 값으로 가장자리를 굽힌다
cob = np.array(tile(2).crop((0, 0, 512, 487)).resize((256, 256), Image.LANCZOS)).astype(np.float32)
sheet = np.zeros((1024, 1024, 4), np.float32)
u = (np.arange(64) + .5) / 64; U, V = np.meshgrid(u, u)
for m in range(16):
    a, b2, c, e = [(m >> q) & 1 for q in range(4)]   # 왼위·오위·오아래·왼아래
    f = a * (1 - U) * (1 - V) + b2 * U * (1 - V) + c * U * V + e * (1 - U) * V
    gx = (b2 - a) * (1 - V) + (c - e) * V; gy = (e - a) * (1 - U) + (c - b2) * U
    dist = (f - .5) / np.maximum(np.hypot(gx, gy), .35) * 64 if m not in (0, 15) else np.full_like(f, 99 if m else -99)
    for p in range(16):
        x, y = p % 4 * 64, p // 4 * 64
        t = cob[y:y + 64, x:x + 64].copy()
        rim = np.clip(1 - np.abs(dist - 5) / 5, 0, 1)[..., None]                # 가장자리 연석: 밝은 돌띠
        t = t * (1 - rim * .55) + np.array([236, 226, 206]) * rim * .55
        line = np.clip(1.6 - np.abs(dist - .6), 0, 1)[..., None]                 # 짙은 외곽선
        t = t * (1 - line) + np.array([104, 84, 62]) * line
        al = np.clip(dist + 1, 0, 1)
        out = np.concatenate([t, al[..., None] * 255], -1)
        sh = np.clip(1 - np.abs(dist + 4) / 6, 0, 1) * .34 * (dist <= 0)          # 잔디 쪽 옅은 그늘
        mix = al + sh * (1 - al)
        rgb = (t * al[..., None] + np.array([52, 74, 34]) * (sh * (1 - al))[..., None]) / np.maximum(mix, 1e-3)[..., None]
        sheet[m // 4 * 256 + y:m // 4 * 256 + y + 64, m % 4 * 256 + x:m % 4 * 256 + x + 64] = np.concatenate([rgb, mix[..., None] * 255], -1)
save(Image.fromarray(sheet.clip(0, 255).astype(np.uint8)), "cobble")
# 둥근 마당: 무늬를 원으로 오려 테두리를 두른다
def disc(tex, r, rings, name):
    S = 2; n = (r + 8) * 2
    Y, X = np.mgrid[0:n * S, 0:n * S]; q = np.hypot(X - n * S / 2 + .5, Y - n * S / 2 + .5) / S
    t = np.array(tex.resize((tex.width * S, tex.height * S), Image.LANCZOS)).astype(np.float32)
    a = t[Y % t.shape[0], X % t.shape[1]][..., :3]
    for at, w, col, k in rings:
        m = np.clip((w / 2 + .5 - np.abs(q - at)), 0, 1)[..., None] * k; a = a * (1 - m) + np.array(col) * m
    al = np.clip(r - q + .5, 0, 1); sh = np.clip(1 - np.abs(q - r - 3) / 6, 0, 1) * .3
    mix = al + sh * (1 - al); rgb = a * al[..., None] / np.maximum(mix, 1e-3)[..., None]
    im = Image.fromarray(np.concatenate([rgb, mix[..., None] * 255], -1).clip(0, 255).astype(np.uint8)); resize(im, n, n).save(OUT + "ground/%s.png" % name, optimize=True)
big = tile(3).resize((306, 306), Image.LANCZOS)
disc(big, 378, [(369, 18, (214, 196, 164), .8), (377, 3, (104, 84, 62), 1), (359, 2.4, (134, 110, 80), .9), (314, 5, (220, 168, 74), .9), (306, 2, (166, 118, 48), .9)], "plaza")      # 2027-01-02 넓힘(전 반지름 286)
# 통나무다리: 세로로 걷는 것(통나무가 가로로 누움) · 가로로 걷는 것. 큰길 너비 212, 샛길은 가운데를 덜어 148. 통나무 둘레에 물 그늘
w = Image.open(W + "원본-연못통나무.png").convert("RGBA")
v = w.crop((76, 513, 436, 1023)); h = w.crop((513, 588, 1023, 936))
def narrow(im, size, axis):
    n = im.size[axis]; a = np.array(im); k = size // 2
    return Image.fromarray(np.concatenate([np.take(a, range(k), 1 - axis), np.take(a, range(n - k, n), 1 - axis)], 1 - axis))
K = 212 / 360
for name, full, side in (("logs-v", v, 0), ("logs-h", h, 1)):
    im = full
    L = 288                                          # 이어 붙는 길이
    for tag, size in (("", 212), ("-s", 148)):
        c = im if tag == "" else narrow(im, int(148 / K), side)
        c = np.array(c); c[..., 3] = (c[..., 3] > 127) * 255; c = Image.fromarray(c)
        c = resize(c, size, L) if side == 0 else resize(c, L, size)
        c.save(OUT + "ground/%s%s.png" % (name, tag), optimize=True)
deck = np.array(w.crop((140, 513, 372, 1023)).convert("RGB").resize((136, 288), Image.LANCZOS))
deck = Image.fromarray(np.concatenate([deck, deck[:, ::-1]], 1))
disc(deck, 226, [(216, 20, (150, 92, 48), .75), (225, 4, (70, 38, 20), 1), (205, 3, (84, 46, 24), 1), (216, 4, (226, 178, 108), .9)], "deck")
