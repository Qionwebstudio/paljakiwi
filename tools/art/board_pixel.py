"""명식판(천명록 손그림) 부품을 픽셀아트로 바꾼다(2026-12-29).

게임 UI는 한 칸 = 화면 2px다. 명식판은 판 그림 1584×801을 화면 배율 .45로 그리므로
한 칸 = 판 그림 2/.45 ≈ 4.44px, 곧 판 1px = .225칸(K). 부품마다 화면에 그려질 크기 × K로 줄이고
반투명을 없애고(알파 128 기준) 색 수를 줄여 assets/art/ui/myeongsik-pixel/에 저장한다. 원본은 그대로 둔다.

python -I tools/art/board_pixel.py   (저장소 루트에서)
"""
import os
import sys
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "PaljakiwiLove", "assets", "art", "ui")
OUT = os.path.join(ROOT, "myeongsik-pixel")
K = .225


def cells(v):
    return max(1, int(round(v * K)))


def convert(src, dst, w, h, colors, keep_white=False, alpha_min=128):
    im = Image.open(os.path.join(ROOT, src)).convert("RGBA")
    im = im.resize((w, h), Image.LANCZOS)
    a = im.getchannel("A").point(lambda v: 255 if v >= alpha_min else 0)
    if keep_white:                                   # 글자 그림: 흰 글자에 색을 곱해 쓰므로 모양만 남긴다
        out = Image.new("RGBA", (w, h), (255, 255, 255, 0))
        out.putalpha(a)
    else:
        rgb = im.convert("RGB").quantize(colors=colors, method=Image.MEDIANCUT, dither=Image.NONE).convert("RGB")
        out = rgb.convert("RGBA")
        out.putalpha(a)
    clear = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out = Image.composite(out, clear, a)
    out.save(os.path.join(OUT, dst))
    return dst


def main():
    os.makedirs(OUT, exist_ok=True)
    made = []
    made.append(convert("myeongsik/board.png", "board.png", cells(1584), cells(801), 32))
    # 칸: 천간 281×228, 지지 281×240(board.lua와 같은 계산). 공명 빛은 사방 2px 크게
    for e in ("wood", "fire", "earth", "metal", "water"):
        for p in ("yang", "yin"):
            src = "myeongsik-reference/tile-%s-%s.png" % (e, p)
            made.append(convert(src, "tile-%s-%s-top.png" % (e, p), cells(281), cells(228), 16))
            made.append(convert(src, "tile-%s-%s-bottom.png" % (e, p), cells(281), cells(240), 16))
    made.append(convert("myeongsik-reference/tile-glow.png", "tile-glow-top.png", cells(285), cells(232), 8))
    made.append(convert("myeongsik-reference/tile-glow.png", "tile-glow-bottom.png", cells(285), cells(244), 8))
    for p in ("yang", "yin"):
        made.append(convert("myeongsik-reference/pill-%s.png" % p, "pill-%s.png" % p, cells(166 * 1.3), cells(55 * 1.3), 12))
    made.append(convert("myeongsik-reference/badge-resonance.png", "badge-resonance.png", cells(152 * 1.3), cells(49 * 1.3), 12))
    made.append(convert("myeongsik-reference/badge-tier.png", "badge-tier.png", cells(175 * 1.3), cells(49 * 1.3), 12))
    made.append(convert("myeongsik/button-wood-square.png", "button-wood-square.png", cells(109), cells(74), 12))
    made.append(convert("myeongsik/icon-reroll.png", "icon-reroll.png", cells(64), cells(64), 8))
    made.append(convert("myeongsik/icon-swap.png", "icon-swap.png", cells(64), cells(64), 8))
    made.append(convert("myeongsik/icon-taegeuk.png", "icon-taegeuk.png", cells(64), cells(64), 6))
    for n in ("rat", "ox", "tiger", "rabbit", "dragon", "snake", "horse", "goat", "monkey", "rooster", "dog", "pig"):
        made.append(convert("myeongsik/animal-%s.png" % n, "animal-%s.png" % n, 30, 30, 16))
    # 한자 글자 그림(256 캔버스, 알약·딱지 1.3배는 boardlayout.lua L.pixel과 같다)
    side = cells(100 * 256 / 204)          # boardlayout.lua L.pixel 한자 크기 100
    for v in range(10):
        made.append(convert("myeongsik-glyphs/stem-%02d.png" % v, "stem-%02d.png" % v, side, side, 0, True, 110))
    for v in range(12):
        made.append(convert("myeongsik-glyphs/branch-%02d.png" % v, "branch-%02d.png" % v, side, side, 0, True, 110))
    print(len(made), "개 저장:", OUT)


if __name__ == "__main__":
    sys.exit(main())
