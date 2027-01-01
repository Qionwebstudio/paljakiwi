-- 사주 자세히 창(2027-01-01 사용자 요청): 위는 사주 기본 용어 설명, 아래는 내 사주를 그림으로 풀이. 두루마리 안에서 위아래로 넘겨 읽는다.
-- 용어·관계는 전통 명리의 일반적인 설명(docs/SAJU.md), "내 사주"의 성격 글은 게임이 지은 글(saju.lua·daily.lua)이다.
local G = require("src.saju.ganji")
local D = require("src.saju.daily")
local S = require("src.saju.saju")
local P = require("src.view.paper")
local Art = require("src.view.art")
local lg = love.graphics
local floor, min, max, abs, pi = math.floor, math.min, math.max, math.abs, math.pi
local DP = { at = 0 }
local K
DP.NOTICE = "사주는 관점에 따라 해석이 다를 수 있으니 재미로만 봐주세요"
local X, W, TOP, H = 68, 584, 226, 912            -- 글이 보이는 곳
local NAMES, LIFE = { "연주", "월주", "일주", "시주" }, { "조상·어린 시절", "부모·청년 시절", "나·배우자", "자식·노년" }
local GOD = { "비견", "겁재", "식신", "상관", "편재", "정재", "편관", "정관", "편인", "정인" }
local GROUP = { "비겁", "식상", "재성", "관성", "인성" }
local GROUP_TEXT = {
  "비견·겁재 · 나와 같은 오행. 친구, 경쟁, 스스로 서는 힘",
  "식신·상관 · 내가 낳는 오행. 말솜씨, 재주, 표현하는 힘",
  "편재·정재 · 내가 이기는 오행. 돈, 결과를 만드는 힘",
  "편관·정관 · 나를 이기는 오행. 일, 규칙, 책임지는 힘",
  "편인·정인 · 나를 낳는 오행. 공부, 도움받는 힘",
}
local GROUP_ME = {
  "비겁이 많은 편이에요. 내 생각과 자존심이 뚜렷하고, 혼자서도 잘 해내는 사람으로 봐요. 마음 맞는 친구와 함께하면 힘이 더 커져요.",
  "식상이 많은 편이에요. 말과 손끝에 재주가 많고, 떠오른 것을 밖으로 보여 줄 때 빛나는 사람으로 봐요.",
  "재성이 많은 편이에요. 현실 감각이 좋고, 기회를 결과로 바꾸는 데 밝은 사람으로 봐요. 욕심을 하나씩만 내면 더 잘 모여요.",
  "관성이 많은 편이에요. 책임감이 강하고 맡은 자리를 지키는 사람으로 봐요. 스스로에게 쉬는 시간도 꼭 주세요.",
  "인성이 많은 편이에요. 배우고 생각하는 힘이 깊고, 도와주는 사람이 곁에 있는 사람으로 봐요. 생각이 끝났으면 바로 해 보세요.",
}
local MAIN = { 9, 5, 0, 1, 4, 2, 3, 5, 6, 7, 4, 8 }      -- 지지의 본기(지지마다 대표 천간): 子癸 丑己 寅甲 卯乙 辰戊 巳丙 午丁 未己 申庚 酉辛 戌戊 亥壬
local STARS = {                                   -- 타고난 별 = 신살의 쉬운 이름
  noble = { "천을귀인", "일간마다 정해진 두 지지가 사주 안에 있으면 붙는 별이에요. 어려울 때 도와주는 사람을 만난다고 봐요." },
  peach = { "도화", "복숭아꽃이라는 뜻이에요. 사람을 끄는 매력과 인기가 있다고 봐요." },
  horse = { "역마", "먼 길을 달리던 말이라는 뜻이에요. 이동과 여행, 변화가 많다고 봐요." },
  canopy = { "화개", "화려한 덮개라는 뜻이에요. 예술과 공부에 깊이 빠져드는 기운으로 봐요." },
  chief = { "괴강", "일주가 庚辰·庚戌·壬辰·壬戌·戊戌일 때 붙어요. 기세가 세고 앞장서는 기질로 봐요." },
  late = { "없음", "눈에 띄는 별이 없는 사주예요. '노력별'은 게임이 붙인 이름이고, 꾸준히 쌓아 가는 사람이라는 뜻이에요." },
}
local REL = { trio = { "삼합", { .8, .5, .05 } }, pair = { "육합", { .2, .55, .28 } }, clash = { "충", { .8, .24, .16 } }, punish = { "형", { .5, .28, .68 } }, self = { "자형", { .5, .28, .68 } } }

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
    if note then P.text(note, X + 44 + P.width(s, 36), y + 10, W, "left", 22, P.SOFT) end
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
local function terms(p)
  head("사주팔자가 뭐예요?")
  para("태어난 해·달·날·시각을 네 개의 기둥으로 세운 것이 사주예요. 기둥마다 글자가 두 개씩, 모두 여덟 글자라서 팔자라고 불러요.")
  gap(8)
  add(K.pillarH(76) + 104, fours(p, 36, function(i, x, y) P.text(NAMES[i], x, y, 140, "center", 26, i == 3 and P.RED or P.BROWN) end,
    function(i, x, y) P.text(({ "태어난 해", "태어난 달", "태어난 날", "태어난 시" })[i], x, y, 140, "center", 22, P.SOFT); P.text(LIFE[i], x - 4, y + 26, 148, "center", 20, P.BROWN) end))
  para("이 그림이 바로 내 여덟 글자예요. 맨 아래 글은 기둥마다 주로 살펴보는 것이에요.", P.SOFT, 22)
  head("천간", "위쪽 글자 열 개")
  para("하늘의 기운을 나타내요. 겉으로 드러나는 모습과 생각을 봐요.")
  add(92, function(y) for s = 0, 9 do chip(X + s * 58.6, y + 4, 54, 76, floor(s / 2), G.stems[s + 1], G.stemNames[s + 1]) end end)
  head("지지", "아래쪽 글자 열두 개")
  para("땅의 기운을 나타내요. 열두 띠 동물이 바로 이 지지예요. 속마음과 놓인 자리를 봐요.")
  add(216, function(y) for b = 0, 11 do chip(X + b % 6 * 98, y + 4 + floor(b / 6) * 106, 92, 98, G.branchElement(b), G.branches[b + 1], G.branchNames[b + 1], G.animalNames[b + 1]) end end)
  head("오행", "세상을 이루는 다섯 기운")
  local like = { "나무. 자라나고 도전하는 기운", "불. 뜨겁게 표현하는 기운", "흙. 품어 주고 지키는 기운", "쇠. 맺고 끊는 결단의 기운", "물. 지혜롭고 유연한 기운" }
  for e = 0, 4 do add(46, function(y)
    P.ball(X + 24, y + 20, 19, P.EL[e + 1]); P.hanja(G.elementHanja[e + 1], X + 24, y + 20, 28)
    P.text(G.elementNames[e + 1], X + 56, y + 4, 40, "left", 28, P.PEN[e + 1]); P.text(like[e + 1], X + 100, y + 6, 480, "left", 26)
  end) end
  head("상생과 상극", "오행이 만나는 법")
  para("초록 화살표는 상생이에요. 나무가 불을 키우듯 다음 기운을 도와요. 붉은 화살표는 상극이에요. 물이 불을 끄듯 눌러요. 나쁜 것이 아니라 넘치지 않게 잡아 주는 사이예요.")
  add(330, function(y) P.wheel(X + W / 2, y + 170, 122, { 36, 36, 36, 36, 36 }, G.elementHanja, function(e) return G.elementNames[e + 1] end) end)
  head("음과 양")
  para("같은 나무라도 양은 큰 나무처럼 크게 드러나고, 음은 꽃과 덩굴처럼 섬세해요. 천간도 지지도 양과 음이 번갈아 나와요. 어느 쪽이 더 좋은 것은 아니에요.")
  head("일간", "바로 '나'를 뜻하는 글자")
  para("태어난 날의 위쪽 글자를 일간이라고 해요. 사주에서는 이 글자를 '나'로 놓고, 나머지 일곱 글자가 나와 어떤 사이인지 살펴요.")
  head("십신", "나와 다른 글자의 사이")
  para("일간을 기준으로 나머지 글자에 붙이는 열 가지 이름이에요. 둘씩 묶어 다섯 갈래로 봐요.")
  for i = 1, 5 do add(70, function(y)
    P.box(X, y + 2, 82, 56, P.SHADE, 12); P.text(GROUP[i], X, y + 14, 82, "center", 26)
    P.text(GROUP_TEXT[i], X + 96, y, W - 96, "left", 23)
  end) end
  head("합·충·형", "지지끼리의 사이")
  para("육합은 두 글자가 짝이 되는 사이, 삼합은 세 글자가 모여 한 기운을 크게 이루는 사이예요. 충은 정반대 글자가 부딪혀 변화를 부르는 사이, 형은 서로 부대끼며 다듬는 사이예요. 같은 글자가 부대끼면 자형이라고 해요.")
  head("신살", "게임 속 '타고난 별'")
  para("특정한 글자 조합에 옛사람들이 붙인 별 이름이에요. 게임에서는 쉬운 이름으로 바꿔서 보여 줘요.")
  for _, k in ipairs({ "noble", "peach", "horse", "canopy", "chief" }) do
    local s, h = STARS[k], P.height(STARS[k][2], W - 20, 23)
    add(h + 48, function(y) P.pic("star", X + 16, y + 18, 32); P.text(s[1], X + 40, y + 2, 200, "left", 27, P.GOLD); P.text("= " .. D.STARS[k][1], X + 52 + P.width(s[1], 27), y + 4, 300, "left", 24, P.SOFT); P.text(s[2], X + 20, y + 36, W - 20, "left", 23) end)
  end
  head("만세력과 절기")
  para("만세력은 날짜를 간지로 바꿔 주는 달력이에요. 사주의 해는 1월 1일이 아니라 입춘(2월 4일쯤)에 바뀌고, 달은 경칩·청명 같은 절기에 바뀌어요. 그래서 1월생은 띠가 지난해 동물일 수 있어요.")
  head("시진")
  para("옛날에는 하루를 두 시간씩 열둘로 나눴어요. 우리나라 시계는 해의 움직임보다 30분쯤 빨라서, 자시는 밤 11시 30분부터 새벽 1시 30분까지로 봐요.")
  head("대운")
  para("10년마다 바뀌는 큰 흐름이에요. 태어난 달의 기둥에서 시작해 차례로 이어져요. 성별에 따라 흐르는 방향이 달라서 여기서는 계산하지 않아요.")
end
local function mine(p, when)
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
local function build(p, when)
  if seen and seen[1] == p[1] and seen[2] == p[2] and seen[3] == p[3] and seen[4] == p[4] and seen.when == when then return end
  seen = { p[1], p[2], p[3], p[4], when = when }
  items, tall = {}, 0
  terms(p); DP.mineAt = tall; mine(p, when)
end
local T = { on = false }
local function limit() return max(0, tall - H) end
function DP.open() DP.at, DP.v, T.on = 0, nil, false end
function DP.draw(p, when)
  build(p, when)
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
