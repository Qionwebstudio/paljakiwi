-- 내 사주 창(시작할 때 읽고, 프로필을 누르면 다시 나온다) · 오늘의 운세 창 · 사주 자세히 창 연결(2027-01-01). 풀이는 src/saju/daily.lua, 여기서는 그리기만 한다.
-- 운세와 사주 자세히(sajudeep.lua)는 명식판처럼 고화질 두루마리(paper.lua), 내 사주는 밝은 픽셀 창(skin.lua)이다.
-- 단추 id(main.lua가 받는다): profile(닫기) · sajuDeep(사주 자세히 열고 닫기) · sajuJump(내 풀이로) · birthBack(다시 고르기) · start(시작) · fate(운세 창 열고 닫기) · fateDay(0 오늘, 1 내일)
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local M = require("src.game.map")
local D = require("src.saju.daily")
local S = require("src.saju.saju")
local Art = require("src.view.art")
local P = require("src.view.paper")
local DP = require("src.view.sajudeep")
local lg = love.graphics
local floor, sin, abs = math.floor, math.sin, math.abs
local SV = {}                                     -- SV.date: 오늘 { year, month, day, wday, num }. main.lua가 채운다
local K
local X, W = 36, 648
local WEEK = { "일", "월", "화", "수", "목", "금", "토" }
local AREA_ART = { "money", "love", "health" }
local HOURS = { "자", "축", "인", "묘", "진", "사", "오", "미", "신", "유", "술", "해" }

-- 운세 구슬 아이콘(20×20, 글자 줄 대신 계산으로): 보랏빛 구슬 + 별 + 금 받침
local function orb()
  local rows = {}
  for y = 0, 19 do
    local row = {}
    for x = 0, 19 do
      local dx, dy = x - 9.5, y - 8
      local d, c = math.sqrt(dx * dx + dy * dy), "."
      if d <= 7.2 then c = (dx + dy > 5) and "d" or "p" elseif d <= 8.3 then c = "k" end
      local sx, sy = abs(dx) - .5, abs(y - 8)
      if sx + sy <= 1 or sx == 0 and sy <= 4 or sy == 0 and sx <= 3 then c = "y" end
      if (x == 5 and (y == 4 or y == 5)) or (x == 6 and y == 3) then c = "w" end
      if y >= 15 then
        local half = y == 15 and 5 or y == 16 and 5 or y == 17 and 6 or 7
        local a = abs(dx)
        c = a < half - .5 and (y == 19 and "k" or y == 15 and "o" or "g") or a < half + .5 and "k" or "."
      end
      row[#row + 1] = c
    end
    rows[#rows + 1] = table.concat(row)
  end
  return Art.glyph(rows, { k = K.INK, p = { .55, .36, .82 }, d = { .39, .24, .63 }, y = { 1, .9, .45 }, w = { 1, 1, 1 }, g = K.GOLD, o = { .8, .55, .2 } })
end
function SV.init(kit)
  K = kit
  SV.orb = orb()
  P.load(); DP.init(kit)
end
local function color(c, a) c = K.skin.fill(c); lg.setColor(c[1], c[2], c[3], a or 1) end

-- 사주를 모르는 저장(연습 모드)은 입력 화면에 놓인 생일로 본다
function SV.natal(g) return g and g.natal[3] >= 0 and g.natal or K.birth() end
-- 풀이는 사주나 날짜가 바뀔 때만 새로 만든다
local function sameCards(a, p) return a and a[1] == p[1] and a[2] == p[2] and a[3] == p[3] and a[4] == p[4] end
local seen, page
local function read(p)
  if not sameCards(seen, p) then
    seen, page = { p[1], p[2], p[3], p[4] }, D.read(p)
    page.tag = G.animalNames[page.zodiac + 1] .. "띠 · " .. G.elementNames[page.element + 1] .. "의 기운"
    local top, pair = {}, {}                        -- 가장 많은 오행(같으면 모두). 하나뿐이면 그 동물 이름까지
    for e = 0, 4 do if page.counts[e + 1] == page.counts[page.most + 1] then top[#top + 1] = G.elementNames[e + 1] end end
    for a = 0, 11 do if G.branchElement(a) == page.most then pair[#pair + 1] = G.animalNames[a + 1] end end
    page.best = table.concat(top, "·") .. " 동물이 잘 맞음" .. (#top == 1 and ": " .. table.concat(pair, "·") or "")
  end
  return page
end
-- after: 0 오늘, 1 내일. 날마다 한 번만 만든다
local made = {}
function SV.day(p, after)
  local d, m = SV.date, made[after]
  if not m or not sameCards(m.cards, p) or m.num ~= d.num then
    local at = os.date("*t", os.time({ year = d.year, month = d.month, day = d.day + after, hour = 12 }))
    m = { cards = { p[1], p[2], p[3], p[4] }, num = d.num, read = D.fortune(p, at.year, at.month, at.day) }
    m.read.date = ("%d월 %d일 %s요일"):format(at.month, at.day, WEEK[at.wday])
    made[after] = m
  end
  return m.read
end

-- 태어난 때 두 줄: 날짜 · 시. 생일을 저장하지 않던 옛 저장은 사주로 거꾸로 찾는다(하나로 정해질 때만)
local born = {}
local function birthOf(g, p)
  local d = g and g.birth or not g and K.birthDate() or nil
  if d and d[1] <= 0 then d = nil end
  if d and sameCards(born.cards, p) and born.y == d[1] and born.m == d[2] and born.d == d[3] and born.h == d[4] then return born end
  if not d and sameCards(born.cards, p) and not born.y then return born end
  born = { cards = { p[1], p[2], p[3], p[4] } }
  if d then born.y, born.m, born.d, born.h = d[1], d[2], d[3], d[4] else d = S.findDate(p) end
  born.date = d and { d[1], d[2], d[3], d[4] or p[4] >= 0 and G.branch(p[4]) or -1 } or nil
  born.day = d and ("%d년 %d월 %d일"):format(d[1], d[2], d[3]) or "태어난 날 기록 없음"
  local h = d and d[4] or not born.y and G.branch(p[4])
  born.hour = born.y and h < 0 and "태어난 시 모름" or HOURS[h + 1] .. "시 " .. K.hourSpan(h)
  born.both = born.day .. " · " .. born.hour
  return born
end

-- 네 기둥: 위 천간, 아래 지지
local NAMES = { "연", "월", "일", "시" }
local function pillars(p, x, y)
  for i = 1, 4 do
    local cx, c = x + (i - 1) * 84, p[i]
    K.text(NAMES[i], cx, y, 72, "center", 24, K.CREAM)
    for k = 0, 1 do
      local e = (k == 0 and G.stemElement(c) or G.branchElement(c)) + 1
      local by = y + 36 + k * 70
      K.box(cx + 4, by, 64, 64, K.ELEMENT[e], 8)
      K.text(k == 0 and G.stems[c % 10 + 1] or G.branches[c % 12 + 1], cx + 4, by + 8, 64, "center", 48, K.INK)
    end
  end
end
local function push(id, x, y, w, h, c, label)
  local dy = K.button(id, nil, x, y - 4, w, h + 10) and 4 or 0
  K.box(x, y + dy, w, h, c, 14); K.text(label, x, y + h / 2 - 17 + dy, w, "center", 36, c == K.GOLD and K.INK or K.CREAM)
end
-- 한 줄을 그 폭에 꽉 차게: 들어가는 가장 큰 글자로
local FIT = { 72, 48, 36 }
local function wide(s, x, y, w, h, c)
  for _, f in ipairs(FIT) do
    local font = K.font[f]
    if f == 36 or font:getWidth(s) <= w then K.text(s, x, y + floor((h - font:getHeight()) / 2), w + 8, "left", f, c); return end
  end
end
local function small(s, x, y, w, align, c) c = K.skin.pen(c); K.skin.setFont(K.small); lg.setColor(c[1], c[2], c[3]); K.skin.printf(s, x, y, w, align) end

local info = {}
-- first: 처음 시작할 때(다시·시작 단추). lead: 첫 대장 동물(옛 저장을 이어 하면 그 동물)
function SV.draw(p, first, lead, g)
  local b = birthOf(g, p)
  if SV.deep then                                  -- 대운: 태어난 날과 남·여, 올해
    info.date, info.sex, info.year = b.date, g and g.sex or not g and K.sex() or 0, SV.date and SV.date.year or tonumber(os.date("%Y"))
    DP.draw(p, b.both, info); return
  end
  local t = read(p)
  local animal = lead or t.zodiac
  if not first then K.veil() end
  K.sheet("내 사주", 10, 50, 700, 1212)
  local dy = K.button("sajuDeep", nil, 494, 14, 220, 66) and 3 or 0       -- 오른쪽 위 작은 단추
  K.box(500, 24 + dy, 208, 42, K.GOLD, 8); small("사주 자세히 보기", 500, 33 + dy, 208, "center", K.INK)
  -- 나는 누구: 두 줄을 크게
  K.box(X - 8, 92, W + 16, 200, K.CARD, 14)
  color(K.ELEMENT[t.element + 1], .3); K.prect(X, 100, 148, 184, 8)
  lg.setColor(0, 0, 0, .18); lg.ellipse("fill", X + 74, 262, 48, 10)
  lg.setColor(1, 1, 1); Art.stand(Art.get("cubs/" .. G.animalIds[animal + 1]), X + 74, 262 - abs(sin(K.time() * 3)) * 8, 126, true)
  wide(t.who, 196, 100, 484, 68, K.GOLD); wide(t.nick, 196, 168, 484, 68, K.CREAM)
  K.text(t.tag, 196, 246, 484, "left", 24, K.ELEMENT[t.element + 1])
  -- 사주 여덟 글자 · 태어난 날과 기운
  pillars(p, X, 304)
  small("태어난 날", 384, 308, 300, "left", K.GOLD)
  small(b.day, 384, 338, 312, "left", K.CREAM); small(b.hour, 384, 368, 312, "left", K.CREAM)
  for e = 1, 5 do                                 -- 오행마다 글자 수만큼 칸
    local x, n = 384 + (e - 1) * 61, t.counts[e]
    for k = 1, 3 do if k <= n then color(K.ELEMENT[e]) else color(K.LINE) end; K.prect(x, 446 - k * 14, 50, 11, 0) end
    K.text(G.elementHanja[e], x, 448, 50, "center", 36, K.ELEMENT[e])
  end
  -- 성격 · 연애 · 돈 · 단짝
  K.text(t.story, X, 494, W, "left", 24, K.CREAM)
  for i = 1, 3 do
    local y = 604 + (i - 1) * 42
    K.text(i == 1 and "연애" or i == 2 and "돈" or "단짝", X, y, 90, "left", 24, K.GOLD)
    K.text(i == 1 and t.love or i == 2 and t.money or t.friends, 128, y, 560, "left", 24, K.CREAM)
  end
  -- 게임 안에서: 오행 공격력 · 첫 대장
  K.box(X - 8, 740, W + 16, 162, K.CARD, 14)
  K.text("오행 공격력", X + 14, 752, 300, "left", 24, K.GOLD); K.text("글자마다 +1%", X + 306, 752, 328, "right", 24, K.DIM)
  K.natalChips(p, X + 8, 794, W - 16, 52, 24)
  K.text(t.best, X + 8, 858, W - 16, "center", 24, K.CREAM)
  K.box(X - 8, 912, W + 16, 148, K.CARD, 14)
  K.text("첫 대장", X + 14, 922, 130, "left", 24, K.GOLD); K.text(G.animalNames[animal + 1], X + 154, 922, 480, "left", 24, K.CREAM)
  K.text("특징", X + 14, 968, 130, "left", 24, K.GOLD); K.text(R.TRAIT[animal], X + 154, 968, 480, "left", 24, K.CREAM)
  K.text("고향", X + 14, 1014, 130, "left", 24, K.GOLD); K.text(M.REGIONS[t.element + 1].name, X + 154, 1014, 480, "left", 24, K.CREAM)
  color(K.ELEMENT[2], .2); K.prect(X - 8, 1070, W + 16, 72, 10); color(K.ELEMENT[2]); K.pframe(X - 8, 1070, W + 16, 72, 10, 2)
  small("사주는 관점에 따라 해석이 다를 수 있으니\n재미로만 봐주세요", X - 8, 1078, W + 16, "center", K.ELEMENT[2])
  if first then push("birthBack", X, 1156, 210, 84, K.LINE, "다시 고르기"); push("start", X + 230, 1156, W - 230, 84, K.GOLD, "시작")
  else push("profile", 220, 1156, 280, 84, K.GOLD, "닫기") end
end

-- 운세 창(2027-01-01 사용자 요청: 명식판처럼 고화질, Codex 그림): 오늘·내일 칸, 내 생일과 작은 명식, 총운, 재물·연애·건강
SV.ahead = 0                                      -- 보고 있는 날: 0 오늘, 1 내일
local TABS = { "오늘의 운세", "내일의 운세" }
function SV.drawFate(g)
  local p = SV.natal(g)
  local b, t, me = birthOf(g.natal[3] >= 0 and g or nil, p), SV.day(p, SV.ahead), read(p)
  K.veil(); lg.setLineStyle("smooth")
  K.button("panel", nil, 0, 0, 720, 1280)
  P.scroll()
  for n = 0, 1 do
    local x, on = 66 + n * 300, n == SV.ahead
    local dy = K.button("fateDay", n, x - 4, 110, 296, 92) and 3 or 0
    P.button(x, 118 + dy, 288, 70, nil, on)
    P.text(TABS[n + 1], x, 122 + dy, 288, "center", 32, on and P.BROWN or P.SOFT); P.text(SV.day(p, n).date, x, 158 + dy, 288, "center", 21, on and P.BROWN or P.SOFT)
  end
  -- 나: 생일 · 띠 · 작은 명식
  P.text(b.day, 72, 212, 340, "left", 31); P.text(b.hour, 72, 252, 340, "left", 24, P.SOFT); P.text(me.tag, 72, 286, 340, "left", 25, P.PEN[me.element + 1])
  for i = 1, 4 do
    local x = 430 + (i - 1) * 57
    K.pillar(p[i], x, 210, 52); P.text(NAMES[i], x, 210 + K.pillarH(52) + 1, 52, "center", 18, P.SOFT)
  end
  -- 총운
  local y = 352
  P.box(62, y, 596, 388, P.CARD, 20)
  P.pic("total", 126, y + 62, 104)
  P.text("총운", 192, y + 18, 90, "left", 30, P.GOLD); P.stars(290, y + 36, 34, t.total)
  P.text(t.title, 192, y + 58, 450, "left", 42, P.BROWN)
  P.text(t.story, 86, y + 122, 550, "left", 26, P.BROWN)
  for k = 1, 3 do
    y = 750 + (k - 1) * 134
    P.box(62, y, 596, 126, P.CARD, 20)
    P.pic(AREA_ART[k], 122, y + 63, 96)
    P.text(D.AREAS[k][1], 186, y + 12, 120, "left", 29, P.GOLD); P.stars(304, y + 29, 30, t.stars[k])
    P.text(t.lines[k], 186, y + 50, 458, "left", 24, P.BROWN)
  end
  local dy = K.button("fate", nil, 230, 1150, 260, 104) and 4 or 0
  P.button(240, 1166 + dy, 240, 70, "닫기", true)
  lg.setLineStyle("rough")
end
-- 사주 자세히 창 열고 닫기 · 넘기기(main.lua가 V.scroll()로 부른다)
function SV.toggleDeep() SV.deep = not SV.deep; if SV.deep then DP.open() end end
SV.jump = DP.jump
function SV.press(id, _, _, y) return DP.press(id, y) end
function SV.move(y) return DP.move(y) end
function SV.release() DP.release() end
function SV.cancel() DP.cancel() end
function SV.wheel(n) DP.wheel(n) end
SV.deepView = DP
-- 메뉴의 새 소식 점: 오늘 아직 안 봤다
function SV.news(g) return SV.date and g.fateDay ~= SV.date.num end
function SV.look(g) if SV.date then g.fateDay = SV.date.num end end
return SV
