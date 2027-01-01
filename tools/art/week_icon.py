# 던전 아이콘 손질: icon_sheet.py로 줄이면서 뭉개진 해·달 장식과 다섯 보석을 픽셀로 또렷하게 다시 찍는다.
# 먼저 icon_sheet.py로 icons/week.png를 만든 뒤 한 번: python tools/art/week_icon.py   (저장소 루트에서)
from PIL import Image
P = "PaljakiwiLove/assets/art/icons/week.png"
im = Image.open(P).convert("RGBA")
C = {"k": (43, 24, 32), "g": (248, 190, 60), "y": (255, 226, 110), "n": (46, 30, 84), "m": (226, 228, 250), "s": (168, 172, 214)}
MEDAL = ["...kkkkk...", ".kkgggggkk.", ".kgyynnngk.", "kgyyynnmngk", "kgyyynnmmgk", "kgyyynnmmgk", "kgyyynnmmgk", "kgyyynnmngk", ".kgyynmngk.", ".kkgggggkk.", "...kkkkk..."]
def stamp(rows, x0, y0, c):
    for y, r in enumerate(rows):
        for x, k in enumerate(r):
            if k != ".": im.putpixel((x0 + x, y0 + y), c[k] + (255,))
stamp(MEDAL, 15, 6, C)          # 전체가 30칸을 넘으면 메뉴에서 반 크기로 그려지니 밖으로 나가지 않게
GEM = [".kkk.", "kwcck", "kcdck", ".kkk."]
for (x, y), c, d, w in (((6, 21), (70, 200, 90), (40, 140, 62), (190, 255, 180)), ((9, 15), (236, 92, 62), (176, 52, 40), (255, 190, 160)), ((18, 15), (190, 192, 200), (128, 130, 142), (250, 250, 255)),
                        ((27, 15), (250, 196, 62), (196, 136, 28), (255, 244, 170)), ((30, 21), (84, 152, 246), (48, 98, 190), (200, 228, 255))):
    stamp(GEM, x, y, {"k": C["k"], "c": c, "d": d, "w": w})
im.save(P)
