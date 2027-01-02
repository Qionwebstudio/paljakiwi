"""motion_sheet.py를 돌린 뒤: 아기 호랑이의 공격 네 장면은 전 그림 그대로 끼운다(2027-01-02 사용자: 공격 모습은 좋다)."""
from PIL import Image
for d, under in (("cubs", 6), ("pal-cubs", 10)):
    p = f"PaljakiwiLove/assets/art/motion/{d}/tiger.png"
    new, old = Image.open(p).convert("RGBA"), Image.open(f"ArtConcepts/2027-01-02_동물굴과연못/호랑이새끼-전동작/{d}.png").convert("RGBA")
    nw, ow = new.width // 8, old.width // 8; w, h = max(nw, ow), max(new.height, old.height)      # 기준점 = 칸 가로 가운데 · 아래에서 under칸 위
    out = Image.new("RGBA", (w * 8, h))
    for k in range(8):
        im, cw = (new, nw) if k < 4 else (old, ow)
        out.paste(im.crop((k * cw, 0, k * cw + cw, im.height)), (k * w + w // 2 - cw // 2, h - im.height))
    out.save(p, optimize=True); print(d, out.size)
