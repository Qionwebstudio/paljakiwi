# 전장의 오행 한자(木火土金水) 그림(2027-01-02 사용자 요청): 체력 막대 옆 강·약 한자와 데미지 숫자 왼쪽의 공격 오행.
# 명식판과 같은 붓글씨(kai-board, LXGW 문카이, OFL)를 굵게 + 짙은 테두리 + 위가 밝은 세 톤, 1px 칸으로 딱 떨어지게 만든다.
# 아래쪽 세 줄은 속이 텅 빈 글자(흰 테 + 얇은 짙은 선): 강·약과 아무 관련 없는 오행으로 때렸을 때(2027-01-02 사용자 결정).
# 몸은 흰빛이라 게임에서 색을 입힌다(hanja.lua). 데미지 숫자 크기마다 따로 만들어 키우지 않아도 또렷하다.
# 사용: python tools/art/hanja_brush.py   (저장소 루트에서) → PaljakiwiLove/assets/art/ui/hanja.png
import numpy as np
from PIL import Image, ImageDraw, ImageFont

FONT, OUT = "PaljakiwiLove/assets/fonts/kai-board.ttf", "PaljakiwiLove/assets/art/ui/hanja.png"
ROWS = [(30, 2), (24, 2), (48, 3)]         # 한 칸(테두리 포함) · 테두리 두께. hanja.lua의 SIZE와 같다
BOLD = dict(木=.03, 火=.03, 土=.03, 金=.004, 水=.02)      # 획을 불리는 만큼(글자 크기의 몫). 金은 획이 많아 덜
TONE, INK, SS = (1, .9, .76), (20, 18, 30), 8


def body(ch, size):                         # 글자를 size 칸 안에 꽉 차게(크게 그려 줄인 뒤 반 넘게 찬 칸만)
    f = ImageFont.truetype(FONT, size * SS)
    im = Image.new("L", (size * SS * 2, size * SS * 2))
    ImageDraw.Draw(im).text((size * SS // 2, size * SS // 3), ch, 255, font=f, stroke_width=max(1, round(size * SS * BOLD[ch])))
    im = im.crop(im.getbbox())
    k = size / max(im.size)
    w, h = max(1, round(im.width * k)), max(1, round(im.height * k))
    return np.asarray(im.resize((w, h), Image.BOX)) > 118


def swell(m, r):                            # r칸 둥글게 불린다
    out = np.zeros_like(m)
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy <= r * r + 1:
                out |= np.roll(np.roll(m, dy, 0), dx, 1)
    return out


def main():
    half = sum(c for c, _ in ROWS)
    sheet = Image.new("RGBA", (max(c for c, _ in ROWS) * 5, half * 2))
    y = 0
    for cell, rim in ROWS:
        for i, ch in enumerate(BOLD):
            m = body(ch, cell - rim * 2)
            full = np.zeros((cell, cell), bool)
            t, l = (cell - m.shape[0]) // 2, (cell - m.shape[1]) // 2
            full[t:t + m.shape[0], l:l + m.shape[1]] = m
            a = np.zeros((cell, cell, 4), np.uint8)
            a[swell(full, rim)] = INK + (255,)
            hollow = np.zeros((cell, cell, 4), np.uint8)
            hollow[swell(full, 2)] = INK + (255,)
            hollow[swell(full, 1)] = (255, 255, 255, 255)
            hollow[full] = 0
            sheet.paste(Image.fromarray(hollow), (i * cell, half + y))
            tone = np.array(TONE)[np.minimum(2, np.arange(cell) * 3 // cell)]
            for v in range(3):
                a[..., v][full] = (np.repeat(tone[:, None], cell, 1) * 255)[full]
            sheet.paste(Image.fromarray(a), (i * cell, y))
        y += cell
    sheet.save(OUT, optimize=True)
    print(OUT, sheet.size)


if __name__ == "__main__":
    main()
