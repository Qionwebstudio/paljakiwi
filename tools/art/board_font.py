# 명식판 한자 글꼴(2027-01-01): LXGW WenKai TC Bold(OFL)에서 명식판에 쓰는 27자만 남긴다. OFL 규칙대로 고친 글꼴은 이름을 바꾼다(PaljaBoard Kai).
# 실행: python tools/art/board_font.py <LXGWWenKaiTC-Bold.ttf> → PaljakiwiLove/assets/fonts/kai-board.ttf. 그다음 board_glyphs.py를 돌린다
import sys
from fontTools import subset
from fontTools.ttLib import TTFont
o = subset.Options(); o.layout_features = []; o.name_IDs = ["*"]; o.notdef_outline = True
t = TTFont(sys.argv[1]); s = subset.Subsetter(o)
s.populate(text="甲乙丙丁戊己庚辛壬癸子丑寅卯辰巳午未申酉戌亥木火土金水"); s.subset(t)
keep = [n for n in t["name"].names if n.nameID in (0, 13, 14)]
t["name"].names = keep
for i, v in ((1, "PaljaBoard Kai"), (2, "Bold"), (3, "PaljaBoard Kai Bold"), (4, "PaljaBoard Kai Bold"), (5, "Version 1.0"), (6, "PaljaBoardKai-Bold")): t["name"].setName(v, i, 3, 1, 0x409)
t.save("PaljakiwiLove/assets/fonts/kai-board.ttf")
