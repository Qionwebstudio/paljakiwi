-- 오행 섬 화면(게임 좌표 720×1280). 규칙은 고치지 않고, 누를 수 있는 곳만 buttons에 등록한다.
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local M = require("src.game.map")
local S = require("src.saju.saju")
local Art = require("src.view.art")
local V = { time = 0, shake = 0, noticeTime = 0, bag = false, hint = true, stick = nil }

local lg = love.graphics
local W, H = 720, 1280
local CX, CY = 360, 590                       -- 내 동물이 놓이는 화면 자리
local floor, min, max, sin, cos, abs, pi = math.floor, math.min, math.max, math.sin, math.cos, math.abs, math.pi
local font = {}
local INK, PANEL, CARD, LINE = { .07, .07, .12 }, { .11, .11, .18 }, { .17, .17, .26 }, { .29, .29, .4 }
local CREAM, DIM, GOLD, RED = { .97, .93, .83 }, { .62, .61, .68 }, { .97, .77, .34 }, { .9, .33, .3 }
local ELEMENT = { { .36, .72, .43 }, { .91, .39, .3 }, { .82, .62, .33 }, { .76, .8, .87 }, { .32, .56, .9 } }
-- 섬별 색 {땅, 무늬, 장식, 바다, 길 테두리, 길}
local LANDS = {
  { { .32, .5, .35 }, { .37, .56, .39 }, { .16, .35, .25 }, { .15, .36, .42 }, { .46, .38, .25 }, { .69, .58, .38 } },
  { { .55, .31, .24 }, { .62, .37, .27 }, { .35, .16, .16 }, { .3, .12, .16 }, { .3, .17, .16 }, { .76, .52, .36 } },
  { { .72, .57, .32 }, { .78, .64, .38 }, { .56, .4, .24 }, { .22, .37, .43 }, { .5, .36, .22 }, { .88, .77, .53 } },
  { { .62, .65, .67 }, { .69, .72, .74 }, { .8, .84, .9 }, { .23, .29, .4 }, { .43, .45, .51 }, { .84, .82, .76 } },
  { { .25, .36, .5 }, { .29, .42, .57 }, { .36, .58, .82 }, { .07, .12, .27 }, { .19, .23, .35 }, { .56, .6, .66 } },
}
local DIVINE = { "azure-dragon", "vermilion-bird", "earth-dragon", "white-tiger", "black-tortoise" }
local PILLARS = { "연주", "월주", "일주", "시주" }
local COMBOS = { "삼합 목", "삼합 화", "삼합 금", "삼합 수", "방합 봄", "방합 여름", "방합 가을", "방합 겨울" }
local CHARMS = { "덩굴", "불씨", "지진", "칼날", "물결" }

-- ── 수 표기: 1000부터 1.0k, 이어서 M·B·T… 같은 값이면 글자를 새로 만들지 않는다 ──
local UNITS = { "k", "M", "B", "T", "Qa", "Qi", "Sx", "Sp" }
function V.number(v)
  v = floor(v + 1e-6)
  if v < 1000 then return ("%d"):format(v) end
  local u = 0
  while v >= 1000 and u < #UNITS do v, u = v / 1000, u + 1 end
  return ("%.1f%s"):format(floor(v * 10 + 1e-6) / 10, UNITS[u])      -- 내림: 1999는 1.9k
end
local memoValue, memoText = {}, {}
local function memo(slot, value, make)
  if memoValue[slot] ~= value then memoValue[slot], memoText[slot] = value, make(value) end
  return memoText[slot]
end
local function num(slot, v) return memo(slot, floor(v + 1e-6), V.number) end
local function level(v) return "LV " .. v end

-- ── 단추: 그릴 때마다 자리를 다시 등록하되 표는 재사용한다 ──
local buttons, count = {}, 0
local function button(id, arg, x, y, w, h)
  count = count + 1
  local b = buttons[count] or {}
  buttons[count] = b
  b.id, b.arg, b.x, b.y, b.w, b.h = id, arg, x, y, w, h
  return V.held == id and V.heldArg == arg
end
function V.hit(x, y)
  for i = count, 1, -1 do
    local b = buttons[i]
    if x >= b.x and y >= b.y and x <= b.x + b.w and y <= b.y + b.h then return b.id, b.arg end
  end
end

local function color(c, a) lg.setColor(c[1], c[2], c[3], a or 1) end
local function box(x, y, w, h, c, r, a) color(c, a); lg.rectangle("fill", x, y, w, h, r or 10) end
local function text(s, x, y, w, align, f, c, a)
  lg.setFont(font[f or 24]); color(c or CREAM, a); lg.printf(s, x, y, w, align or "left")
end
local function outlined(s, x, y, w, align, f, c, a)
  lg.setFont(font[f]); color(INK, a)
  for dx = -2, 2, 2 do for dy = -2, 2, 2 do lg.printf(s, x + dx, y + dy, w, align) end end
  color(c, a); lg.printf(s, x, y, w, align)
end
local function bar(x, y, w, h, ratio, c)
  box(x, y, w, h, INK, h / 2)
  ratio = max(0, min(1, ratio))
  if ratio > 0 then box(x + 2, y + 2, max(h - 4, (w - 4) * ratio), h - 4, c, h / 2 - 2) end
end
local function coin(x, y, r) color(GOLD); lg.circle("fill", x, y, r); color(INK, .5); lg.setLineWidth(2); lg.circle("line", x, y, r * .55) end
local function luckMark(x, y, r) color(RED); lg.circle("fill", x, y, r); color(CREAM); lg.circle("fill", x, y - r * .4, r * .22); lg.circle("fill", x, y + r * .4, r * .22) end
-- 호리병: 찬 만큼 금빛
local function gourd(x, y, s, fill)
  color(INK); lg.circle("fill", x, y + 13 * s, 21 * s); lg.circle("fill", x, y - 12 * s, 14 * s); lg.rectangle("fill", x - 5 * s, y - 33 * s, 10 * s, 12 * s)
  color({ .55, .36, .24 }); lg.circle("fill", x, y + 13 * s, 18 * s); lg.circle("fill", x, y - 12 * s, 11 * s)
  if fill > 0 then color(GOLD); lg.circle("fill", x, y + 13 * s, 18 * s * min(1, .35 + .65 * fill)); if fill > .8 then lg.circle("fill", x, y - 12 * s, 11 * s) end end
end

-- 체력 글자(값이 바뀔 때만 새로 만든다)와 내 체력 색(초록 → 노랑 → 빨강)
local function hpText(o)
  local v = math.ceil(o.hp)
  if o.hpSeen ~= v then o.hpSeen, o.hpText = v, V.number(v) end
  return o.hpText
end
local hpColor = { 0, 0, .28 }
function V.heroColor(ratio)
  ratio = max(0, min(1, ratio))
  hpColor[1] = ratio > .5 and .3 + (1 - ratio) * 1.3 or .95
  hpColor[2] = ratio > .5 and .82 or .2 + ratio * 1.24
  return hpColor
end

-- ── 연출 ──
local floats, sparks, rings = {}, {}, {}
local function float(s, x, y, c, f)
  if #floats > 28 then table.remove(floats, 1) end
  floats[#floats + 1] = { s = s, x = x, y = y, c = c, f = f or 24, t = 0 }
end
local function ring(x, y, r, c, life) if #rings < 30 then rings[#rings + 1] = { x = x, y = y, r = r, c = c, t = 0, life = life or .35 } end end
local function fade(list, dt, life)
  for i = #list, 1, -1 do
    list[i].t = list[i].t + dt
    if list[i].t >= (list[i].life or life) then table.remove(list, i) end
  end
end
function V.say(s) V.notice, V.noticeTime = s, 2 end
local rnd = love.math.random

function V.heroSize(g)
  local t = R.tier(g.level)
  local from, to = R.EVOLVE[t], R.EVOLVE[t + 1] or 70
  return 108 + (t - 1) * 20 + 20 * min(1, (g.level - from) / (to - from))
end
local function enemyArt(e)
  if e.kind == "boss" then return Art.get("divine/" .. DIVINE[e.dir]) end
  return Art.get(R.TIER_DIRS[e.tier] .. "/" .. G.animalIds[e.animal + 1])
end

-- 규칙이 남긴 일을 연출로 바꾼다. 소리는 play로 넘긴다
function V.consume(g, play)
  for i = 1, #g.events do
    local e = g.events[i]
    local k = e.kind
    if k == "hit" then float(V.number(e.a), e.x + rnd(-24, 24), e.y, e.b and GOLD or CREAM, e.b and 48 or 36); play("hit")
    elseif k == "bite" then V.lunge, V.lungeX, V.lungeY = 1, e.x - g.x, e.y - g.y
    elseif k == "swing" then e.a.lunge = 1
    elseif k == "hurt" then float("-" .. V.number(e.a), e.x, e.y - 130, RED, 36); V.heroFlash = 1; V.shake = max(V.shake, 4)
    elseif k == "eat" then
      -- 상대가 작아지며 입으로 빨려 든다
      sparks[#sparks + 1] = { art = enemyArt(e.a), size = e.a.size, x = e.x, y = e.y, t = 0, life = .38 }
      rings[#rings + 1] = { follow = true, x = 0, y = 0, r = 80, c = ELEMENT[e.a.element + 1], t = -.25, life = .3 }
      for _ = 1, e.a.kind == "wild" and 9 or 24 do
        if #sparks < 90 then sparks[#sparks + 1] = { x = e.x + rnd(-40, 40), y = e.y - rnd(0, 70), t = 0, life = .3 + rnd() * .25, c = ELEMENT[e.a.element + 1], r = rnd(4, 9) } end
      end
      local a = e.a.element + 1
      V.glow[a] = 1
      float(G.elementHanja[a] .. " +" .. e.a.gain, g.x, g.y - 175, ELEMENT[a], 36)
      V.gulp = 1; play("eat")
    elseif k == "vine" then rings[#rings + 1] = { line = true, x = e.x, y = e.y, c = ELEMENT[1], t = 0, life = .25 }
    elseif k == "quake" then ring(e.x, e.y, e.a, ELEMENT[3])
    elseif k == "boom" then ring(e.x, e.y, e.a, ELEMENT[2])
    elseif k == "slam" then ring(e.x, e.y, e.a, RED, .4); V.shake = 10; play("chomp")
    elseif k == "level" then float("LV " .. e.a, e.x, e.y - 175, ELEMENT[1], 36); play("level")
    elseif k == "evolve" then V.flash = 1; V.shake = 12; V.say(R.TIER_NAMES[R.tier(g.level)] .. " 진화"); play("evolve")
    elseif k == "charm" then V.say(CHARMS[e.a + 1] .. " 부적 " .. e.b); play("level")
    elseif k == "boss" then V.say(M.REGIONS[e.a].name .. " 신수 포식"); V.shake = 14; play("evolve")
    elseif k == "portal" then V.portal, V.stick = true, nil; play("tap")
    elseif k == "arrive" then V.say(M.REGIONS[e.a].name); V.flash = .7; play("level")
    elseif k == "rest" then V.say(e.a and M.REGIONS[g.island].name .. " 마을" or "장승 쉼터"); play("tap")
    elseif k == "era" then V.flash = 1; play("evolve")
    elseif k == "bank" then V.gourd = 1; float("+" .. V.number(e.a), g.x, g.y - 190, GOLD, 48); ring(g.x, g.y - 30, 90, GOLD, .4); play("bank")
    elseif k == "found" then V.say("되찾음"); play("bank")
    elseif k == "raise" then ring(g.x, g.y - 30, 110, GOLD, .5); play("level")
    elseif k == "down" then V.say("호리병 깨짐"); V.shake = 14; play("down") end
  end
  for i = #g.events, 1, -1 do g.events[i] = nil end
end

local TIMERS = { "lunge", "heroFlash", "gulp", "gourd" }
function V.update(g, dt)
  V.time = V.time + dt
  fade(floats, dt, .8); fade(sparks, dt); fade(rings, dt)
  V.shake = max(0, V.shake - 30 * dt)
  V.noticeTime = max(0, V.noticeTime - dt)
  for i = 1, #TIMERS do local k = TIMERS[i]; V[k] = max(0, (V[k] or 0) - 6 * dt) end
  V.flash = max(0, (V.flash or 0) - 1.4 * dt)
  for i = 1, 5 do V.glow[i] = max(0, V.glow[i] - 2.5 * dt) end
  if g then
    for i = 1, #g.near do local e = g.near[i]; if e.lunge then e.lunge = e.lunge > 0 and e.lunge - 5 * dt or nil end end
    if g.moving then V.hint = false end
  end
end

-- ── 섬 땅 ──
local STEP = 130
local function strip(i, from, to, grow, c)
  color(c)
  for k = floor(from / STEP), floor(to / STEP) do
    local a, b = max(-M.TAIL, k * STEP), min(M.LENGTH, (k + 1) * STEP)
    if a < b then
      local x1, y1 = M.world(i, a, -M.half(i, a, -1) - grow); local x2, y2 = M.world(i, a, M.half(i, a, 1) + grow)
      local x3, y3 = M.world(i, b, M.half(i, b, 1) + grow); local x4, y4 = M.world(i, b, -M.half(i, b, -1) - grow)
      lg.polygon("fill", x1, y1, x2, y2, x3, y3, x4, y4)
    end
  end
end
local path = {}
local function road(i, from, to, width, c)
  for k = #path, 1, -1 do path[k] = nil end
  for d = max(0, floor(from / 60) * 60), min(M.BOSS, to), 60 do
    local x, y = M.world(i, d, M.road(i, d))
    path[#path + 1] = x; path[#path + 1] = y
  end
  color(c); lg.setLineWidth(width); lg.setLineJoin("bevel")
  if #path >= 4 then lg.line(path) end
  for ring = 2, 6, 2 do
    local d, l = M.side(i, ring)
    if d > from - 200 and d < to + 200 then
      local x1, y1 = M.world(i, d, M.road(i, d)); local x2, y2 = M.world(i, d, l)
      lg.setLineWidth(width * .62); lg.line(x1, y1, x2, y2); lg.circle("fill", x2, y2, width * .9)
    end
  end
end
local function decoration(i, x, y, n)
  local c = LANDS[i][3]
  local s = 16 + n % 5 * 5
  lg.setColor(0, 0, 0, .16); lg.ellipse("fill", x, y, s * 1.1, s * .35)
  color(c)
  if i == 1 then             -- 나무
    lg.setColor(.3, .2, .16); lg.rectangle("fill", x - 4, y - 18, 8, 18)
    color(c); lg.circle("fill", x, y - 20 - s, s * 1.15); lg.circle("fill", x - s * .7, y - 12 - s * .6, s * .8); lg.circle("fill", x + s * .7, y - 12 - s * .6, s * .8)
    lg.setColor(.3, .52, .34); lg.circle("fill", x - s * .3, y - 26 - s, s * .45)
  elseif i == 2 then         -- 달아오른 바위
    lg.polygon("fill", x - s * 1.2, y, x - s * .6, y - s * 1.2, x + s * .3, y - s * 1.5, x + s * 1.2, y)
    color(ELEMENT[2]); lg.setLineWidth(3); lg.line(x - s * .4, y - 4, x, y - s * .7, x + s * .3, y - s * 1.1)
  elseif i == 3 then         -- 억새와 흙더미
    if n % 2 == 0 then lg.ellipse("fill", x, y - s * .3, s * 1.4, s * .7); lg.setColor(.75, .57, .34); lg.ellipse("fill", x - s * .3, y - s * .5, s * .7, s * .3)
    else lg.setLineWidth(4); for k = -2, 2 do lg.setColor(.52, .4, .2); lg.line(x + k * 5, y, x + k * 10, y - s * 1.5); lg.setColor(.95, .87, .62); lg.circle("fill", x + k * 10, y - s * 1.5, 5) end end
  elseif i == 4 then         -- 선돌
    lg.polygon("fill", x - s * .6, y, x - s * .3, y - s * 2, x + s * .4, y - s * 2.3, x + s * .7, y)
    lg.setColor(.6, .64, .72); lg.polygon("fill", x + s * .1, y, x + s * .4, y - s * 2.3, x + s * .7, y)
  else                       -- 못과 연잎
    lg.ellipse("fill", x, y, s * 2.1, s * .95); lg.setColor(.75, .87, .97, .5); lg.ellipse("fill", x - s * .5, y - s * .25, s * .7, s * .2)
    lg.setColor(.3, .6, .5); lg.ellipse("fill", x + s * .8, y + s * .2, s * .5, s * .22)
  end
end
local function ground(g)
  local i = g.island
  color(LANDS[i][4]); lg.rectangle("fill", g.x - 440, g.y - 720, 880, 1520)
  lg.setLineWidth(3)
  for cy = floor((g.y - 700) / 90), floor((g.y + 740) / 90) do             -- 물결
    for cx = floor((g.x - 420) / 170), floor((g.x + 420) / 170) do
      local x = cx * 170 + cy % 2 * 80 + sin(V.time * .8 + cy) * 16
      lg.setColor(1, 1, 1, .1); lg.arc("line", "open", x, cy * 90, 22, pi * 1.2, pi * 1.8)
    end
  end
  local d = M.locate(i, g.x, g.y)
  local from, to = d - 960, d + 960
  strip(i, from, to, 62 + 8 * sin(V.time * 1.4), { .8, .9, .92 })          -- 물거품
  strip(i, from, to, 42, { .87, .79, .58 })                                -- 모래톱
  strip(i, from, to, 0, LANDS[i][1])
  local size = 150
  for pass = 1, 2 do          -- 무늬 → 길 → 장식 순서로 그려 길이 가려지지 않게 한다
    for cy = floor((g.y - 720) / size), floor((g.y + 860) / size) do
      for cx = floor((g.x - 460) / size), floor((g.x + 460) / size) do
        local n = (cx * 73856093 + cy * 19349663) % 9973
        local x, y = cx * size + n % 110, cy * size + n * 7 % 110
        local dd, l = M.locate(i, x, y)
        if abs(l) < M.half(i, dd, l < 0 and -1 or 1) - 70 and not M.safeAt(i, x, y, 50) then
          if n % 5 == 0 then
            if pass == 2 and not M.onRoad(i, x - 45, y) and not M.onRoad(i, x + 45, y) and not M.onRoad(i, x, y - 30) then decoration(i, x, y, n) end
          elseif pass == 1 then color(LANDS[i][2]); lg.ellipse("fill", x, y, 20 + n % 4 * 10, 9 + n % 3 * 4) end
        end
      end
    end
    if pass == 1 then road(i, from, to, 170, LANDS[i][5]); road(i, from, to, 142, LANDS[i][6]) end
  end
end

-- 포탈: 다섯 기운이 도는 돌 고리
local function portal(x, y)
  lg.setColor(0, 0, 0, .25); lg.ellipse("fill", x, y + 6, 72, 34)
  lg.setColor(.36, .35, .45); lg.ellipse("fill", x, y, 68, 32)
  lg.setColor(.16, .14, .3); lg.ellipse("fill", x, y - 3, 54, 24)
  for k = 1, 5 do
    local a = V.time * 1.3 + k * pi * .4
    color(ELEMENT[k], .35); lg.ellipse("fill", x + cos(a) * 26, y - 3 + sin(a) * 11, 22, 10)
    local up = (V.time * .6 + k * .2) % 1
    color(ELEMENT[k], 1 - up); lg.circle("fill", x + cos(a) * 44, y - 6 + sin(a) * 18 - up * 90, 7 * (1 - up * .6))
  end
end
local function house(x, y, i, s)
  lg.setColor(0, 0, 0, .2); lg.ellipse("fill", x, y + 2, 62 * s, 14 * s)
  lg.setColor(.9, .85, .73); lg.rectangle("fill", x - 44 * s, y - 46 * s, 88 * s, 46 * s)
  lg.setColor(.42, .29, .22); lg.rectangle("fill", x - 14 * s, y - 36 * s, 28 * s, 36 * s)
  lg.rectangle("fill", x - 46 * s, y - 48 * s, 6 * s, 48 * s); lg.rectangle("fill", x + 40 * s, y - 48 * s, 6 * s, 48 * s)
  color(ELEMENT[i]); lg.polygon("fill", x - 66 * s, y - 44 * s, x - 36 * s, y - 82 * s, x + 36 * s, y - 82 * s, x + 66 * s, y - 44 * s)
  lg.setColor(0, 0, 0, .22); lg.polygon("fill", x - 66 * s, y - 44 * s, x - 60 * s, y - 52 * s, x + 60 * s, y - 52 * s, x + 66 * s, y - 44 * s)
end
-- 장승 한 쌍: 쉼터 표시
local function totem(x, y, c)
  lg.setColor(0, 0, 0, .25); lg.ellipse("fill", x, y, 24, 8)
  lg.setColor(.46, .31, .21); lg.rectangle("fill", x - 16, y - 108, 32, 108, 6)
  color(c); lg.rectangle("fill", x - 22, y - 122, 44, 18, 5)
  color(CREAM); lg.circle("fill", x - 7, y - 88, 7); lg.circle("fill", x + 7, y - 88, 7)
  color(INK); lg.circle("fill", x - 6, y - 87, 3); lg.circle("fill", x + 6, y - 87, 3)
  color(CREAM); lg.rectangle("fill", x - 9, y - 68, 18, 7, 2)
end
local HOUSES = { { -290, -150, 1 }, { 292, -130, .95 }, { -250, 245, .9 }, { 280, 270, 1 } }
local function yard(g)
  local i = g.island
  for k = 1, #M.safe[i] do
    local s = M.safe[i][k]
    if abs(s.x - g.x) < 900 and abs(s.y - g.y) < 1300 then
      lg.setColor(0, 0, 0, .18); lg.circle("fill", s.x, s.y + 8, s.r + 6, 72)
      lg.setColor(.71, .58, .4); lg.circle("fill", s.x, s.y, s.r, 72)
      lg.setColor(.79, .67, .48); lg.circle("fill", s.x, s.y, s.r - 18, 72)
      color(ELEMENT[i], .5); lg.setLineWidth(6); lg.circle("line", s.x, s.y, s.r - 34, 72)
      portal(s.padX, s.padY)
    end
  end
end
local function pillar(g, i)
  local x, lv, c = (i - 2.5) * 92, g.pillars[i], g.hand[i]
  lg.setColor(0, 0, 0, .25); lg.ellipse("fill", x, -92, 38, 12)
  lg.setColor(.45, .4, .4); lg.rectangle("fill", x - 32, -112, 64, 20, 4)
  if lv == 0 then lg.setColor(.35, .31, .33); lg.polygon("fill", x - 20, -112, x - 16, -138, x - 2, -128, x + 10, -146, x + 20, -112); return end
  local h = 84 + min(70, lv * 5)
  color(G.resonates(c) and GOLD or { .34, .2, .2 }); lg.rectangle("fill", x - 25, -112 - h, 50, h, 5)
  color(ELEMENT[G.stemElement(c) + 1]); lg.rectangle("fill", x - 20, -108 - h, 40, 38, 4)
  color(ELEMENT[G.branchElement(c) + 1]); lg.rectangle("fill", x - 20, -67 - h, 40, 38, 4)
  text(G.stems[c % 10 + 1], x - 25, -108 - h, 50, "center", 36, INK); text(G.branches[c % 12 + 1], x - 25, -67 - h, 50, "center", 36, INK)
  lg.setColor(.24, .3, .42); lg.polygon("fill", x - 40, -110 - h, x, -134 - h, x + 40, -110 - h)
end

-- ── 움직이는 것들: 발 위치(y) 순서로 그린다 ──
local order = {}
local function byFoot(a, b) return a.y < b.y end
local pillarSpot = { y = -92 }
local totems = { { totem = true }, { totem = true }, { totem = true }, { totem = true } }
for k = 1, 4 do HOUSES[k].y = HOUSES[k][2] end
local function drawEnemy(g, e)
  local s = e.born * (2 - e.born)
  lg.setColor(0, 0, 0, .25); lg.ellipse("fill", e.x, e.y, e.size * .38 * s, e.size * .11 * s)
  if e.kind == "elite" then color(GOLD, .7); lg.setLineWidth(4); lg.ellipse("line", e.x, e.y, e.size * .5, e.size * .17) end
  local l = e.lunge and max(0, e.lunge) or 0
  local bob = e.moved and abs(sin(V.time * 9 + e.hx)) * 7 or 0
  if e.slow > 0 then lg.setColor(.6, .8, 1) else lg.setColor(1, 1, 1) end
  Art.stand(enemyArt(e), e.x + l * e.face * 24, e.y - bob, e.size * s, e.face > 0, 1, 1 + .02 * sin(V.time * 4 + e.hx))
  local top = e.y - e.size - 52
  if e.kind ~= "boss" then                       -- 상대 체력은 언제나 빨간색
    bar(e.x - 46, top, 92, 16, e.hp / e.maxHp, RED)
    outlined(hpText(e), e.x - 70, top - 27, 140, "center", 24, CREAM)
    if not e.label then e.label = G.elementHanja[e.element + 1] .. " " .. e.gain end      -- 먹으면 얻는 오행
    local w = #e.label > 5 and 66 or 54
    box(e.x - w / 2 - 2, top + 17, w + 4, 30, INK, 7); box(e.x - w / 2, top + 19, w, 26, ELEMENT[e.element + 1], 6)
    text(e.label, e.x - 50, top + 20, 100, "center", 24, INK)
  end
  -- 위험 표시: 몇 대 못 버티는 상대
  if e.kind ~= "boss" and g.stats.hp < e.atk * 7 then
    color(INK); lg.circle("fill", e.x, top - 44, 15); color(RED); lg.circle("fill", e.x, top - 44, 12)
    color(CREAM); lg.rectangle("fill", e.x - 2, top - 52, 4, 10); lg.rectangle("fill", e.x - 2, top - 40, 4, 4)
  end
end
local function drawHero(g)
  local size = V.heroSize(g)
  local x, y, tilt = g.x, g.y, 0
  if g.moving and g.down <= 0 then y = y - abs(sin(V.time * 12)) * 11; tilt = sin(V.time * 12) * .06 end
  if g.down > 0 then tilt = -g.face * min(1, (1.6 - g.down) * 4) * 1.4 end
  local l = V.lunge or 0
  if l > 0 then x, y = x + V.lungeX * l * .3, y + V.lungeY * l * .3 end
  lg.setColor(0, 0, 0, .3); lg.ellipse("fill", g.x, g.y, size * .4, size * .12)
  color(CREAM, .85); lg.setLineWidth(4); lg.ellipse("line", g.x, g.y, size * .5, size * .17)   -- 내 동물 표시
  local puff = 1 + .16 * (V.gulp or 0)
  local red = (V.heroFlash or 0) * .6
  lg.setColor(1, 1 - red, 1 - red)
  Art.stand(Art.get(R.TIER_DIRS[R.tier(g.level)] .. "/" .. G.animalIds[g.animal + 1]), x, y, size, g.face > 0, puff, puff, tilt)
  if g.equip[4] == 1 and g.down <= 0 and not M.safeAt(g.island, g.x, g.y) then        -- 금 칼날
    local n = 1 + R.charmGrade(g.charms[4])
    for i = 1, n do
      local a = g.spin + i * 2 * pi / n
      local bx, by = g.x + cos(a) * R.BLADE, g.y - 30 + sin(a) * R.BLADE * .8
      local tx, ty = -sin(a) * 26, cos(a) * 26
      color(INK); lg.polygon("fill", bx - tx * 1.2, by - ty * 1.2, bx + cos(a) * 13, by + sin(a) * 13, bx + tx * 1.2, by + ty * 1.2, bx - cos(a) * 9, by - sin(a) * 9)
      color(ELEMENT[4]); lg.polygon("fill", bx - tx, by - ty, bx + cos(a) * 9, by + sin(a) * 9, bx + tx, by + ty, bx - cos(a) * 5, by - sin(a) * 5)
    end
  end
  local ratio = g.hp / g.stats.hp
  bar(g.x - 60, g.y - size - 26, 120, 20, ratio, V.heroColor(ratio))
  outlined(hpText(g), g.x - 90, g.y - size - 54, 180, "center", 24, CREAM)
end

local function world(g)
  lg.push()
  lg.translate(floor(CX - g.x + sin(V.time * 71) * V.shake), floor(CY - g.y + sin(V.time * 97) * V.shake * .6))
  ground(g); yard(g)
  for i = 1, #g.near do
    local e = g.near[i]
    if e.dead <= 0 and e.cast > 0 then           -- 내려치기 예고
      color(RED, .22); lg.circle("fill", e.cx, e.cy, R.CAST_RADIUS); color(RED, .5); lg.circle("fill", e.cx, e.cy, R.CAST_RADIUS * (1 - e.cast / R.CAST_TIME))
    end
  end
  if g.spill > 0 and g.spillAt == g.island then
    color(GOLD, .25 + .15 * sin(V.time * 5)); lg.circle("fill", g.spillX, g.spillY, 62)
    for i = 0, 6 do coin(g.spillX + cos(i * 2.4) * (12 + i * 5), g.spillY + sin(i * 2.4) * (8 + i * 3), 11) end
  end
  for i = #order, 1, -1 do order[i] = nil end
  for i = 1, #g.near do
    local e = g.near[i]
    if e.dead <= 0 and abs(e.x - g.x) < 520 and e.y - g.y > -720 and e.y - g.y < 960 then order[#order + 1] = e end
  end
  order[#order + 1] = g
  if g.x * g.x + g.y * g.y < 2.2e6 then
    order[#order + 1] = pillarSpot
    for k = 1, 4 do order[#order + 1] = HOUSES[k] end
  end
  for k = 1, 4 do totems[k].y = 1e9 end
  for n = 2, 3 do
    local s = M.safe[g.island][n]
    if abs(s.x - g.x) < 700 and abs(s.y - g.y) < 1000 then
      for k = 1, 2 do local t = totems[(n - 2) * 2 + k]; t.x, t.y = s.x + (k == 1 and -46 or 46), s.y - 70; order[#order + 1] = t end
    end
  end
  table.sort(order, byFoot)
  for i = 1, #order do
    local o = order[i]
    if o == g then drawHero(g) elseif o == pillarSpot then for k = 1, 4 do pillar(g, k) end
    elseif o.totem then totem(o.x, o.y, ELEMENT[g.island]) elseif o[1] then house(o[1], o[2], g.island, o[3]) else drawEnemy(g, o) end
  end
  for i = 1, #g.shots do
    local s = g.shots[i]
    if s.element == 1 then color(ELEMENT[2]); lg.circle("fill", s.x, s.y, 15); color(GOLD); lg.circle("fill", s.x, s.y, 8)
    else
      local a = math.atan2(s.vy, s.vx)
      lg.setLineWidth(12); color(ELEMENT[5], .85); lg.arc("line", "open", s.x - s.vx * .06, s.y - s.vy * .06, 48, a - .95, a + .95)
      lg.setLineWidth(4); color(CREAM, .8); lg.arc("line", "open", s.x - s.vx * .06, s.y - s.vy * .06, 53, a - .7, a + .7)
    end
  end
  for i = 1, #rings do
    local r = rings[i]
    local p = max(0, r.t / r.life)
    if r.follow then r.x, r.y = g.x, g.y - 40 end
    if r.t < 0 then p = 1 end
    color(r.c, 1 - p)
    if r.line then
      lg.setLineWidth(9)
      local mx, my = (g.x + r.x) / 2, (g.y + r.y) / 2 - 50
      lg.line(g.x, g.y - 30, mx, my, r.x, r.y - 30); lg.circle("fill", r.x, r.y - 30, 22 * (1 - p))
    else lg.setLineWidth(14 * (1 - p) + 2); lg.circle("line", r.x, r.y, r.r * (.4 + .6 * p)); color(r.c, .25 * (1 - p)); lg.circle("fill", r.x, r.y, r.r * (.4 + .6 * p)) end
  end
  for i = 1, #sparks do
    local s = sparks[i]
    local p = min(1, s.t / s.life)
    local x, y = s.x + (g.x - s.x) * p * p, s.y + (g.y - 45 - s.y) * p * p - 45 * sin(p * pi)
    if not s.art then local a = (1 - p) * p * 90; x, y = x + cos(p * 9 + s.r) * a, y + sin(p * 9 + s.r) * a * .6 end      -- 소용돌이
    if s.art then lg.setColor(1, 1, 1); Art.center(s.art, x, y - s.size * .4 * (1 - p), s.size * (1 - .85 * p))
    else color(s.c); lg.circle("fill", x, y, s.r * (1 - p * .4)) end
  end
  for i = 1, #floats do
    local f = floats[i]
    outlined(f.s, f.x - 150, f.y - 60 * f.t, 300, "center", f.f, f.c, min(1, (.8 - f.t) * 4))
  end
  lg.pop()
end

-- ── 화면 가장자리 길잡이: 가까운 쉼터·쏟은 정기 ──
local function guideTo(g, x, y, kind)
  local dx, dy = x - g.x, y - g.y
  if abs(dx) < 330 and dy > -430 and dy < 560 then return end
  local s = min((dx > 0 and 150 or 300) / max(1, abs(dx)), (dy < 0 and 370 or 480) / max(1, abs(dy)))
  local px, py, a = CX + dx * s, CY + dy * s, math.atan2(dy, dx)
  if kind == "home" then V.guideX, V.guideY = px, py
  elseif abs(px - V.guideX) < 80 and abs(py - V.guideY) < 80 then px = px + (px > CX and -90 or 90) end
  local c = kind == "home" and CREAM or GOLD
  color(INK, .8); lg.circle("fill", px, py, 34)
  color(c); lg.polygon("fill", px + cos(a) * 46, py + sin(a) * 46, px + cos(a + .5) * 32, py + sin(a + .5) * 32, px + cos(a - .5) * 32, py + sin(a - .5) * 32)
  if kind == "home" then lg.polygon("fill", px - 18, py - 1, px, py - 17, px + 18, py - 1); lg.rectangle("fill", px - 11, py - 1, 22, 14)
  else coin(px, py, 14) end
end
local function nearestSafe(g)
  local best, bd
  for k = 1, #M.safe[g.island] do
    local s = M.safe[g.island][k]
    local d = (s.x - g.x) ^ 2 + (s.y - g.y) ^ 2
    if not bd or d < bd then best, bd = s, d end
  end
  return best
end

-- 섬 지도: (cx, cy)를 섬 가운데로, k배로 줄여 그린다
local function islandMap(g, i, cx, cy, k)
  local mx, my = M.world(i, M.LENGTH / 2 - 350, 0)
  local function at(x, y) return cx + (x - mx) * k, cy + (y - my) * k end
  for d = -M.TAIL, M.LENGTH, 300 do
    local b = min(M.LENGTH, d + 300)
    local x1, y1 = at(M.world(i, d, -M.half(i, d, -1))); local x2, y2 = at(M.world(i, d, M.half(i, d, 1)))
    local x3, y3 = at(M.world(i, b, M.half(i, b, 1))); local x4, y4 = at(M.world(i, b, -M.half(i, b, -1)))
    color(LANDS[i][1]); if (x1 - x3) ^ 2 + (y1 - y3) ^ 2 > 1 then lg.polygon("fill", x1, y1, x2, y2, x3, y3, x4, y4) end
  end
  color(LANDS[i][6]); lg.setLineWidth(max(2, 150 * k))
  local px, py = at(0, 0)
  for d = 300, M.BOSS, 300 do local x, y = at(M.world(i, d, M.road(i, d))); lg.line(px, py, x, y); px, py = x, y end
  for ring = 2, 6, 2 do
    local d, l = M.side(i, ring)
    local x1, y1 = at(M.world(i, d, M.road(i, d))); local x2, y2 = at(M.world(i, d, l))
    lg.line(x1, y1, x2, y2)
  end
  for n = 1, #M.safe[i] do local s = M.safe[i][n]; local x, y = at(s.x, s.y); color(CREAM); lg.circle("fill", x, y, max(3, s.r * k)) end
  for n = 1, #g.enemies do
    local e = g.enemies[n]
    if e.dir == i and e.kind == "elite" and e.dead <= 0 then local x, y = at(e.x, e.y); color(GOLD); lg.circle("fill", x, y, max(3, 130 * k)) end
  end
  local b = g.bosses[i]
  local bx, by = at(b.hx, b.hy)
  color(INK); lg.circle("fill", bx, by, max(6, 260 * k)); color(g.beaten[i] == 1 and DIM or RED); lg.circle("fill", bx, by, max(4, 200 * k))
  if g.spill > 0 and g.spillAt == i then local x, y = at(g.spillX, g.spillY); color(GOLD); lg.circle("fill", x, y, max(4, 160 * k)) end
  if g.island == i then
    local x, y = at(g.x, g.y)
    color(INK); lg.circle("fill", x, y, max(7, 220 * k)); color(ELEMENT[1]); lg.circle("fill", x, y, max(5, 170 * k))
  end
end
local function minimap(g)
  button("map", nil, 566, 104, 146, 146)
  color(INK, .7); lg.rectangle("fill", 566, 104, 146, 146, 16)
  islandMap(g, g.island, 639, 177, .0131)
end

local function header(g)
  lg.setColor(.05, .05, .1, .76); lg.rectangle("fill", 0, 0, W, 92)
  text(memo("lv", g.level, level), 22, 12, 160, "left", 36)
  text(R.TIER_NAMES[R.tier(g.level)], 150, 21, 90, "left", 24, DIM)
  bar(22, 62, 216, 16, g.exp / R.expNeed(g.level), ELEMENT[5])
  local fill = g.pouch / g.stats.pouch
  gourd(282, 48, 1 + .25 * (V.gourd or 0), fill)
  text(num("pouch", g.pouch), 312, 14, 120, "left", 24)
  bar(312, 48, 110, 16, fill, GOLD)
  coin(462, 46, 15); text(num("gold", g.gold), 486, 33, 110, "left", 24, GOLD)
  luckMark(604, 46, 13); text(num("luck", g.luck), 622, 33, 40)
  button("sound", nil, 648, 4, 72, 84)
  color(V.sound and CREAM or DIM); lg.polygon("fill", 662, 40, 671, 40, 683, 29, 683, 65, 671, 54, 662, 54)
  lg.setLineWidth(3)
  if V.sound then lg.arc("line", "open", 684, 47, 12, -.9, .9) else lg.line(690, 40, 704, 54); lg.line(704, 40, 690, 54) end
  minimap(g)
  text(M.REGIONS[g.island].name, 560, 254, 158, "center", 24, CREAM)
  if g.era > 1 then outlined(memo("era", g.era, function(v) return v .. "운" end), 560, 284, 158, "center", 24, GOLD) end
  local b = g.bosses[g.island]
  if b.dead <= 0 and b.moved and (b.x - g.x) ^ 2 + (b.y - g.y) ^ 2 < 640 ^ 2 then
    bar(110, 118, 430, 34, b.hp / b.maxHp, RED)
    outlined(hpText(b), 110, 120, 430, "center", 24, CREAM)
    box(265, 156, 120, 44, INK, 9); box(268, 159, 114, 38, ELEMENT[b.element + 1], 8)
    text(memo("bossGain", b, function(o) return G.elementHanja[o.element + 1] .. " " .. o.gain end), 265, 160, 120, "center", 36, INK)
  end
end

-- ── 오른쪽 정보창: 흡수한 오행과 그것이 올려 주는 능력 ──
local ABILITY = {
  { "회복", function(s) return s.hp * s.regen end, function(v) return V.number(v) .. "/초" end },
  { "공격", function(s) return s.atk end, function(v) return V.number(v) end },
  { "방어", function(s) return s.defense end, function(v) return V.number(v) end },
  { "치명", function(s) return s.critDamage end, function(v) return ("%d%%"):format(v * 100 + .5) end },
  { "속도", function(s) return s.haste end, function(v) return ("%d%%"):format(v * 100 + .5) end },
}
V.glow = { 0, 0, 0, 0, 0 }
local function info(g)
  local x, y = 548, 322
  color(INK, .78); lg.rectangle("fill", x, y, 164, 402, 14)
  for i = 1, 5 do
    local ry, a = y + 8 + (i - 1) * 78, ABILITY[i]
    if V.glow[i] > 0 then color(ELEMENT[i], .45 * V.glow[i]); lg.rectangle("fill", x + 4, ry - 2, 156, 76, 10) end
    box(x + 8, ry + 4, 44, 44, ELEMENT[i], 8)
    text(G.elementHanja[i], x + 8, ry + 8, 44, "center", 36, INK)
    text(num("abs" .. i, g.absorb[i]), x + 58, ry + 6, 100, "right", 36, ELEMENT[i])
    text(a[1], x + 8, ry + 48, 60, "left", 24, DIM)
    text(memo("abl" .. i, a[2](g.stats), a[3]), x + 52, ry + 48, 106, "right", 24, CREAM)
  end
end

-- 부적 그림: 종이 부적에 오행 글자
local function charm(x, y, s, i, on)
  color(INK, on and 1 or .5); lg.rectangle("fill", x - 24 * s, y - 34 * s, 48 * s, 68 * s, 5)
  color(on and CREAM or LINE); lg.rectangle("fill", x - 21 * s, y - 31 * s, 42 * s, 62 * s, 4)
  color(ELEMENT[i], on and 1 or .5); lg.rectangle("fill", x - 21 * s, y - 31 * s, 42 * s, 9 * s); lg.rectangle("fill", x - 21 * s, y + 22 * s, 42 * s, 9 * s)
  text(G.elementHanja[i], x - 30, y - 18, 60, "center", 36, on and INK or DIM)
end
local function charmButton(g)
  local x, y = 24, 118 + 40
  local shown = 0
  button("bag", nil, x - 10, y - 10, 90 + 4 * 0, 330)
  for i = 1, 5 do
    if g.equip[i] == 1 then charm(x + 32, y + 36 + shown * 76, 1, i, true); shown = shown + 1 end
  end
  for k = shown + 1, 4 do
    local open = k <= R.slots(g)
    local cy = y + 36 + (k - 1) * 76
    color(INK, open and .6 or .3); lg.rectangle("fill", x + 8, cy - 34, 48, 68, 5)
    if open then color(CREAM, .7); lg.rectangle("fill", x + 29, cy - 12, 6, 24); lg.rectangle("fill", x + 20, cy - 3, 24, 6)
    else color(CREAM, .35); lg.rectangle("fill", x + 22, cy - 2, 20, 15, 3); lg.setLineWidth(3); lg.circle("line", x + 32, cy - 5, 7) end
  end
end

-- ── 마당: 네 기둥 세우기 ──
local VALUES = {
  function(s) return s.hp end, function(s) return s.pouch end, function(s) return s.atk end, function(s) return s.speed end,
}
local function pillars(g)
  local top = 836
  button("panel", nil, 0, top, W, H - top)
  color(PANEL, .96); lg.rectangle("fill", 0, top, W, H - top + 20, 18)
  for i = 1, 4 do
    local x, c, lv = 14 + (i - 1) * 174, g.hand[i], g.pillars[i]
    local match = c >= 0 and G.resonates(c)
    box(x, top + 14, 168, 360, CARD)
    if match then color(GOLD); lg.setLineWidth(4); lg.rectangle("line", x + 2, top + 16, 164, 356, 10) end
    text(PILLARS[i], x + 12, top + 22, 80, "left", 24, match and GOLD or CREAM)
    text(memo("plv" .. i, lv, tostring), x + 80, top + 22, 76, "right", 24, DIM)
    if c >= 0 then
      box(x + 14, top + 56, 68, 68, ELEMENT[G.stemElement(c) + 1]); text(G.stems[c % 10 + 1], x + 14, top + 66, 68, "center", 48, INK)
      box(x + 86, top + 56, 68, 68, ELEMENT[G.branchElement(c) + 1]); text(G.branches[c % 12 + 1], x + 86, top + 66, 68, "center", 48, INK)
    else box(x + 14, top + 56, 68, 68, INK); box(x + 86, top + 56, 68, 68, INK) end
    text(R.PILLARS[i].effect, x, top + 134, 168, "center", 24, DIM)
    text(num("val" .. i, VALUES[i](g.stats)), x, top + 162, 168, "center", 36)
    local full, can = R.PILLARS[i].max and lv >= R.PILLARS[i].max, R.canRaise(g, i)
    local held = button("raise", i, x, top + 206, 168, 78)
    box(x + 10, top + 212 + (held and 3 or 0), 148, 66, can and GOLD or LINE)
    if full then text("최대", x + 10, top + 232, 148, "center", 24, DIM)
    else
      color(can and INK or DIM); lg.polygon("fill", x + 20, top + 255, x + 31, top + 236, x + 42, top + 255)
      text(num("cost" .. i, R.pillarCost(lv)), x + 44, top + 232, 108, "center", 24, can and INK or DIM)
    end
    local ok = g.luck > 0 and c >= 0
    button("reroll", i, x, top + 286, 84, 84); box(x + 10, top + 292, 70, 70, ok and GOLD or LINE)
    color(INK); lg.setLineWidth(5); lg.arc("line", "open", x + 45, top + 327, 17, .4, 5.3); lg.polygon("fill", x + 50, top + 304, x + 66, top + 312, x + 52, top + 322)
    button("flip", i, x + 84, top + 286, 84, 84); box(x + 88, top + 292, 70, 70, ok and CREAM or LINE)
    local yang = c < 0 or G.isYang(c)
    color(yang and RED or INK); lg.arc("fill", x + 123, top + 327, 21, -pi / 2, pi / 2); color(yang and INK or RED); lg.arc("fill", x + 123, top + 327, 21, pi / 2, pi * 1.5)
  end
  local b = g.bonus
  for i = 1, 5 do
    local x = 14 + (i - 1) * 58
    box(x, top + 384, 52, 48, ELEMENT[i], 8, b.letters[i] > 0 and 1 or .3); text(memo("let" .. i, b.letters[i], tostring), x, top + 390, 52, "center", 36, INK)
  end
  local mark = b.combo >= 0 and COMBOS[b.combo + 1] or b.bad > 0 and "충·자형" or b.resonance > 0 and "공명" or ""
  text(mark, 310, top + 398, 200, "center", 24, b.combo < 0 and b.bad > 0 and RED or GOLD)
  text(memo("all", b.all, function(v) return ("×%.2f"):format(v) end), 530, top + 390, 176, "right", 36, b.all >= 1 and GOLD or RED)
end

local function veil() button("veil", nil, 0, 0, W, H); lg.setColor(.03, .03, .07, .82); lg.rectangle("fill", 0, 0, W, H) end

local function bag(g)
  veil()
  outlined("부적", 0, 250, W, "center", 48, GOLD)
  text(memo("slots", R.equipped(g) * 10 + R.slots(g), function(v) return floor(v / 10) .. " / " .. v % 10 end), 0, 316, W, "center", 36)
  for i = 1, 5 do
    local y, n = 380 + (i - 1) * 124, g.charms[i]
    local grade, on = R.charmGrade(n), g.equip[i] == 1
    button("charm", i - 1, 40, y, 640, 112)
    box(40, y, 640, 112, CARD, 14)
    if on then color(GOLD); lg.setLineWidth(4); lg.rectangle("line", 42, y + 2, 636, 108, 13) end
    charm(94, y + 56, 1.2, i, n > 0)
    text(CHARMS[i], 154, y + 16, 200, "left", 36, n > 0 and CREAM or DIM)
    for k = 1, 5 do color(k <= grade and GOLD or LINE); lg.circle("fill", 164 + (k - 1) * 26, y + 82, 9) end
    if grade > 0 and grade < 5 then bar(330, y + 74, 200, 16, (n - 3 ^ (grade - 1)) / (3 ^ grade - 3 ^ (grade - 1)), ELEMENT[i]) end
    if n > 0 then
      color(on and ELEMENT[1] or LINE); lg.circle("fill", 624, y + 56, 24)
      if on then color(INK); lg.setLineWidth(6); lg.line(613, y + 57, 621, y + 66, 636, y + 47) end
    end
  end
  button("bag", nil, 230, 1020, 260, 90); box(230, 1024, 260, 80, GOLD); text("닫기", 230, 1044, 260, "center", 36, INK)
end

local function fortune(g)
  veil()
  outlined("대운", 0, 330, W, "center", 48, GOLD)
  for i = 1, 3 do
    local f, x = R.FORTUNES[g.choices[i]], 30 + (i - 1) * 224
    local held = button("fortune", i, x, 430, 212, 360) and 6 or 0
    box(x, 430 + held, 212, 360, CARD, 14)
    color(ELEMENT[f.element + 1]); lg.setLineWidth(4); lg.rectangle("line", x + 3, 433 + held, 206, 354, 12); lg.circle("fill", x + 106, 540, 54)
    text(G.elementHanja[f.element + 1], x, 517, 212, "center", 48, INK)
    text(f.name, x, 630, 212, "center", 24); text(f.text, x + 6, 680, 200, "center", 24, GOLD)
  end
end

local function offline()
  veil()
  box(110, 460, 500, 280, CARD, 16)
  outlined("다녀온 사이", 110, 490, 500, "center", 36, CREAM)
  coin(250, 582, 18); text(V.offline, 285, 564, 300, "left", 36, GOLD)
  button("close", nil, 230, 636, 260, 80); box(230, 640, 260, 72, GOLD); text("받기", 230, 656, 260, "center", 36, INK)
end

-- 기둥 단추: 어디서든 연다. 세울 수 있으면 반짝인다
local function pillarButton(g)
  local x, y, can = 600, 1150, false
  for i = 1, 4 do if R.canRaise(g, i) then can = true end end
  button("pillars", nil, x - 8, y - 8, 116, 116)
  color(INK, .85); lg.circle("fill", x + 50, y + 50, 52); color(can and GOLD or LINE); lg.setLineWidth(5); lg.circle("line", x + 50, y + 50, 50 + (can and 2 * sin(V.time * 6) or 0))
  for k = 0, 3 do color(g.pillars[k + 1] > 0 and GOLD or DIM); lg.rectangle("fill", x + 22 + k * 15, y + 32, 10, 38, 2) end
  color(CREAM); lg.rectangle("fill", x + 18, y + 72, 64, 5, 2)
end

-- 포탈: 갈 섬 고르기
local function portalMenu(g)
  veil()
  outlined("포탈", 0, 150, W, "center", 48, GOLD)
  for i = 1, 5 do
    local y, here = 230 + (i - 1) * 170, i == g.island and M.safeAt(g.island, g.x, g.y) and M.safeAt(g.island, g.x, g.y).village
    local held = button("travel", i, 40, y, 640, 156)
    box(40, y + (held and 4 or 0), 640, 156, LANDS[i][4], 16); color(LANDS[i][1]); lg.rectangle("fill", 48, y + 8 + (held and 4 or 0), 624, 140, 12)
    color(ELEMENT[i]); lg.setLineWidth(5); lg.rectangle("line", 42, y + 2 + (held and 4 or 0), 636, 152, 14)
    lg.circle("fill", 112, y + 78, 42); text(G.elementHanja[i], 62, y + 55, 100, "center", 48, INK)
    outlined(M.REGIONS[i].name, 172, y + 26, 260, "left", 36, CREAM)
    if g.home == i then color(CREAM); lg.polygon("fill", 178, y + 104, 198, y + 86, 218, y + 104); lg.rectangle("fill", 185, y + 104, 26, 17) end
    if here then outlined("여기", 232, y + 90, 90, "left", 24, GOLD) end
    local b = g.bosses[i]
    lg.setColor(1, 1, 1, g.beaten[i] == 1 and .3 or 1); Art.center(Art.get("divine/" .. DIVINE[i]), 590, y + 78, 126)
    if g.beaten[i] == 1 then color(GOLD); lg.setLineWidth(12); lg.line(560, y + 80, 582, y + 104, 626, y + 52) end
  end
  button("portal", nil, 230, 1100, 260, 90); box(230, 1104, 260, 80, GOLD); text("닫기", 230, 1124, 260, "center", 36, INK)
end

local function bigMap(g)
  veil()
  outlined(M.REGIONS[g.island].name, 0, 150, W, "center", 48, GOLD)
  color(LANDS[g.island][4]); lg.rectangle("fill", 30, 230, 660, 760, 20)
  islandMap(g, g.island, 360, 610, .062)
  button("map", nil, 230, 1040, 260, 90); box(230, 1044, 260, 80, GOLD); text("닫기", 230, 1064, 260, "center", 36, INK)
end

-- ── 시작: 내 사주 ──
V.birth = { year = 1995, month = 1, day = 1, hour = -1 }
local HOURS = G.branchNames
function V.turn(field, way)
  local b = V.birth
  if field == "year" then b.year = max(S.minYear, min(S.maxYear, b.year + way))
  elseif field == "month" then b.month = (b.month - 1 + way) % 12 + 1
  elseif field == "day" then b.day = (b.day - 1 + way) % S.daysIn(b.year, b.month) + 1
  else b.hour = (b.hour + 1 + way) % 13 - 1 end
  b.day = min(b.day, S.daysIn(b.year, b.month))
  b.pillars = nil
end
function V.birthPillars()
  local b = V.birth
  b.pillars = b.pillars or S.pillars(b.year, b.month, b.day, b.hour)
  return b.pillars
end
local function stepper(field, label, x, w)
  local y = 262
  text(label, x, y - 44, w, "center", 24, DIM)
  local up = button("turnUp", field, x, y, w, 76); box(x, y, w, 72, up and LINE or CARD, 12)
  color(CREAM); lg.polygon("fill", x + w / 2 - 20, y + 48, x + w / 2, y + 22, x + w / 2 + 20, y + 48)
  local b = V.birth
  local value = field == "hour" and (b.hour < 0 and "모름" or HOURS[b.hour + 1] .. "시") or b[field]
  text(value, x, y + 88, w, "center", 48, GOLD)
  local down = button("turnDown", field, x, y + 156, w, 76); box(x, y + 156, w, 72, down and LINE or CARD, 12)
  color(CREAM); lg.polygon("fill", x + w / 2 - 20, y + 180, x + w / 2, y + 206, x + w / 2 + 20, y + 180)
end
-- keep: 옛 저장을 이어 하는 경우의 내 동물 번호(없으면 nil)
function V.drawBirth(keep)
  count = 0
  local p = V.birthPillars()
  local home = G.stemElement(p[3]) + 1
  local land = LANDS[home]
  color(land[4]); lg.rectangle("fill", 0, 0, W, H)
  for i = 0, 11 do lg.setColor(1, 1, 1, .09); lg.setLineWidth(4); lg.arc("line", "open", (i * 197 + V.time * 14) % 800 - 40, 620 + i * 53, 30, pi * 1.2, pi * 1.8) end
  color({ .87, .79, .58 }); lg.ellipse("fill", 360, 1010, 330, 130); color(land[1]); lg.ellipse("fill", 360, 1000, 306, 112)
  outlined("팔자키우기", 0, 56, W, "center", 72, GOLD)
  text("태어난 날 (양력)", 0, 160, W, "center", 24)
  stepper("year", "년", 30, 190); stepper("month", "월", 236, 140); stepper("day", "일", 392, 140); stepper("hour", "시", 548, 142)
  for i = 1, 4 do
    local x, c = 88 + (i - 1) * 140, p[i]
    local me = i == 3
    text(PILLARS[i], x, 520, 124, "center", 24, me and GOLD or CREAM)
    for k = 0, 1 do
      local e = c < 0 and 0 or (k == 0 and G.stemElement(c) or G.branchElement(c)) + 1
      box(x + 20, 556 + k * 92, 84, 84, e > 0 and ELEMENT[e] or CARD)
      if e > 0 then text(k == 0 and G.stems[c % 10 + 1] or G.branches[c % 12 + 1], x + 20, 574 + k * 92, 84, "center", 48, INK) end
    end
    if me then color(CREAM); lg.setLineWidth(5); lg.rectangle("line", x + 18, 554, 88, 88, 11) end       -- 일간 = 나
  end
  house(190, 990, home, 1.15); house(545, 1000, home, 1)
  lg.setColor(0, 0, 0, .25); lg.ellipse("fill", 360, 1050, 80, 20)
  lg.setColor(1, 1, 1); Art.stand(Art.get("cubs/" .. G.animalIds[(keep or p[1] % 12) + 1]), 360, 1050 - abs(sin(V.time * 3)) * 8, 200, true)
  outlined(M.REGIONS[home].name .. " 마을", 0, 776, W, "center", 48, CREAM)
  local held = button("start", nil, 190, 1140, 340, 100)
  box(190, 1144 + (held and 4 or 0), 340, 88, GOLD, 16); text("시작", 190, 1158 + (held and 4 or 0), 340, "center", 48, INK)
end

function V.blocked(g) return V.bag or V.panel or V.portal or V.map or V.offline ~= nil or g.pending > 0 end
function V.draw(g)
  count = 0
  world(g)
  if g.hp < g.stats.hp * .3 and g.down <= 0 then        -- 위험: 가장자리 붉은빛
    for i = 0, 5 do color(RED, .07); lg.setLineWidth(26 - i * 4); lg.rectangle("line", 0, 0, W, H) end
  end
  V.guideX, V.guideY = -999, -999
  local s = nearestSafe(g)
  guideTo(g, s.x, s.y, "home")
  if g.spill > 0 and g.spillAt == g.island then guideTo(g, g.spillX, g.spillY, "spill") end
  header(g); info(g); charmButton(g); pillarButton(g)
  local st = V.stick
  if st then
    lg.setLineWidth(5); color(CREAM, .35); lg.circle("line", st.x, st.y, 92); color(CREAM, .5); lg.circle("fill", st.x + st.mx * 92, st.y + st.my * 92, 38)
  elseif V.hint then
    local p = sin(V.time * 2.2)
    lg.setLineWidth(5); color(CREAM, .5); lg.circle("line", CX, 960, 62); color(CREAM, .85); lg.circle("fill", CX + p * 50, 960, 24)
  end
  if V.noticeTime > 0 then outlined(V.notice, 0, 300, W, "center", 48, GOLD, min(1, V.noticeTime * 2)) end
  if V.flash > 0 then lg.setColor(1, 1, .9, V.flash * .8); lg.rectangle("fill", 0, 0, W, H) end
  if V.offline then offline() elseif g.pending > 0 then fortune(g) elseif V.bag then bag(g)
  elseif V.portal then portalMenu(g) elseif V.map then bigMap(g)
  elseif V.panel then veil(); button("pillars", nil, 0, 0, W, 836); pillars(g) end
end

function V.load()
  for _, size in ipairs({ 24, 36, 48, 72 }) do font[size] = lg.newFont("assets/fonts/Galmuri11.ttf", size) end
end

return V
