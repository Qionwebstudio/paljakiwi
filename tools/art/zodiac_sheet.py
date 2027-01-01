# 12동물 × 4단계를 한 장에 모은다: 분리/<동물><단계>.png(투명)를 같은 한지 바탕에 크기 차례로 놓고 컨셉 이름을 단다.
#   python tools/art/zodiac_sheet.py 분리폴더 결과.png
import os, sys
from PIL import Image, ImageDraw, ImageFont
ROWS = [("쥐", "이슬 쥐,물결꼬리 쥐,물의 지휘자,한밤의 밀물"), ("소", "성돌 송아지,성벽 소,산을 진 임금,산맥을 두른 소"),
 ("호랑이", "아기 호랑이,젊은 호랑이,큰송곳니 임금,산신 호랑이"), ("토끼", "클로버 토끼,새순 활 토끼,민들레 의원,숲의 정령"),
 ("용", "돌알 아기용,돌비늘 용,모래바람 임금,날개 돋은 응룡"), ("뱀", "꼬마 불뱀,불갈기 뱀,불꽃관 임금,불구슬 흰 뱀"),
 ("말", "불똥 망아지,불갈기 말,불칼 장군,별똥별 말"), ("양", "솜돌 양,털뭉치 양,바위갑옷 임금,깨어난 돌거인"),
 ("원숭이", "금방울 원숭이,금치장 멋쟁이,상모 곡예왕,금종 도사"), ("닭", "금깃 병아리,쇠깃털 닭,쌍칼 춤꾼,황금 표창 닌자"),
 ("개", "흙발 강아지,흙벽 개,뼈다귀 문지기,하늘 돌문"), ("돼지", "분홍 아기 돼지,고드름 멧돼지,우물 임금,물고래")]
TALL = [250, 400, 560, 640]                                   # 단계마다 키(칸 높이 820 기준). 옆으로 긴 그림은 너비로 맞춘다
WIDE = [330, 480, 640, 760]
FLOAT = {"소4", "용4", "말4", "원숭이4", "닭4", "돼지4", "뱀4"}       # 떠 있는 영수
W, H, GAP = 2200, 820, 12
def main(src, out):
    font = lambda s: ImageFont.truetype("PaljakiwiLove/assets/fonts/jua-board.ttf", s)
    sheet = Image.new("RGB", (W * 2 + GAP * 3, (H + GAP) * 6 + GAP), (70, 52, 40))
    for r, (name, labels) in enumerate(ROWS):
        im = Image.new("RGB", (W, H), (250, 229, 196)); d = ImageDraw.Draw(im)
        pics = []
        for k in range(4):
            a = Image.open(os.path.join(src, f"{name}{k + 1}.png")).convert("RGBA"); a = a.crop(a.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())
            s = min(TALL[k] / a.height, WIDE[k] / a.width)
            pics.append(a.resize((round(a.width * s), round(a.height * s)), Image.LANCZOS if s < 1.3 else Image.NEAREST))
        total = sum(p.width for p in pics); gap = (W - total - 90) / 3
        if gap < 20:
            f = (W - 90 - 60) / total; pics = [p.resize((round(p.width * f), round(p.height * f)), Image.LANCZOS) for p in pics]; gap = 20
        x = 45
        for k, p in enumerate(pics):
            up = 34 if f"{name}{k + 1}" in FLOAT else 0
            cx, half = x + p.width / 2, p.width * (.36 if up else .44)
            d.ellipse((cx - half, 704 - 20, cx + half, 704 + 20), fill=(176, 134, 98))
            im.paste(p, (round(x), 712 - up - p.height), p)
            t = labels.split(",")[k]; f = font(36); d.text((cx, 775), t, font=f, fill=(92, 58, 36), anchor="mm")
            x += p.width + gap
        d.rounded_rectangle((18, 16, 18 + 46 * len(name) + 44, 86), 20, fill=(150, 84, 46)); d.text((18 + (46 * len(name) + 44) / 2, 51), name, font=font(46), fill=(255, 244, 220), anchor="mm")
        sheet.paste(im, (GAP + r % 2 * (W + GAP), GAP + r // 2 * (H + GAP)))
    sheet.resize((sheet.width // 2, sheet.height // 2), Image.LANCZOS).save(out, optimize=True); print(out, sheet.width // 2, sheet.height // 2)
if __name__ == "__main__": main(*sys.argv[1:3])
