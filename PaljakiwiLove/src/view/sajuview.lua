-- 내 사주 창(시작할 때 읽고, 프로필을 누르면 다시 나온다)과 오늘의 운세 창(2027-01-01). 풀이는 src/saju/daily.lua, 여기서는 그리기만 한다.
-- 단추 id(main.lua가 받는다): profile(닫기) · bag(부적) · birthBack(다시 고르기) · start(시작) · fate(운세 창 열고 닫기) · fateDay(0 오늘, 1 내일)
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local M = require("src.game.map")
local D = require("src.saju.daily")
local S = require("src.saju.saju")
local Art = require("src.view.art")
local lg = love.graphics
local floor, sin, abs = math.floor, math.sin, math.abs
local SV = {}                                     -- SV.date: 오늘 { year, month, day, wday, num }. main.lua가 채운다
local K
local X, W = 36, 648
local WEEK = { "일", "월", "화", "수", "목", "금", "토" }
local AREA_COLOR = { 4, 2, 1 }                    -- 재물운·연애운·건강운 이름표의 오행 색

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
local STAR = { "....k....", "...kyk...", "...kyk...", "kkkyyykkk", "kyyyyyyyk", ".kyyyyyk.", ".kyyyyyk.", "kyykkkyyk", "kkk...kkk" }
function SV.init(kit)
  K = kit
  SV.orb = orb()
  SV.star = Art.glyph(STAR, { k = K.INK, y = K.GOLD })
  SV.starOff = Art.glyph(STAR, { k = K.INK, y = K.LINE })
end
local function color(c, a) lg.setColor(c[1], c[2], c[3], a or 1) end
local function star(x, y, size, on) lg.setColor(1, 1, 1); Art.center(on and SV.star or SV.starOff, x, y, size) end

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

-- 네 기둥: 위 천간, 아래 지지. 일간(나)에 하얀 테두리
local NAMES = { "연", "월", "일", "시" }
local function pillars(p, x, y)
  for i = 1, 4 do
    local cx, c = x + (i - 1) * 88, p[i]
    K.text(NAMES[i], cx, y, 72, "center", 24, i == 3 and K.GOLD or K.CREAM)
    for k = 0, 1 do
      local e = c < 0 and 0 or (k == 0 and G.stemElement(c) or G.branchElement(c)) + 1
      local by = y + 38 + k * 70
      K.box(cx + 4, by, 64, 64, e > 0 and K.ELEMENT[e] or K.INK, 8)
      if e > 0 then K.text(k == 0 and G.stems[c % 10 + 1] or G.branches[c % 12 + 1], cx + 4, by + 8, 64, "center", 48, K.INK) end
      if i == 3 and k == 0 then color(K.CREAM); K.pframe(cx, by - 4, 72, 72, 8, 4) end
    end
  end
end
local function push(id, x, y, w, h, c, label)
  local dy = K.button(id, nil, x, y - 4, w, h + 10) and 4 or 0
  K.box(x, y + dy, w, h, c, 14); K.text(label, x, y + h / 2 - 17 + dy, w, "center", 36, c == K.GOLD and K.INK or K.CREAM)
end

-- first: 처음 시작할 때(다시·시작 단추). lead: 첫 대장 동물(옛 저장을 이어 하면 그 동물)
function SV.draw(p, first, lead)
  local t = read(p)
  local animal = lead or t.zodiac
  if not first then K.veil(); color(K.INK); K.prect(0, 0, 720, 1280, 0) end
  K.outlined("내 사주", 0, 22, 720, "center", 48, K.GOLD)
  -- 나는 누구
  K.box(X, 88, W, 190, K.CARD, 14)
  color(K.ELEMENT[t.element + 1], .3); K.prect(X + 8, 96, 168, 174, 10)
  lg.setColor(0, 0, 0, .25); lg.ellipse("fill", X + 92, 250, 52, 11)
  lg.setColor(1, 1, 1); Art.stand(Art.get("cubs/" .. G.animalIds[animal + 1]), X + 92, 250 - abs(sin(K.time() * 3)) * 8, 130, true)
  K.text("나는", 228, 102, 430, "left", 24, K.DIM)
  K.text(t.who, 228, 140, 440, "left", 36, K.GOLD)
  K.text(t.nick, 228, 180, 440, "left", 36, K.CREAM)
  K.text(t.tag, 228, 226, 440, "left", 24, K.ELEMENT[t.element + 1])
  -- 사주 여덟 글자 · 타고난 별
  pillars(p, X, 292)
  K.text("타고난 별", 408, 292, 276, "left", 24, K.GOLD)
  for i = 1, #t.stars do
    local s, y = D.STARS[t.stars[i]], 330 + (i - 1) * 46
    K.box(408, y, 276, 42, K.LINE, 8)
    star(428, y + 21, 27, true)
    K.text(s[1], 448, y + 4, 100, "left", 24, K.CREAM); K.text(s[2], 540, y + 4, 132, "right", 24, K.DIM)
  end
  -- 성격 · 연애 · 돈 · 단짝
  K.text(t.story, X, 482, W, "left", 24, K.CREAM)
  for i = 1, 3 do
    local y = 594 + (i - 1) * 44
    K.text(i == 1 and "연애" or i == 2 and "돈" or "단짝", X, y, 90, "left", 24, K.GOLD)
    K.text(i == 1 and t.love or i == 2 and t.money or t.friends, 128, y, 560, "left", 24, K.CREAM)
  end
  -- 게임 안에서: 오행 공격력 · 첫 대장
  K.box(X, 738, W, 166, K.CARD, 14)
  K.text("오행 공격력", X + 20, 750, 300, "left", 24, K.GOLD); K.text("글자마다 +1%", X + 300, 750, 328, "right", 24, K.DIM)
  K.natalChips(p, X + 14, 794, W - 28, 52, 24)
  K.text(t.best, X + 14, 858, W - 28, "center", 24, K.CREAM)
  K.box(X, 918, W, 158, K.CARD, 14)
  K.text("첫 대장", X + 20, 932, 130, "left", 24, K.GOLD); K.text(G.animalNames[animal + 1], X + 160, 932, 470, "left", 24, K.CREAM)
  K.text("특징", X + 20, 978, 130, "left", 24, K.GOLD); K.text(R.TRAIT[animal], X + 160, 978, 470, "left", 24, K.CREAM)
  K.text("고향", X + 20, 1024, 130, "left", 24, K.GOLD); K.text(M.REGIONS[t.element + 1].name, X + 160, 1024, 470, "left", 24, K.CREAM)
  if first then push("birthBack", X, 1120, 210, 88, K.LINE, "다시 고르기"); push("start", X + 230, 1120, W - 230, 88, K.GOLD, "시작")
  else push("bag", X, 1120, 210, 88, K.LINE, "부적"); push("profile", X + 230, 1120, W - 230, 88, K.GOLD, "닫기") end
end

-- 운세 창(2027-01-01 사용자 요청): 위에 오늘·내일 칸, 맨 위 총운(이름 · 별 · 여러 문장), 아래 재물·연애·건강(별 · 두 문장)
SV.ahead = 0                                      -- 보고 있는 날: 0 오늘, 1 내일
local TABS = { "오늘의 운세", "내일의 운세" }
local function label(x, y, name, c, stars)         -- 이름표와 별 다섯
  K.box(x, y, 124, 40, c, 8); K.text(name, x, y + 3, 124, "center", 24, K.INK)
  for n = 1, 5 do star(x + 156 + (n - 1) * 36, y + 20, 27, n <= stars) end
end
function SV.drawFate(g)
  local p = SV.natal(g)
  K.veil(); color(K.INK); K.prect(0, 0, 720, 1280, 0)
  for n = 0, 1 do
    local x, on = X + n * (W / 2 + 4), n == SV.ahead
    local dy = K.button("fateDay", n, x, 8, W / 2 - 4, 92) and 3 or 0
    K.box(x, 12 + dy, W / 2 - 4, 84, on and K.GOLD or K.CARD, 12)
    K.text(TABS[n + 1], x, 16 + dy, W / 2 - 4, "center", 36, on and K.INK or K.DIM)
    K.text(SV.day(p, n).date, x, 58 + dy, W / 2 - 4, "center", 24, on and K.INK or K.DIM)
  end
  local t = SV.day(p, SV.ahead)
  K.leading(1.14)
  K.box(X, 104, W, 518, K.CARD, 14)
  label(X + 20, 116, "총운", K.GOLD, t.total)
  K.text(t.title, X + 24, 168, W - 48, "left", 48, K.GOLD)
  K.text(t.story, X + 24, 226, W - 48, "left", 24, K.CREAM)
  for k = 1, 3 do
    local y = 630 + (k - 1) * 174
    K.box(X, y, W, 166, K.CARD, 14)
    label(X + 20, y + 10, D.AREAS[k][1], K.ELEMENT[AREA_COLOR[k]], t.stars[k])
    K.text(t.lines[k], X + 24, y + 56, W - 48, "left", 24, K.CREAM)
  end
  K.leading(1)
  push("fate", 220, 1164, 280, 84, K.GOLD, "닫기")
end
-- 메뉴의 새 소식 점: 오늘 아직 안 봤다
function SV.news(g) return SV.date and g.fateDay ~= SV.date.num end
function SV.look(g) if SV.date then g.fateDay = SV.date.num end end
return SV
