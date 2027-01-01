-- 던전 창(2027-01-01 사용자 요청) 두 탭: 요일 던전 · 바위 깨기.
-- 요일 던전: 위에 오늘의 요일과 나오는 동물·보상·입장, 아래에 내일부터 여섯 날. 규칙은 tasks.lua(WEEK_*)와 rules.lua enterDungeon.
-- 단추 id(main.lua가 받는다): week(창 열고 닫기) · dunTab(탭) · weekEnter(입장) · rockEnter(바위 도전)
local R = require("src.game.rules")
local G = require("src.saju.ganji")
local Art = require("src.view.art")
local T = R.Tasks
local W = { tab = 1 }
local K
local X, WIDE = 36, 648
local DAY = { [0] = "월", "화", "수", "목", "금", "토", "일" }
local FULL = { [0] = "월요일", "화요일", "수요일", "목요일", "금요일", "토요일", "일요일" }
local WHO = { [0] = "음(달) 동물", "화(불) 동물", "수(물) 동물", "목(나무) 동물", "금(쇠) 동물", "토(흙) 동물", "양(해) 동물" }
local YIN, YANG = { .58, .52, .82 }, { 1, .74, .36 }
function W.init(kit) K = kit end
local function tint(d) local e = T.WEEK_ELEMENT[d]; return e >= 0 and K.ELEMENT[e + 1] or d == 0 and YIN or YANG end
function W.news(g) return T.dunOpen(g, T.WEEK_DUN) and not g.dun end
local function color(c, a) c = K.skin.fill(c); love.graphics.setColor(c[1], c[2], c[3], a or 1) end
local function badge(d, x, y, s, size)             -- 요일 글자 도장. 월·일은 귀퉁이에 달·해
  K.box(x, y, s, s, tint(d), 12); K.text(DAY[d], x, y + s / 2 - size * .5, s, "center", size, K.INK)
  if d == 0 then K.moon(x + s - 6, y + 6, 32) elseif d == 6 then K.sun(x + s - 6, y + 6, 32) end
end
local function face(a, t, x, y, s)                 -- 동물 얼굴 칸(바탕 = 그 동물의 오행 색)
  local c = K.ELEMENT[G.branchElement(a) + 1]
  color(K.EDGE); K.prect(x, y, s, s, 8); love.graphics.setColor(c[1] * .4 + .6, c[2] * .4 + .6, c[3] * .4 + .6); K.prect(x + 4, y + 4, s - 8, s - 8, 6)
  love.graphics.setColor(1, 1, 1); Art.icon(K.face(a, t), x + s / 2, y + s / 2, s - 14)
end
local function week(g)
  local day = T.weekday(g.taskDay)
  local pool, el = T.WEEK_ANIMALS[day], T.WEEK_ELEMENT[day]
  local s = T.WEEK_STAGE[T.weekStage(g)]
  -- 오늘
  color(K.EDGE); K.prect(X, 176, WIDE, 498, 12); color(K.CARD); K.prect(X + 4, 180, WIDE - 8, 490, 10)
  badge(day, X + 24, 200, 104, 72)
  K.text("오늘은 " .. FULL[day], X + 152, 206, 460, "left", 48, K.CREAM)
  K.text(WHO[day] .. "만 나와요", X + 152, 264, 460, "left", 24, K.DIM)
  local n = #pool
  local size = n > 4 and 92 or 112
  local gap = n > 4 and 10 or 24
  local x0 = X + (WIDE - n * size - (n - 1) * gap) / 2
  for i = 1, n do face(pool[i], 1, x0 + (i - 1) * (size + gap), 324, size) end
  -- 보상: 한 마리마다 · 다 잡으면
  local half = (WIDE - 60) / 2
  for k = 0, 1 do
    local x = X + 20 + k * (half + 20)
    color(K.INK); K.prect(x, 452, half, 112, 10)
    K.text(k == 0 and "한 마리마다" or "24마리 다 잡으면", x, 460, half, "center", 24, K.DIM)
  end
  local pick = pool[math.floor(K.time() / 1.2) % n + 1]       -- 그날 동물이 번갈아 보인다
  local x = X + 20
  love.graphics.setColor(1, 1, 1); Art.icon(K.face(pick, 1), x + 38, 526, 56); K.text("조각 +1", x + 66, 510, 120, "left", 24, K.GREEN)
  K.statIcon[(el >= 0 and el or G.branchElement(pick)) + 1](x + 194, 524, 40, 1)
  K.text(K.memo("wkgain", R.absorbAmount(s.ring, "wild") * T.WEEK_GAIN, function(v) return "+" .. v end), x + 222, 510, 70, "left", 24, K.GREEN)
  x = X + 40 + half
  love.graphics.setColor(1, 1, 1); Art.icon(K.face(pick, s.grade), x + 56, 526, 64)
  K.text(K.memo("wkbonus", s.grade * 100 + s.bonus, function(v) return R.TIER_NAMES[math.floor(v / 100)] .. " 조각 " .. v % 100 end), x + 98, 510, 190, "left", 24, K.CREAM)
  -- 입장
  local left = T.DUN_FREE - g.dunUsed[T.WEEK_DUN]
  local on = left > 0 and not g.dun
  K.text(K.memo("wkleft", left, function(v) return "오늘 " .. v .. "/" .. T.DUN_FREE end), X + 24, 590, 170, "left", 36, left > 0 and K.CREAM or K.DIM)
  K.text("60초", X + 24, 628, 170, "left", 24, K.DIM)
  local dy = K.button("weekEnter", nil, X + 220, 578, 300, 92) and 4 or 0
  K.box(X + 220, 582 + dy, 300, 76, on and K.GOLD or K.LINE, 12); K.text(on and "입장" or "내일 또", X + 220, 602 + dy, 300, "center", 36, on and K.INK or K.DIM)
  -- 내일부터 여섯 날
  for i = 1, 6 do
    local d, y = (day + i) % 7, 692 + (i - 1) * 84
    color(K.EDGE); K.prect(X, y, WIDE, 76, 10); color(K.CARD); K.prect(X + 2, y + 2, WIDE - 4, 72, 8)
    badge(d, X + 12, y + 8, 60, 36)
    if i == 1 then K.text("내일", X + 88, y + 26, 90, "left", 24, K.GOLD) end
    for k = 1, #T.WEEK_ANIMALS[d] do face(T.WEEK_ANIMALS[d][k], 1, X + 168 + (k - 1) * 76, y + 6, 64) end
  end
end

-- ── 바위 깨기 ──
function W.rock(n) return Art.fine("rocks/" .. T.rockLook(n)) end
local function rocks(g)
  local n = g.rockNo
  color(K.EDGE); K.prect(X, 176, WIDE, 498, 12); color(K.CARD); K.prect(X + 4, 180, WIDE - 8, 490, 10)
  local a = W.rock(n)
  local k = math.min(330 / a.w, 320 / a.h)
  love.graphics.setColor(1, 1, 1); love.graphics.draw(a.img, X + 184, 520, 0, k, k, a.w / 2, a.h)
  K.text(K.memo("rkname", n, function(v) return v .. ". " .. T.rockName(v) end), X + 350, 204, 290, "left", 36, K.CREAM)
  K.text("30초 안에 깨기!", X + 350, 256, 290, "left", 24, K.GOLD)
  K.text("모든 동물이 강하게", X + 350, 292, 290, "left", 24, K.DIM); K.text("때릴 수 있어요", X + 350, 322, 290, "left", 24, K.DIM)
  K.text("단단함", X + 350, 372, 110, "left", 24, K.DIM); K.text(K.memo("rkhp", T.rockHp(n), K.number), X + 462, 365, 170, "left", 36, K.CREAM)
  color(K.INK); K.prect(X + 346, 420, 280, 100, 10)
  K.text("깨면", X + 362, 454, 70, "left", 24, K.DIM)
  local kind, many = T.rockGift(n)
  K.gift(kind, X + 460, 470, 60, 1); K.text(K.memo("rkgift", many, function(v) return "+" .. v end), X + 502, 452, 110, "left", 36, K.GREEN)
  local on = not g.dun
  local dy = K.button("rockEnter", nil, X + 174, 570, 300, 92) and 4 or 0
  K.box(X + 174, 574 + dy, 300, 76, on and K.GOLD or K.LINE, 12); K.text("도전", X + 174, 594 + dy, 300, "center", 36, on and K.INK or K.DIM)
  for i = 1, #T.ROCKS do                            -- 열두 바위: 깬 것 · 지금 · 아직
    local x, y = X + (i - 1) % 4 * 164, 692 + math.floor((i - 1) / 4) * 168
    local done, now = i < n, i == T.rockLook(n)
    color(now and K.GOLD or K.EDGE); K.prect(x, y, 156, 160, 10); color(done and K.LINE or K.CARD); K.prect(x + 4, y + 4, 148, 152, 8)
    local r = W.rock(i)
    local q = math.min(124 / r.w, 100 / r.h)
    if i > n then love.graphics.setColor(.35, .27, .22, .55) else love.graphics.setColor(1, 1, 1, done and .75 or 1) end
    love.graphics.draw(r.img, x + 78, y + 114, 0, q, q, r.w / 2, r.h)
    K.text(T.ROCKS[i], x - 10, y + 122, 176, "center", 24, i > n and K.DIM or K.CREAM)
    if done then love.graphics.setColor(.24, .68, .3); love.graphics.setLineWidth(8); love.graphics.line(x + 112, y + 26, x + 124, y + 40, x + 144, y + 14) end
  end
end
local TABS = { "요일 던전", "바위 깨기" }
function W.draw(g)
  K.veil(); K.button("panel", nil, 12, 20, 696, 1200)
  K.panel(12, 20, 696, 1200); K.plaque("던전", 230, 38, 396); K.close("week")
  for i = 1, 2 do
    local on, x = W.tab == i, X + (i - 1) * 332
    local dy = K.button("dunTab", i, x, 104, 316, 68) and 4 or 0
    K.box(x, 108 + dy, 316, 56, on and K.GOLD or K.LINE, 10); K.text(TABS[i], x, 122 + dy, 316, "center", 24, on and K.INK or K.DIM)
    if i == 1 and not on and W.news(g) then color(K.RED); love.graphics.circle("fill", x + 302, 114, 8) end
  end
  if W.tab == 1 then week(g) else rocks(g) end
end

-- 바위 깨는 중: 바위 이름 · 남은 시간 · 큰 체력 막대 · 나가기
local function theRock(g) for i = 1, #g.enemies do if g.enemies[i].rock then return g.enemies[i] end end end
function W.rockHud(g)
  local u, e = g.dun, theRock(g)                  -- 바위를 가리지 않게 내 동물 아래쪽에
  K.panel(110, 884, 500, 92, .9)
  K.outlined(K.memo("rkt", math.max(0, math.ceil(u.time)), function(v) return v .. "초" end), 126, 892, 110, "center", 36, u.time < 10 and K.RED or K.GOLD)
  K.outlined(K.memo("rkn", u.rock, T.rockName), 236, 892, 210, "center", 36, K.CREAM)
  local f = e and math.max(0, e.hp) / e.maxHp or 0
  K.bar(126, 936, 310, 26, f, K.RED)
  K.outlined(K.memo("rkp", math.ceil(f * 100), function(v) return v .. "%" end), 126, 932, 310, "center", 24, K.CREAM)
  local dy = K.button("dunLeave", nil, 456, 888, 144, 84) and 4 or 0
  K.box(462, 896 + dy, 132, 64, K.LINE, 10); K.text("나가기", 462, 911 + dy, 132, "center", 24, K.CREAM)
end
-- 들판의 바위: 맞으면 움찔, 깨질수록 금이 번진다
local CRACKS = {}
do
  local seed = 7
  local function rnd() seed = (seed * 16807) % 2147483647; return seed / 2147483647 end
  for k = 1, 9 do                                   -- 가운데쯤에서 바깥으로 뻗는 꺾인 금(바위 너비·높이의 비율)
    local a = k * 2.4 + rnd() * .5
    local x, y, line = (rnd() - .5) * .16, -.36 + (rnd() - .5) * .16, {}
    line[1], line[2] = x, y
    for s = 1, 5 do
      a = a + (rnd() - .5) * 1.1
      x, y = x + math.cos(a) * .065, y + math.sin(a) * .06
      if x ^ 2 / .1 + (y + .36) ^ 2 / .075 > 1 or y > -.06 then break end
      line[#line + 1], line[#line + 2] = x, y
    end
    CRACKS[k] = #line >= 6 and line or nil
  end
end
local pts = {}
local shown, hitT = nil, 0
function W.drawRock(g, e, dt)
  local a, lg = W.rock(e.rock), love.graphics
  if shown ~= e then shown, hitT, W.last = e, 0, e.hp end
  if e.hp < W.last then hitT = .14; W.last = e.hp end
  hitT = math.max(0, hitT - dt)
  local x, y = e.x + (hitT > 0 and math.sin(hitT * 90) * 5 or 0), e.y + 24
  lg.setColor(.1, .12, .08, .35); lg.ellipse("fill", e.x, e.y + 8, a.w * .5, 44)
  lg.setColor(1, 1, 1); lg.draw(a.img, math.floor(x), y, 0, 1, hitT > 0 and .985 or 1, a.w / 2, a.h)
  local lost = (1 - e.hp / e.maxHp) * 10
  lg.setLineJoin("bevel")
  for k = 1, 9 do
    local c = CRACKS[k]
    if c and lost > k - .5 then
      for i = #pts, 1, -1 do pts[i] = nil end
      for i = 1, #c, 2 do pts[i], pts[i + 1] = x + c[i] * a.w, y + c[i + 1] * a.h end
      lg.setColor(1, 1, 1, .35); lg.setLineWidth(9); lg.line(pts); lg.setColor(.12, .08, .08); lg.setLineWidth(5); lg.line(pts)
    end
  end
end
return W
