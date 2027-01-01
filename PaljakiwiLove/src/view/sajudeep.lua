-- 사주 자세히 창(2027-01-01 사용자 요청): 위는 사주 기본 용어 설명, 아래는 내 사주를 그림으로 풀이. 두루마리 안에서 위아래로 넘겨 읽는다.
-- 용어·관계는 전통 명리의 일반적인 설명(docs/SAJU.md), "내 사주"의 성격 글은 게임이 지은 글(saju.lua·daily.lua)이다.
local G = require("src.saju.ganji")
local D = require("src.saju.daily")
local S = require("src.saju.saju")
local P = require("src.view.paper")
local Art = require("src.view.art")
local Wheel = require("src.view.sajuwheel")
local lg = love.graphics
local floor, min, max, abs, pi = math.floor, math.min, math.max, math.abs, math.pi
local DP = { at = 0 }
local K
DP.NOTICE = "사주는 관점에 따라 해석이 다를 수 있으니 재미로만 봐주세요"
local X, W, TOP, H = 68, 584, 226, 912            -- 글이 보이는 곳
local NAMES, LIFE = { "연주", "월주", "일주", "시주" }, { "조상·어린 시절", "부모·청년 시절", "나·배우자", "자식·노년" }
local GOD = { "비견", "겁재", "식신", "상관", "편재", "정재", "편관", "정관", "편인", "정인" }
local GROUP = { "비겁", "식상", "재성", "관성", "인성" }
local GROUP_ME = {
  "비겁이 많은 편이에요. 내 생각과 자존심이 뚜렷하고, 혼자서도 잘 해내는 사람으로 봐요. 마음 맞는 친구와 함께하면 힘이 더 커져요.",
  "식상이 많은 편이에요. 말과 손끝에 재주가 많고, 떠오른 것을 밖으로 보여 줄 때 빛나는 사람으로 봐요.",
  "재성이 많은 편이에요. 현실 감각이 좋고, 기회를 결과로 바꾸는 데 밝은 사람으로 봐요. 욕심을 하나씩만 내면 더 잘 모여요.",
  "관성이 많은 편이에요. 책임감이 강하고 맡은 자리를 지키는 사람으로 봐요. 스스로에게 쉬는 시간도 꼭 주세요.",
  "인성이 많은 편이에요. 배우고 생각하는 힘이 깊고, 도와주는 사람이 곁에 있는 사람으로 봐요. 생각이 끝났으면 바로 해 보세요.",
}
local MAIN = { 9, 5, 0, 1, 4, 2, 3, 5, 6, 7, 4, 8 }      -- 지지의 본기(지지마다 대표 천간): 子癸 丑己 寅甲 卯乙 辰戊 巳丙 午丁 未己 申庚 酉辛 戌戊 亥壬
local STARS = {                                   -- 타고난 별 = 신살의 쉬운 이름
  noble = { "천을귀인", "일간마다 정해진 두 지지가 사주 안에 있으면 붙는 별이에요. 어려울 때 도와주는 사람을 만난다고 봐요.", "도와주는 사람 복" },
  peach = { "도화", "복숭아꽃이라는 뜻이에요. 사람을 끄는 매력과 인기가 있다고 봐요.", "매력과 인기" },
  horse = { "역마", "먼 길을 달리던 말이라는 뜻이에요. 이동과 여행, 변화가 많다고 봐요.", "이동과 여행" },
  canopy = { "화개", "화려한 덮개라는 뜻이에요. 예술과 공부에 깊이 빠져드는 기운으로 봐요.", "예술과 공부" },
  chief = { "괴강", "일주가 庚辰·庚戌·壬辰·壬戌·戊戌일 때 붙어요. 기세가 세고 앞장서는 기질로 봐요.", "센 기세" },
  late = { "없음", "눈에 띄는 별이 없는 사주예요. '노력별'은 게임이 붙인 이름이고, 꾸준히 쌓아 가는 사람이라는 뜻이에요." },
}
local REL = { season = { "방합", { .2, .45, .7 } }, trio = { "삼합", { .8, .5, .05 } }, pair = { "육합", { .2, .55, .28 } }, clash = { "충", { .8, .24, .16 } }, punish = { "형", { .5, .28, .68 } }, self = { "자형", { .5, .28, .68 } } }

-- ── 내용: { h = 높이, draw = function(y) } 차례로. 사주가 바뀔 때만 새로 만든다 ──
local items, tall, seen = {}, 0, nil
local function add(h, draw) items[#items + 1] = { h = h, draw = draw, y = tall }; tall = tall + h end
local function gap(h) tall = tall + h end
local function para(s, c, size, x, w)
  size, x, w = size or 26, x or X, w or W
  add(P.height(s, w, size) + 6, function(y) P.text(s, x, y, w, "left", size, c) end)
end
local function head(s, note)
  gap(20)
  add(52, function(y)
    P.ball(X + 12, y + 20, 9, { 1, .8, .3 }, { .6, .34, .06 })
    P.text(s, X + 32, y, W, "left", 36, P.GOLD)
    if note then P.text(note, X + 44 + P.width(s, 36), y + 10, W, "left", 22, P.RED) end      -- 부제는 빨간 글씨(2027-01-01 사용자 요청)
  end)
end
local function banner(s, sub)
  gap(36)
  add(112, function(y)
    P.box(X, y, W, 92, { .5, .24, .16 }, 20, { .32, .14, .08 })
    P.text(s, X, y + 10, W, "center", 42, { 1, .88, .55 }); P.text(sub, X, y + 58, W, "center", 22, { 1, .93, .8 })
  end)
end
local function chip(x, y, w, h, el, hanja, name, sub)
  P.box(x, y, w, h, P.EL[el + 1], 10, { .42, .28, .18 })
  P.hanja(hanja, x + w / 2, y + 26, 38); P.text(name, x, y + 46, w, "center", 22)
  if sub then P.text(sub, x - 6, y + 69, w + 12, "center", sub == "원숭이" and 18 or 20) end
end
local function fours(p, y0, top, bottom)            -- 내 네 기둥(명식판 기둥 그림) + 기둥마다 위·아래 글
  return function(y)
    for i = 1, 4 do
      local x = X + (i - 1) * 148
      top(i, x, y); K.pillar(p[i], x + 32, y + y0, 76); bottom(i, x, y + y0 + K.pillarH(76) + 8)
    end
  end
end
-- ── 용어 설명에 쓰는 표(전통 명리) ──
-- 십신 열 가지: 갈래마다 { 이름, 사이, 뜻 } 둘(음양이 같은 것 · 다른 것)
local GODS = {
  { "내가 둘이 되는 사이 · 나와 같은 오행", { "비견", "어깨를 나란히 한 친구예요. 독립심과 자존심, 내 힘으로 서는 기운이에요." }, { "겁재", "겨루는 형제예요. 승부욕이 세고, 돈과 사람을 나눠 가질 일도 생긴다고 봐요." } },
  { "내가 낳는 오행 · 밖으로 내보내는 힘", { "식신", "먹을 복과 여유예요. 좋아하는 것을 꾸준히 만들어 내는 재주예요." }, { "상관", "톡톡 튀는 말솜씨와 끼예요. 틀을 깨는 힘이라 답답한 규칙과는 부딪힌다고 봐요." } },
  { "내가 이기는 오행 · 내 손으로 다루는 것", { "편재", "크게 움직이는 돈이에요. 사업과 기회, 넓은 사람 사이를 뜻해요." }, { "정재", "차곡차곡 모으는 돈이에요. 월급과 저축, 성실함을 뜻해요." } },
  { "나를 이기는 오행 · 나를 다잡는 것", { "편관", "센 압박과 도전이에요. 견뎌 내면 결단력과 카리스마가 된다고 봐요. 칠살이라고도 해요." }, { "정관", "바른 규칙이에요. 직장과 명예, 맡은 일을 지키는 책임감이에요." } },
  { "나를 낳는 오행 · 나를 채워 주는 것", { "편인", "남다른 생각과 직감이에요. 특별한 기술과 깊은 취미를 뜻해요." }, { "정인", "어머니 같은 도움이에요. 공부와 자격증, 나를 아껴 주는 사람을 뜻해요." } },
}
-- 지지끼리의 사이: { 원 그림, 이름, 부제, 설명 }
local CIRCLES = {
  { "pair", "육합", "짝꿍 둘", "나란한 줄로 이어지는 두 동물이에요. 옛사람들은 그달에 북두칠성이 가리키는 자리와 해가 머무는 자리를 짝지었어요. 그래서 서로 끌리고 마음이 맞는 사이로 봐요." },
  { "trio", "삼합", "한 팀 셋", "네 칸씩 떨어진 세 동물이 세모를 이뤄요. 한 기운이 태어나고(첫째), 가장 세지고(둘째), 거두어지는(셋째) 자리라서, 셋이 모이면 그 오행이 아주 커져요." },
  { "season", "방합", "이웃 셋", "옆에 나란히 앉은 세 동물이에요. 같은 계절, 같은 방향을 나눠 가진 가족 같은 사이예요. 봄은 목, 여름은 화, 가을은 금, 겨울은 수예요." },
  { "clash", "충", "정반대 둘", "원에서 똑바로 마주 보는 두 동물이에요. 계절도 방향도 정반대라 부딪혀요. 나쁜 것만은 아니고, 이사·이직처럼 멈춘 것을 움직이는 변화로 봐요." },
  { "punish", "형", "부대끼는 사이", "세 동물이 서로 힘을 겨루는 寅巳申·丑戌未와, 예의를 잃기 쉬운 子卯예요. 힘이 넘쳐 다투기 쉬우니, 깎고 다듬어 바로잡는 사이로 봐요." },
  { "self", "자형", "같은 글자 둘", "辰·午·酉·亥는 같은 글자가 둘이면 스스로 부대껴요. 남이 아니라 나를 몰아세우는 모습이라, 쉬어 가라는 뜻으로 읽어요." },
}
-- 신살: 삼합 묶음마다 도화·역마·화개 글자(daily.lua의 표). 寅午戌부터
local TRIO_ROWS = {}
for k, n in ipairs({ 2, 4, 3, 1 }) do TRIO_ROWS[k] = { G.trios[n], D.SIGNS[1][n], D.SIGNS[2][n], D.SIGNS[3][n] } end
local NOBLE_ROWS = { { { 0, 4, 6 }, 1, 7 }, { { 1, 5 }, 0, 8 }, { { 2, 3 }, 11, 9 }, { { 7 }, 6, 2 }, { { 8, 9 }, 5, 3 } }      -- 천을귀인: 일간 → 두 지지
local WHY = {
  peach = { "子·午·卯·酉 네 글자만 도화가 돼요. 계절 한가운데에서 기운이 활짝 핀 글자예요. 삼합의 첫 글자 바로 다음 자리인데, 갓 태어난 기운이 몸을 씻고 곱게 꾸미는 때라고 해요. 그래서 눈길을 끄는 매력과 인기로 읽어요." },
  horse = { "寅·申·巳·亥 네 글자만 역마가 돼요. 계절이 막 시작되는, 출발하는 글자예요. 삼합의 첫 글자와 정반대에서 부딪히는(충) 자리라 가만히 있지 못하고 달려 나가요. 그래서 이동·여행·변화로 읽어요." },
  canopy = { "辰·戌·丑·未 네 글자만 화개가 돼요. 계절을 마무리하며 거두어 담는 창고 글자예요. 삼합의 마지막 글자로, 화려한 기운을 덮개로 덮어 안에 간직해요. 그래서 혼자 깊이 파고드는 예술·공부·마음공부로 읽어요." },
}
local function small(b, x, y, r) P.ball(x, y, r, P.EL[G.branchElement(b) + 1]); P.animal(b, x, y, r * 1.7) end
local function tag(s, x, y, c, size) size = size or 26; local w = P.width(s, size) + 26; P.box(x, y, w, size + 14, { 1, .97, .9 }, 11, c); P.text(s, x, y + 6, w, "center", size, c); return w end
local function card(h, draw) add(h + 12, function(y) P.box(X, y, W, h, P.CARD, 16); draw(y) end) end
local function terms(p)
  local me = G.stem(p[3])
  head("사주팔자가 뭐예요?")
  para("태어난 해·달·날·시각을 네 개의 기둥으로 세운 것이 사주예요. 기둥마다 글자가 두 개씩, 모두 여덟 글자라서 팔자라고 불러요.")
  gap(8)
  add(K.pillarH(76) + 104, fours(p, 36, function(i, x, y) P.text(NAMES[i], x, y, 140, "center", 26, i == 3 and P.RED or P.BROWN) end,
    function(i, x, y) P.text(({ "태어난 해", "태어난 달", "태어난 날", "태어난 시" })[i], x, y, 140, "center", 22, P.SOFT); P.text(LIFE[i], x - 4, y + 26, 148, "center", 20, P.BROWN) end))
  para("이 그림이 바로 내 여덟 글자예요. 맨 아래 글은 기둥마다 주로 살펴보는 것이에요.", P.SOFT, 22)
  head("일간", "바로 '나'를 뜻하는 글자")
  para("태어난 날(일주)의 위쪽 글자를 일간이라고 해요. 사주에서는 이 글자를 '나'로 놓고, 나머지 일곱 글자가 나와 어떤 사이인지 살펴요.")
  gap(6)
  card(92, function(y)
    P.ball(X + 58, y + 46, 35, P.EL[G.stemElement(p[3]) + 1]); P.hanja(G.stems[me + 1], X + 58, y + 46, 50)
    P.text("내 일간은 " .. G.stemNames[me + 1] .. G.elementNames[G.stemElement(p[3]) + 1], X + 112, y + 14, 450, "left", 30, P.RED)
    P.text(S.define(p), X + 112, y + 52, 450, "left", 24)
  end)
  head("천간", "위쪽 글자 열 개")
  para("하늘의 기운을 나타내요. 겉으로 드러나는 모습과 생각을 봐요.")
  add(92, function(y) for s = 0, 9 do chip(X + s * 58.6, y + 4, 54, 76, floor(s / 2), G.stems[s + 1], G.stemNames[s + 1]) end end)
  head("지지", "아래쪽 글자 열두 개")
  para("땅의 기운을 나타내요. 열두 띠 동물이 바로 이 지지예요. 속마음과 놓인 자리를 봐요.")
  add(216, function(y) for b = 0, 11 do                -- 명식판처럼: 한자와 한글은 왼쪽, 동물은 오른쪽 아래
    local x, y2 = X + b % 6 * 98, y + 4 + floor(b / 6) * 106
    P.box(x, y2, 92, 98, P.EL[G.branchElement(b) + 1], 10, { .42, .28, .18 })
    P.hanja(G.branches[b + 1], x + 27, y2 + 28, 38); P.text(G.branchNames[b + 1], x + 1, y2 + 50, 50, "center", 22)
    P.animal(b, x + 65, y2 + 69, 50)
  end end)
  head("음양", "두 가지 결")
  para("같은 나무라도 양은 큰 나무처럼 크게 드러나고, 음은 꽃과 덩굴처럼 섬세해요. 천간도 지지도 양과 음이 번갈아 나와요. 어느 쪽이 더 좋은 것은 아니에요.")
  gap(6)
  for yin = 0, 1 do card(76, function(y)
    P.box(X + 10, y + 12, 62, 52, yin == 0 and { 1, .84, .42 } or { .47, .42, .66 }, 14); P.text(yin == 0 and "양" or "음", X + 10, y + 21, 62, "center", 30, yin == 1 and { 1, .97, .9 } or nil)
    for i = 0, 4 do P.hanja(G.stems[i * 2 + yin + 1], X + 100 + i * 42, y + 38, 36, P.PEN[i + 1]) end
    lg.setColor(.8, .58, .36); lg.rectangle("fill", X + 300, y + 16, 2, 44)
    for i = 0, 5 do local b = i * 2 + yin; P.hanja(G.branches[b + 1], X + 332 + i * 44, y + 38, 36, P.PEN[G.branchElement(b) + 1]) end
  end) end
  head("오행", "세상을 이루는 다섯 기운")
  local like = { "나무. 자라나고 도전하는 기운", "불. 뜨겁게 표현하는 기운", "흙. 품어 주고 지키는 기운", "쇠. 맺고 끊는 결단의 기운", "물. 지혜롭고 유연한 기운" }
  for e = 0, 4 do add(46, function(y)
    P.ball(X + 24, y + 20, 19, P.EL[e + 1]); P.hanja(G.elementHanja[e + 1], X + 24, y + 20, 28)
    P.text(G.elementNames[e + 1], X + 56, y + 4, 40, "left", 28, P.PEN[e + 1]); P.text(like[e + 1], X + 100, y + 6, 480, "left", 26)
  end) end
  head("상생과 상극", "오행이 만나는 법")
  para("초록 화살표는 상생이에요. 나무가 불을 키우듯 다음 기운을 도와요. 붉은 화살표는 상극이에요. 물이 불을 끄듯 눌러요. 나쁜 것이 아니라 넘치지 않게 잡아 주는 사이예요.")
  add(330, function(y) P.wheel(X + W / 2, y + 170, 122, { 36, 36, 36, 36, 36 }, G.elementHanja, function(e) return G.elementNames[e + 1] end) end)
  -- 십신
  head("십신", "나와 다른 글자의 사이")
  para("일간인 '나'를 기준으로 나머지 일곱 글자에 붙이는 열 가지 이름이에요. 두 가지만 보면 정해져요.")
  gap(4)
  para("1. 오행: 나와 같은지, 내가 낳는지, 내가 이기는지, 나를 이기는지, 나를 낳는지. 여기서 다섯 갈래가 나와요.", nil, 24, X + 14, W - 14)
  para("2. 음양: 나와 같으면 앞 이름, 다르면 뒤 이름이에요. '편'은 한쪽으로 치우쳐 센 것, '정'은 음양이 짝을 이뤄 고른 것을 뜻해요.", nil, 24, X + 14, W - 14)
  gap(8)
  card(150, function(y)
    P.text("내 일간 " .. G.stemNames[me + 1] .. "에게 열 천간은 이런 사이예요", X, y + 10, W, "center", 23, P.RED)
    for s = 0, 9 do
      local x, mine2 = X + 12 + s * 56.4, s == me
      P.box(x, y + 46, 52, 54, P.EL[floor(s / 2) + 1], 10, mine2 and P.RED or { .42, .28, .18 }); P.hanja(G.stems[s + 1], x + 26, y + 73, 36)
      P.text(GOD[D.god(me, s)], x - 6, y + 108, 64, "center", 20, mine2 and P.RED or P.BROWN)
    end
  end)
  for i = 1, 5 do
    local g = GODS[i]
    local h1, h2 = P.height(g[2][2], W - 124, 23), P.height(g[3][2], W - 124, 23)
    card(64 + h1 + h2 + 16, function(y)
      local w = tag(GROUP[i], X + 14, y + 12, P.GOLD); P.text(g[1], X + 26 + w, y + 20, W - w - 30, "left", 22, P.SOFT)
      local y2 = y + 62
      for k = 2, 3 do P.text(g[k][1], X + 18, y2, 80, "left", 25, P.RED); P.text(g[k][2], X + 104, y2 + 1, W - 124, "left", 23); y2 = y2 + (k == 2 and h1 or h2) + 6 end
    end)
  end
  -- 합·충·형
  head("합·충·형", "지지끼리의 사이")
  para("열두 동물을 시계처럼 둥글게 놓으면 보여요. 쥐가 12시예요. 선이나 띠로 이어진 동물이 한 묶음이고, 차례로 환해져요.")
  gap(8)
  for _, c in ipairs(CIRCLES) do
    local h = max(312, 124 + P.height(c[4], 262, 23))
    card(h, function(y)
      local now, ink, el = Wheel.draw(c[1], X + 154, y + h / 2, 112, 23, love.timer.getTime())
      tag(c[2], X + 308, y + 16, REL[c[1]][2], 28); P.text(c[3], X + 346 + P.width(c[2], 28), y + 26, 180, "left", 22, P.RED)
      P.text(now.name .. (el and " → " .. el or ""), X + 308, y + 66, 270, "left", 26, ink)
      P.text(c[4], X + 308, y + 106, 262, "left", 23)
    end)
  end
  -- 신살
  head("신살", "게임 속 '타고난 별'")
  para("특정한 글자가 짝을 이룰 때 옛사람들이 붙인 별 이름이에요. 무서운 것이 아니라 성격의 양념 같은 것이에요. 게임에서는 쉬운 이름으로 바꿔서 보여 줘요.")
  gap(4)
  para("도화·역마·화개는 이렇게 찾아요", P.GOLD, 28)
  para("1. 내 띠(연지)와 태어난 날의 지지(일지)가 어느 세 동물 묶음(삼합)에 드는지 봐요.", nil, 24, X + 14, W - 14)
  para("2. 그 줄의 도화·역마·화개 동물이 내 다른 기둥에 있으면 그 별을 타고난 거예요.", nil, 24, X + 14, W - 14)
  gap(6)
  card(4 * 66 + 58, function(y)
    P.text("내 띠·일지", X + 10, y + 14, 210, "center", 24, P.SOFT)
    for k = 1, 3 do P.text(({ "도화", "역마", "화개" })[k], X + 250 + (k - 1) * 110, y + 12, 110, "center", 26, P.GOLD) end
    for n = 1, 4 do
      local r, y2 = TRIO_ROWS[n], y + 84 + (n - 1) * 66
      lg.setColor(.9, .76, .58); lg.rectangle("fill", X + 14, y2 - 34, W - 28, 2)
      for k = 1, 3 do small(r[1][k], X + 48 + (k - 1) * 64, y2, 25) end
      P.arrow(X + 212, y2, X + 250, y2, 0, 0, P.SOFT, 4)
      for k = 1, 3 do small(r[k + 1], X + 305 + (k - 1) * 110, y2, 25) end
    end
  end)
  para("예: 말띠라면 첫 줄이에요. 다른 기둥에 토끼(卯)가 있으면 도화, 원숭이(申)가 있으면 역마, 개(戌)가 있으면 화개예요.", P.SOFT, 22)
  for _, k in ipairs({ "peach", "horse", "canopy", "noble", "chief" }) do
    local s = STARS[k]
    local text = WHY[k] and WHY[k][1] or k == "noble" and "천을은 하늘에서 가장 귀하다는 별 이름이에요. 그 별이 돌보는 자리가 일간마다 두 글자씩 정해져 있고, 내 지지에 있으면 어려울 때 도와주는 사람을 만난다고 봐요. 낮에 돕는 귀인과 밤에 돕는 귀인이라 둘이에요."
      or "일주가 庚辰·庚戌·壬辰·壬戌·戊戌인 날에 붙어요. 辰과 戌은 하늘의 우두머리 별(괴·강)이 머무는 자리라고 해요. 그 위에 양의 센 천간이 앉아 기세가 아주 강해요. 그래서 앞장서는 힘과 카리스마로 읽어요."
    local h = P.height(text, W - 40, 23)
    local more = k == "noble" and 92 or 0
    gap(4)
    card(h + 72 + more, function(y)
      P.pic("star", X + 32, y + 32, 36); P.text(s[1], X + 58, y + 15, 200, "left", 28, P.GOLD); P.text("= " .. D.STARS[k][1] .. " · " .. s[3], X + 70 + P.width(s[1], 28), y + 19, 380, "left", 23, P.RED)
      if more > 0 then
        for n = 1, 5 do
          local r, x = NOBLE_ROWS[n], X + 14 + (n - 1) * 112
          P.box(x, y + 58, 106, 76, { .97, .88, .74 }, 10)
          for q = 1, #r[1] do P.hanja(G.stems[r[1][q] + 1], x + 53 + (q - (#r[1] + 1) / 2) * 28, y + 76, 26, P.PEN[floor(r[1][q] / 2) + 1]) end
          small(r[2], x + 31, y + 112, 18); small(r[3], x + 75, y + 112, 18)
        end
      end
      P.text(text, X + 20, y + 58 + more, W - 40, "left", 23)
    end)
  end
  -- 만세력
  head("만세력과 절기", "왜 내 띠가 다르지?")
  para("만세력은 날짜를 간지로 바꿔 주는 달력이에요. 사주를 볼 때는 대부분 이 만세력을 써요.")
  gap(6)
  para("사주의 해는 1월 1일이나 설날이 아니라 입춘(2월 4일쯤)에 바뀌어요. 달도 1일이 아니라 경칩·청명 같은 절기에 바뀌어요. 그래서 1월이나 2월 초에 태어났으면, 평소 알던 띠와 다르게 지난해 동물로 나올 수 있어요. 틀린 것이 아니라 세는 기준이 다른 거예요.")
  -- 대운
  head("대운", "10년마다 바뀌는 큰 흐름")
  para("사주가 타고난 씨앗이라면 대운은 그 씨앗이 지나는 계절이에요. 10년마다 새 기둥 하나가 찾아와 내 여덟 글자와 만나요. '크게 좋은 운'이라는 뜻이 아니라 '큰 단위의 운'이라는 뜻이에요.")
  gap(8)
  para("어디서 시작해요?", P.GOLD, 28)
  para("태어난 달의 기둥(월주)이에요. 달은 계절을 뜻하니까, 다음 계절로 한 칸씩 걸어가는 셈이에요.", nil, 24)
  gap(8)
  para("왜 남녀가 달라요?", P.GOLD, 28)
  para("옛사람들은 남자를 양, 여자를 음으로 봤어요. 태어난 해의 음양과 맞으면 앞으로, 어긋나면 뒤로 걸어가요.", nil, 24)
  gap(6)
  card(150, function(y)
    P.text("양의 해 (甲丙戊庚壬)", X + 110, y + 12, 230, "center", 22, P.SOFT); P.text("음의 해 (乙丁己辛癸)", X + 345, y + 12, 230, "center", 22, P.SOFT)
    for k = 1, 2 do
      local y2 = y + 44 + (k - 1) * 50
      P.text(k == 1 and "남자" or "여자", X + 16, y2 + 6, 90, "center", 26)
      for q = 1, 2 do
        local go = k == q
        P.box(X + 120 + (q - 1) * 235, y2, 210, 42, go and { .8, .93, .74 } or { .99, .86, .74 }, 12); P.text(go and "앞으로 →" or "← 뒤로", X + 120 + (q - 1) * 235, y2 + 7, 210, "center", 24, go and P.PEN[1] or P.PEN[2])
      end
    end
  end)
  para("몇 살에 바뀌어요?", P.GOLD, 28)
  para("태어난 날에서 걸어갈 쪽의 절기까지 며칠인지 세어 3으로 나눠요. 한 달 30일이 10년에 해당하니 사흘이 1년이 되는 거예요. 9일이면 세 살, 열세 살, 스물세 살마다 바뀌어요.", nil, 24)
  gap(8)
  para("어떻게 읽어요?", P.GOLD, 28)
  para("새 기둥의 글자가 나와 어떤 십신인지 봐요. 앞의 5년은 위 글자, 뒤의 5년은 아래 글자를 더 살피기도 해요. 해마다 바뀌는 작은 흐름은 세운이라고 불러요. 대운이 큰길이라면 세운은 그날의 날씨예요.", nil, 24)
end
-- 대운 십 년의 주제: 천간이 나와 맺는 갈래(문구는 게임이 지은 것)
local TEN = { "내 힘으로 서고 친구가 늘어나는 때", "재주를 펼치고 표현하는 때", "일한 만큼 결과와 돈이 모이는 때", "맡은 일이 커지고 이름이 알려지는 때", "배우고 도움받으며 속을 채우는 때" }
local function myLuck(p, info)
  DP.luckAt = tall
  head("내 대운", "10년마다 걷는 길")
  if info.sex == 0 then
    para("남자인지 여자인지에 따라 걷는 방향이 달라요. 골라 주세요.")
    add(96, function(y) for k = 1, 2 do
      local x = X + 60 + (k - 1) * 240
      local dy = y > TOP - 10 and y + 76 < TOP + H and K.button("sex", k, x, y, 224, 84) and 4 or 0
      P.button(x, y + 6 + dy, 224, 64, k == 1 and "남자" or "여자", false, 32)
    end end)
    return
  end
  local d = info.date
  if not d then para("태어난 날 기록이 없어 대운을 셀 수 없어요."); return end
  local luck = S.luck(p, d[1], d[2], d[3], d[4], info.sex)
  local age, me = info.year - d[1] + 1, G.stem(p[3])
  local at = 0
  for i = 1, #luck.cards do if age >= luck.start + (i - 1) * 10 then at = i end end
  para((G.stem(p[1]) % 2 == 0 and "양" or "음") .. "의 해에 난 " .. (info.sex == 1 and "남자" or "여자") .. "라서 " .. (luck.forward and "앞으로" or "뒤로") .. " 걸어요. " .. (luck.forward and "다음" or "지난") .. " 절기까지 약 " .. floor(luck.days + .5) .. "일이라 " .. luck.start .. "살부터 10년마다 바뀌어요.")
  gap(6)
  local half = K.pillarH(66) + 96
  add(half * 2 + 8, function(y) for i = 1, 8 do
    local x, y2, now = X + (i - 1) % 4 * 148, y + floor((i - 1) / 4) * half, i == at
    P.box(x, y2, 140, half - 10, now and { 1, .9, .55 } or P.CARD, 14, now and P.RED or nil)
    P.text(luck.start + (i - 1) * 10 .. "살~" .. (now and " 지금" or ""), x, y2 + 8, 140, "center", 23, now and P.RED or P.BROWN)
    K.pillar(luck.cards[i], x + 37, y2 + 38, 66)
    P.text(GOD[D.god(me, G.stem(luck.cards[i]))] .. "·" .. GOD[D.god(me, MAIN[G.branch(luck.cards[i]) + 1])], x - 4, y2 + half - 44, 148, "center", 21)
  end end)
  if at > 0 then
    local c = luck.cards[at]
    local a, b = (floor(G.stem(c) / 2) - floor(me / 2)) % 5 + 1, (floor(MAIN[G.branch(c) + 1] / 2) - floor(me / 2)) % 5 + 1
    para("지금은 " .. G.stemNames[G.stem(c) + 1] .. G.branchNames[G.branch(c) + 1] .. " 대운이에요. " .. TEN[a] .. (a == b and "로, 위아래 글자가 같은 쪽이라 그 흐름이 더 뚜렷해요." or "이고, 뒤로 갈수록 " .. TEN[b] .. "가 돼요."))
  else para("아직 첫 대운이 오기 전이에요. 그때까지는 태어난 달의 기둥으로 봐요.") end
  para("나이는 세는나이예요. 보는 곳마다 한 살쯤 다를 수 있어요.", P.SOFT, 22)
end
local function mine(p, when, info)
  local me, el = G.stem(p[3]), G.stemElement(p[3])
  local t = D.read(p)
  local function groupOf(stem) return (floor(stem / 2) - el) % 5 + 1 end
  banner("내 사주 풀이", when)
  head("여덟 글자와 십신")
  add(K.pillarH(76) + 108, fours(p, 62, function(i, x, y)
    P.text(NAMES[i], x, y, 140, "center", 24, P.SOFT); P.text(i == 3 and "나" or GOD[D.god(me, G.stem(p[i]))], x, y + 28, 140, "center", 26, i == 3 and P.RED or P.BROWN)
  end, function(i, x, y) P.text(GOD[D.god(me, MAIN[G.branch(p[i]) + 1])], x, y, 140, "center", 26) end))
  para("위는 천간, 아래는 지지가 나와 맺는 사이예요. 지지는 그 안의 대표 기운(본기)으로 봤어요.", P.SOFT, 22)
  head("나는 어떤 사람?")
  add(132, function(y)
    P.box(X, y, W, 120, P.CARD, 16)
    P.ball(X + 66, y + 60, 46, P.EL[el + 1]); P.hanja(G.stems[me + 1], X + 66, y + 60, 64)
    P.text(t.who, X + 130, y + 18, 440, "left", 34, P.GOLD); P.text(t.nick, X + 130, y + 62, 440, "left", 34)
  end)
  para(S.dayStory(p))
  -- 오행
  head("내 오행 저울")
  local c, r, top = t.counts, {}, 1
  for e = 1, 5 do r[e] = 24 + min(5, c[e]) * 7; top = max(top, c[e]) end
  add(196, function(y)
    for e = 1, 5 do
      local x, h = X + 30 + (e - 1) * 110, 110 * c[e] / top
      P.box(x, y + 30, 84, 114, { .9, .78, .62, .55 }, 10, false)
      if c[e] > 0 then P.box(x, y + 144 - h, 84, h, P.EL[e], 10, { .42, .28, .18 }) end
      P.text(c[e] .. "개", x, y, 84, "center", 24, c[e] > 0 and P.BROWN or P.SOFT); P.text(G.elementNames[e] .. " " .. G.elementHanja[e], x, y + 150, 84, "center", 26, P.PEN[e])
    end
  end)
  local most, least = S.most(c), S.least(c)
  para(S.elementMuch[most + 1]); gap(8)
  if c[least + 1] < c[most + 1] then para(S.elementLack[least + 1]) end
  gap(10)
  add(350, function(y) P.wheel(X + W / 2, y + 180, 124, r, G.elementHanja, function(e) return c[e + 1] .. "개" end) end)
  para("공이 클수록 내게 많은 기운이에요. 초록 화살표를 따라가면 그 기운이 어디로 이어지는지 보여요.", P.SOFT, 22)
  -- 힘의 균형
  local g, help = { 0, 0, 0, 0, 0 }, 0
  for i = 1, 4 do
    if i ~= 3 then local k = groupOf(G.stem(p[i])); g[k] = g[k] + 1 end
    local k = groupOf(MAIN[G.branch(p[i]) + 1]); g[k] = g[k] + 1
  end
  help = g[1] + g[5]
  head("나를 돕는 힘, 내가 쓰는 힘")
  add(104, function(y)
    local w = W * help / 7
    P.box(X, y + 34, W, 40, { .95, .66, .45 }, 12); if help > 0 then P.box(X, y + 34, w, 40, P.EL[el + 1], 12) end
    P.text("돕는 글자 " .. help, X, y, 300, "left", 26, P.PEN[el + 1]); P.text("쓰는 글자 " .. 7 - help, X + 284, y, 300, "right", 26, { .76, .36, .12 })
  end)
  para((help >= 5 and "나를 돕는 글자가 많은 '신강' 쪽이에요. 기운이 넘치니 밖으로 움직이고 나누면 좋다고 봐요." or help <= 2 and "내 힘을 쓰게 하는 글자가 많은 '신약' 쪽이에요. 무리하기보다 잘 쉬고, 도움을 받으며 가면 좋다고 봐요." or "돕는 힘과 쓰는 힘이 비슷한 편이에요. 어느 쪽으로도 잘 맞춰 가는 사주로 봐요.")
    .. " 글자 수만 센 간단한 셈이라, 전통 풀이에서는 태어난 달의 힘까지 더 살펴요.")
  -- 십신 갈래
  head("내 십신 다섯 갈래")
  local big = 1
  for i = 2, 5 do if g[i] > g[big] then big = i end end
  for i = 1, 5 do add(42, function(y)
    P.text(GROUP[i], X, y + 2, 80, "left", 26, g[i] == g[big] and P.RED or P.BROWN)
    for n = 1, 7 do P.ball(X + 108 + (n - 1) * 44, y + 18, 13, n <= g[i] and P.EL[(el + i - 1) % 5 + 1] or { .93, .83, .68 }, n <= g[i] and P.BROWN or P.EDGE) end
    P.text(g[i] .. "개", X + 430, y + 2, 100, "left", 26, g[i] == g[big] and P.RED or P.BROWN)
  end) end
  for i = 1, 5 do if g[i] == g[big] then gap(6); para(GROUP_ME[i]) end end      -- 같은 수로 가장 많은 갈래는 모두
  -- 지지끼리의 사이
  head("내 지지끼리의 사이")
  local arcs, why, b = {}, {}, {}
  for i = 1, 4 do b[i] = G.branch(p[i]) end
  local function label(i) return NAMES[i]:sub(1, 3) .. "지 " .. G.branchNames[b[i] + 1] end
  for i = 1, 3 do for j = i + 1, 4 do
    local k = G.sixPair(b[i], b[j]) and "pair" or G.clash(b[i], b[j]) and "clash" or G.selfPunish(b[i], b[j]) and "self" or G.punish(b[i], b[j]) and "punish"
    if k then
      arcs[#arcs + 1] = { i, j, k }
      why[#why + 1] = { k, label(i) .. " · " .. label(j) .. ": " .. (k == "pair" and "서로 짝이 되어 마음이 잘 맞는 자리예요." or k == "clash" and "부딪히며 변화가 생기는 자리예요. 움직일수록 새 길이 열려요." or k == "self" and "같은 글자가 부대껴요. 스스로를 너무 몰아세우지 않으면 좋아요." or "서로 다듬는 자리예요. 말 한마디를 고르면 더 단단해져요.") }
    end
  end end
  for n = 1, 4 do
    local hit = {}
    for i = 1, 4 do for q = 1, 3 do if G.trios[n][q] == b[i] then hit[q] = true end end end
    if hit[1] and hit[2] and hit[3] then why[#why + 1] = { "trio", "세 글자가 모여 " .. G.elementNames[G.branchElement(G.trios[n][2]) + 1] .. " 기운을 크게 이루어요." } end
  end
  add(206, function(y)
    for _, a in ipairs(arcs) do
      local x1, x2, c2 = X + 74 + (a[1] - 1) * 146, X + 74 + (a[2] - 1) * 146, REL[a[3]][2]
      local rise = 28 + (a[2] - a[1]) * 20
      lg.setColor(c2[1], c2[2], c2[3]); lg.setLineWidth(5)
      local px, py
      for q = 0, 16 do local t2 = q / 16; local x, y2 = x1 + (x2 - x1) * t2, y + 116 - 4 * t2 * (1 - t2) * rise; if px then lg.line(px, py, x, y2) end; px, py = x, y2 end
      local s = REL[a[3]][1]; local w = P.width(s, 22) + 18
      P.box((x1 + x2) / 2 - w / 2, y + 100 - rise, w, 30, { 1, .97, .9 }, 9, c2); P.text(s, (x1 + x2) / 2 - w / 2, y + 102 - rise, w, "center", 22, c2)
    end
    for i = 1, 4 do
      local x = X + 74 + (i - 1) * 146
      P.ball(x, y + 142, 32, P.EL[G.branchElement(p[i]) + 1]); P.hanja(G.branches[b[i] + 1], x, y + 142, 46)
      P.text(NAMES[i]:sub(1, 3) .. "지 · " .. G.animalNames[b[i] + 1], x - 72, y + 178, 144, "center", 22, P.SOFT)
    end
  end)
  if #why == 0 then para("크게 부딪히거나 묶이는 글자가 없어요. 네 자리가 저마다 편안하게 제 일을 하는 사주로 봐요.") end
  for _, w in ipairs(why) do
    local h = P.height(w[2], W - 84, 24)
    add(max(44, h) + 8, function(y) P.box(X, y, 70, 34, { 1, .97, .9 }, 10, REL[w[1]][2]); P.text(REL[w[1]][1], X, y + 4, 70, "center", 23, REL[w[1]][2]); P.text(w[2], X + 84, y + 2, W - 84, "left", 24) end)
  end
  -- 별
  head("내가 타고난 별")
  for _, k in ipairs(t.stars) do
    local s, h = STARS[k], P.height(STARS[k][2], W - 116, 24)
    local full = max(108, h + 62)
    add(full + 10, function(y)
      P.box(X, y, W, full, P.CARD, 16); P.pic("star", X + 52, y + full / 2, 72)
      P.text(D.STARS[k][1], X + 102, y + 12, 220, "left", 30, P.GOLD); P.text(k == "late" and "다른 별 없음" or "전통 이름 " .. s[1], X + 112 + P.width(D.STARS[k][1], 30), y + 17, 300, "left", 22, P.SOFT)
      P.text(s[2], X + 102, y + 50, W - 116, "left", 24)
    end)
  end
  myLuck(p, info)
  -- 띠
  head("나의 띠", G.animalNames[t.zodiac + 1] .. "띠")
  local story, h = S.animalStories[t.zodiac + 1], P.height(S.animalStories[t.zodiac + 1], W - 150, 25)
  add(max(150, h) + 6, function(y) lg.setColor(1, 1, 1); Art.stand(Art.get("cubs/" .. G.animalIds[t.zodiac + 1]), X + 66, y + 136, 124, true); P.text(story, X + 146, y + 4, W - 150, "left", 25) end)
  para("잘 맞는 띠: " .. t.friends .. " (삼합과 육합으로 봤어요)", P.SOFT, 24)
  gap(30)
  add(60, function(y) P.text(DP.NOTICE, X, y, W, "center", 22, P.RED) end)
  gap(20)
end

function DP.init(kit) K = kit end
local function build(p, when, info)
  if seen and seen[1] == p[1] and seen[2] == p[2] and seen[3] == p[3] and seen[4] == p[4] and seen.when == when and seen.sex == info.sex and seen.year == info.year then return end
  seen = { p[1], p[2], p[3], p[4], when = when, sex = info.sex, year = info.year }
  items, tall = {}, 0
  terms(p); DP.mineAt = tall; mine(p, when, info)
end
local T = { on = false }
local function limit() return max(0, tall - H) end
function DP.open() DP.at, DP.v, T.on = 0, nil, false end
function DP.draw(p, when, info)                    -- info: date 태어난 { 년, 월, 일, 시 }(모르면 nil) · sex · year 올해
  build(p, when, info)
  lg.setLineStyle("smooth")
  P.scroll()
  P.text("사주 자세히 보기", 0, 116, 720, "center", 42, P.GOLD)
  P.box(X - 8, 170, W + 16, 42, { .99, .87, .62 }, 14, { .82, .36, .2 }); P.text(DP.NOTICE, X - 8, 179, W + 16, "center", 21, P.RED)
  if not T.on and DP.v then DP.at = DP.at + DP.v; DP.v = abs(DP.v) > .6 and DP.v * .95 or nil end
  DP.at = max(0, min(limit(), DP.at))
  K.button("deepBody", nil, 40, TOP, 640, H)
  local sx, sy, sw, sh = lg.getScissor()
  local ax, ay = lg.transformPoint(40, TOP); local ex, ey = lg.transformPoint(680, TOP + H)
  lg.intersectScissor(ax, ay, ex - ax, ey - ay)
  for i = 1, #items do
    local it = items[i]
    local y = TOP + it.y - DP.at
    if y < TOP + H and y + it.h > TOP then it.draw(y) end
  end
  lg.setScissor(); if sx then lg.setScissor(sx, sy, sw, sh) end
  local bh = max(50, H * H / tall)                 -- 넘김 막대
  lg.setColor(.8, .62, .42, .5); lg.rectangle("fill", 662, TOP + 4, 8, H - 8, 4)
  lg.setColor(.62, .36, .18); lg.rectangle("fill", 662, TOP + 4 + (H - 8 - bh) * DP.at / max(1, limit()), 8, bh, 4)
  local dy = K.button("sajuDeep", nil, 230, 1150, 260, 104) and 4 or 0
  P.button(240, 1164 + dy, 240, 70, "닫기", true)
  if DP.at < DP.mineAt - 200 then                   -- 긴 용어를 건너뛰고 내 풀이로
    dy = K.button("sajuJump", nil, 486, 1156, 190, 92) and 4 or 0
    P.button(496, 1172 + dy, 170, 54, "내 풀이로", false, 26)
  end
  lg.setLineStyle("rough")
end
function DP.jump() DP.at, DP.v = DP.mineAt + 30, nil end
-- 손짓: 끌어서 넘기기
function DP.press(id, y) if id ~= "deepBody" then return false end; T.on, T.y0, T.y, T.from, T.v, DP.v = true, y, y, DP.at, 0, nil; return true end
function DP.move(y) if not T.on then return false end; T.v, T.y = T.y - y, y; DP.at = max(0, min(limit(), T.from + T.y0 - y)); return true end
function DP.release() if T.on then T.on, DP.v = false, T.v end end
function DP.cancel() T.on = false end
function DP.wheel(n) DP.v, DP.at = nil, max(0, min(limit(), DP.at - n * 110)) end
return DP
