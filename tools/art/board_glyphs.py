# 명식판 글자 자리표 만들기(2027-01-01): 손그림 글자(ui/myeongsik-glyphs·-hangul)와 똑같은 자리·크기로 글꼴 글자를 놓기 위한 수치를 잰다.
# 저장소 루트에서 실행: python tools/art/board_glyphs.py → PaljakiwiLove/src/view/boardglyphs.lua
#   x·y = 글자 칠해진 범위의 가운데(글자 크기 1 기준, y는 기준선에서 위로), size = 그 범위의 긴 변
#   ox·oy·fit = 손그림에서 칠해진 범위가 256칸 가운데에서 비켜난 정도와 긴 변(본체 204칸 = 1)
from fontTools.ttLib import TTFont
from fontTools.pens.boundsPen import BoundsPen
from PIL import Image
U = "ArtConcepts/2027-01-01_명식판글꼴글씨/손그림글자/"
F = "PaljakiwiLove/assets/fonts/"
H = [("甲乙丙丁戊己庚辛壬癸", "stem-%02d"), ("子丑寅卯辰巳午未申酉戌亥", "branch-%02d"), ("木火土金水", "element-%d")]
K = [("갑을병정무기경신임계", "stem-%02d"), ("자축인묘진사오미신유술해", "branch-%02d"), ("양", "yang"), ("음", "yin")]
NAME = {"stem-%02d": "stem", "branch-%02d": "branch", "element-%d": "element"}
def rows(font, folder, sets):
    t = TTFont(F + font); g, cm, em = t.getGlyphSet(), t.getBestCmap(), t["head"].unitsPerEm
    for chars, pat in sets:
        out = []
        for i, c in enumerate(chars):
            p = BoundsPen(g); g[cm[ord(c)]].draw(p); x0, y0, x1, y1 = [v / em for v in p.bounds]
            a = Image.open(U + folder + (pat % i if "%" in pat else pat) + ".png").convert("RGBA").getchannel("A").resize((256, 256))
            b = a.point(lambda v: 255 if v > 100 else 0).getbbox()
            out.append('{ "%s", %.4f, %.4f, %.4f, %.4f, %.4f, %.4f }' % (c, (x0 + x1) / 2, (y0 + y1) / 2, max(x1 - x0, y1 - y0),
                       ((b[0] + b[2]) / 2 - 128) / 204, ((b[1] + b[3]) / 2 - 128) / 204, max(b[2] - b[0], b[3] - b[1]) / 204))
        yield NAME.get(pat, pat), out
with open("PaljakiwiLove/src/view/boardglyphs.lua", "w", encoding="utf-8", newline="\n") as f:
    f.write("-- 명식판 글자 자리표: tools/art/board_glyphs.py가 만든다(손으로 고치지 않는다). { 글자, x, y, size, ox, oy, fit } 뜻은 그 파일에\nreturn {\n")
    for key, font, folder, sets in (("hanja", "kai-board.ttf", "myeongsik-glyphs/", H), ("hangul", "gangwonedu-bold.ttf", "myeongsik-hangul/", K)):
        f.write("  %s = {\n" % key)
        for name, out in rows(font, folder, sets): f.write("    %s = {\n      %s },\n" % (name, ",\n      ".join(out)))
        f.write("  },\n")
    f.write("}\n")
