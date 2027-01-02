# 12동물 × 4단계를 한 장에 모은다: 최종/<동물><단계>.png(투명)를 같은 한지 바탕에 크기 차례로 놓고 컨셉 이름을 단다.
#   python tools/art/zodiac_sheet.py 최종폴더 결과.png
import os, sys
from PIL import Image, ImageDraw, ImageFont
ROWS = [("쥐", "이슬 쥐,물결꼬리 쥐,물의 지휘자,한밤의 밀물"), ("소", "성돌 송아지,성벽 소,산을 진 임금,산맥을 두른 소"),
 ("호랑이", "아기 호랑이,젊은 호랑이,큰송곳니 임금,산신 호랑이"), ("토끼", "클로버 토끼,새순 활 토끼,민들레 궁수,봄나비 토끼"),
 ("용", "돌알 아기용,돌비늘 용,모래바람 임금,산맥을 깨운 용왕"), ("뱀", "불씨 뱀,숯불 코브라,불꽃 임금,불구슬 검은 뱀"),
 ("말", "불무늬 망아지,불갈기 말,불칼 장군,별똥별 말"), ("양", "솜돌 양,털뭉치 양,바위갑옷 임금,깨어난 돌거인"),
 ("원숭이", "금방울 원숭이,금치장 멋쟁이,상모 곡예왕,금종 도사"), ("닭", "금깃 병아리,수리검꼬리 닭,쌍칼 춤꾼,황금 표창 닌자"),
 ("개", "흙발 강아지,흙벽 개,뼈다귀 문지기,바위 발톱 지킴이"), ("돼지", "물빛 귀 아기 돼지,고드름 멧돼지,우물 임금,물고래")]
TALL = [250, 400, 560, 640]                                   # 단계마다 키(칸 높이 820 기준). 옆으로 긴 그림은 너비로 맞춘다
WIDE = [330, 480, 640, 760]
CUB = 268                                                     # 새끼는 √(가로×세로)를 모두 같게(2027-01-02 사용자 결정: 가로·세로 길이를 얼추 비슷하게)
def fit(k, w, h): return CUB / (w * h) ** .5 if k == 0 else min(TALL[k] / h, WIDE[k] / w)
GROW = {"토끼1": 1.1, "토끼2": 1.08}                          # 같은 단계의 다른 동물보다 살짝 크게(2027-01-02 사용자 결정. 귀가 길어 몸이 작아 보인다). 게임 픽셀에도 쓴다
SHOW = {"토끼2": 1.18}                                          # 한 장 그림은 키로 맞추어 귀가 긴 토끼가 게임보다 작게 보인다: 이 그림에서만 더 키운다
NATURAL = {"토끼1"}                                             # 네모에 가깝게 늘리지 않고 비율 그대로(늘리면 뚱뚱해 보인다, 2027-01-02 사용자 지적)
FLOAT = {"소4", "호랑이4", "토끼4", "용3", "용4", "돼지4"}                   # 떠 있거나 둘레에 조각이 떠도는 그림(2027-01-02 사용자: 영수는 떠 있어도 됨)
HOVER = {"소4", "용4"}                                          # 몸이 공중에 뜬 그림: 그림자 위로 띄운다
FAR = dict(쥐="0111", 소="0000", 호랑이="0000", 토끼="0111", 용="0111", 뱀="0111", 말="0000", 양="0000", 원숭이="0001", 닭="0101", 개="0000", 돼지="0000")   # 1 = 원거리(rules.lua R.FAR)
W, H, GAP = 2200, 820, 12
def main(src, out):
    font = lambda s: ImageFont.truetype("PaljakiwiLove/assets/fonts/jua-board.ttf", s)
    sheet = Image.new("RGB", (W * 2 + GAP * 3, (H + GAP) * 6 + GAP), (70, 52, 40))
    for r, (name, labels) in enumerate(ROWS):
        im = Image.new("RGB", (W, H), (250, 229, 196)); d = ImageDraw.Draw(im)
        pics = []
        for k in range(4):
            a = Image.open(os.path.join(src, f"{name}{k + 1}.png")).convert("RGBA"); a = a.crop(a.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())
            s = fit(k, a.width, a.height) * SHOW.get(f"{name}{k + 1}", GROW.get(f"{name}{k + 1}", 1))
            pics.append(a.resize((round(a.width * s), round(a.height * s)), Image.LANCZOS if s < 1.3 else Image.NEAREST))
        total = sum(p.width for p in pics); gap = (W - total - 90) / 3
        if gap < 20:
            f = (W - 90 - 60) / total; pics = [p.resize((round(p.width * f), round(p.height * f)), Image.LANCZOS) for p in pics]; gap = 20
        x = 45
        for k, p in enumerate(pics):
            up = 34 if f"{name}{k + 1}" in HOVER else 0
            cx, half = x + p.width / 2, p.width * (.36 if up else .44)
            d.ellipse((cx - half, 704 - 20, cx + half, 704 + 20), fill=(176, 134, 98))
            im.paste(p, (round(x), 712 - up - p.height), p)
            t = labels.split(",")[k]; f = font(36); far = FAR[name][k] == "1"; left = cx - (d.textlength(t, font=f) + 54) / 2
            d.rounded_rectangle((left, 754, left + 46, 796), 12, fill=(66, 122, 190) if far else (196, 78, 52)); d.text((left + 23, 775), "원" if far else "근", font=font(30), fill=(255, 250, 235), anchor="mm")
            d.text((left + 54, 775), t, font=f, fill=(92, 58, 36), anchor="lm")
            x += p.width + gap
        d.rounded_rectangle((18, 16, 18 + 46 * len(name) + 44, 86), 20, fill=(150, 84, 46)); d.text((18 + (46 * len(name) + 44) / 2, 51), name, font=font(46), fill=(255, 244, 220), anchor="mm")
        sheet.paste(im, (GAP + r % 2 * (W + GAP), GAP + r // 2 * (H + GAP)))
    sheet.resize((sheet.width // 2, sheet.height // 2), Image.LANCZOS).save(out, optimize=True); print(out, sheet.width // 2, sheet.height // 2)
if __name__ == "__main__": main(*sys.argv[1:3])
