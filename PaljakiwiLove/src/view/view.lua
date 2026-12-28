-- 화면 그리기(게임 좌표 720×1280). 규칙은 고치지 않고, 누를 수 있는 곳만 buttons에 등록한다.
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local Art = require("src.view.art")
local V = { tab = 1, time = 0, scroll = 0, shake = 0, notice = nil, noticeTime = 0, offline = nil }

local lg = love.graphics
local W, H, GROUND = 720, 1280, 596
local floor, min, max, sin, abs = math.floor, math.min, math.max, math.sin, math.abs
local font = {}
local INK, PANEL, CARD, LINE = { .07, .07, .12 }, { .11, .11, .18 }, { .17, .17, .26 }, { .29, .29, .4 }
local CREAM, DIM, GOLD, RED = { .97, .93, .83 }, { .62, .61, .68 }, { .97, .77, .34 }, { .9, .33, .3 }
local ELEMENT = { { .36, .72, .43 }, { .91, .39, .3 }, { .82, .62, .33 }, { .76, .8, .87 }, { .32, .56, .9 } }
-- 하늘 위·아래, 먼 산, 가까운 산, 땅(5단계마다 오행 순으로 바뀐다)
local LANDS = {
  { { .16, .33, .4 }, { .66, .82, .66 }, { .3, .5, .47 }, { .2, .38, .33 }, { .17, .28, .2 } },
  { { .33, .14, .27 }, { .96, .56, .36 }, { .55, .25, .29 }, { .38, .16, .22 }, { .26, .12, .15 } },
  { { .37, .29, .3 }, { .95, .8, .52 }, { .62, .47, .35 }, { .45, .33, .26 }, { .31, .22, .17 } },
  { { .22, .26, .38 }, { .8, .85, .9 }, { .47, .53, .64 }, { .32, .37, .48 }, { .21, .24, .32 } },
  { { .06, .09, .24 }, { .3, .47, .72 }, { .17, .26, .48 }, { .11, .18, .36 }, { .08, .12, .24 } },
}
local DIVINE = { "azure-dragon", "vermilion-bird", "earth-dragon", "white-tiger", "black-tortoise" }
local PILLARS = { "연주", "월주", "일주", "시주" }
local COMBOS = { "삼합 목", "삼합 화", "삼합 금", "삼합 수", "방합 봄", "방합 여름", "방합 가을", "방합 겨울" }
local TABS = { "기운", "명식", "도감" }

-- ── 큰 수 표기(만·억·조…). 자리마다 마지막 값을 기억해 같은 값이면 글자를 새로 만들지 않는다 ──
local UNITS = { "", "만", "억", "조", "경", "해", "자", "양", "구", "간" }
function V.number(v)
  if v < 10000 then return ("%d"):format(floor(v)) end
  local u = min(#UNITS, floor(math.log(v) / math.log(10000) + 1e-9) + 1)
  local x = v / 10000 ^ (u - 1)
  if x >= 10000 then return ("%.1e"):format(v) end
  return (x < 100 and "%.1f%s" or "%d%s"):format(x < 100 and x or floor(x), UNITS[u])
end
local memoValue, memoText = {}, {}
local function memo(slot, value, make)
  if memoValue[slot] ~= value then memoValue[slot], memoText[slot] = value, make(value) end
  return memoText[slot]
end
local function num(slot, v) return memo(slot, floor(v), V.number) end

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
local function coin(x, y, r) color(GOLD); lg.circle("fill", x, y, r); color(INK, .5); lg.circle("line", x, y, r * .55) end
local function luckMark(x, y, r) color(RED); lg.circle("fill", x, y, r); color(CREAM); lg.circle("fill", x, y - r * .4, r * .22); lg.circle("fill", x, y + r * .4, r * .22) end

-- ── 연출: 떠오르는 숫자와 기운 조각 ──
local floats, sparks = {}, {}
local function float(s, x, y, c, f)
  if #floats > 24 then table.remove(floats, 1) end
  floats[#floats + 1] = { s = s, x = x, y = y, c = c, f = f or 24, t = 0 }
end
local function burst(x, y, tx, ty, c, n)
  for _ = 1, n do
    if #sparks > 90 then return end
    local a = love.math.random() * math.pi * 2
    local d = 20 + love.math.random() * 70
    sparks[#sparks + 1] = { x = x, y = y, mx = x + math.cos(a) * d * 1.6, my = y + sin(a) * d - 40, tx = tx, ty = ty, c = c, t = -love.math.random() * .1, r = 4 + love.math.random() * 6 }
  end
end
local function fade(list, dt, life)
  for i = #list, 1, -1 do
    list[i].t = list[i].t + dt
    if list[i].t >= life then table.remove(list, i) end
  end
end
function V.say(s) V.notice, V.noticeTime = s, 2 end

local HERO_X, ENEMY_X = 190, 530
function V.heroSize(g)
  local t = R.tier(g.level)
  local from, to = R.EVOLVE[t], R.EVOLVE[t + 1] or 160
  return 150 + (t - 1) * 28 + 45 * min(1, (g.level - from) / (to - from))
end

-- 규칙이 남긴 일을 연출로 바꾼다. 소리 이름은 play로 넘긴다
function V.consume(g, play)
  for i = 1, #g.events do
    local e = g.events[i]
    local k = e.kind
    if k == "hit" then
      float(V.number(e.a), ENEMY_X + love.math.random(-40, 40), g.enemy.boss and 330 or 345, e.b and GOLD or CREAM, e.b and 48 or 36)
      V.heroJump, V.enemyFlash = 1, 1
      play("hit")
    elseif k == "hurt" then
      float("-" .. V.number(e.a), HERO_X + love.math.random(-30, 30), 345, RED, 36); V.heroFlash = 1
    elseif k == "chomp" then V.chompTime = .35; V.shake = 9; play("chomp")
    elseif k == "eat" then
      burst(ENEMY_X, 510, HERO_X, 500, ELEMENT[g.enemy.element + 1], g.enemy.boss and 34 or 14)
      if e.a then float("꿀꺽! ×2", 330, 350, GOLD, 48) end
      play("eat")
    elseif k == "gold" then float("+" .. V.number(e.a), HERO_X, 360, GOLD); V.gulp = 1
    elseif k == "level" then float("LV " .. e.a, HERO_X, 320, ELEMENT[1], 36); play("level")
    elseif k == "evolve" then V.flash = 1; V.shake = 14; V.say(R.TIER_NAMES[R.tier(g.level)] .. " 진화"); play("evolve")
    elseif k == "dex" then V.say(G.animalNames[e.a + 1] .. " 도감 달성"); play("level")
    elseif k == "clear" then V.say(e.a .. "단계"); play("level")
    elseif k == "down" then V.say("사냥하며 힘 기르기"); play("down") end
  end
  for i = #g.events, 1, -1 do g.events[i] = nil end
end

function V.update(g, dt)
  V.time = V.time + dt
  fade(floats, dt, .9); fade(sparks, dt, .6)
  V.shake = max(0, V.shake - 30 * dt)
  V.noticeTime = max(0, V.noticeTime - dt)
  for _, k in ipairs({ "heroJump", "enemyFlash", "heroFlash", "gulp" }) do V[k] = max(0, (V[k] or 0) - 6 * dt) end
  V.flash = max(0, (V.flash or 0) - 1.4 * dt)
  V.chompTime = max(0, (V.chompTime or 0) - dt)
  if g and g.phase == "walk" and g.pending == 0 then V.scroll = V.scroll + 240 * dt end
end

-- ── 전투 장면 ──
local function hills(offset, base, height, step, c)
  color(c)
  local first = floor(offset / step)
  for i = first, first + floor(W / step) + 2 do
    local n = (i * 7919) % 97 / 97
    local x, h = i * step - offset, height * (.55 + .45 * n)
    lg.polygon("fill", x - step * .95, base, x - step * .2, base - h * .82, x, base - h, x + step * .25, base - h * .78, x + step * .95, base)
  end
end
local function sky(land)
  local top, low = land[1], land[2]
  for i = 0, 23 do
    local p = i / 23
    lg.setColor(top[1] + (low[1] - top[1]) * p, top[2] + (low[2] - top[2]) * p, top[3] + (low[3] - top[3]) * p)
    lg.rectangle("fill", -20, i * 25, W + 40, 26)
  end
end

local function enemyArt(e)
  if e.divine then return Art.get("divine/" .. DIVINE[e.element + 1]) end
  return Art.get(R.TIER_DIRS[e.tier] .. "/" .. G.animalIds[e.animal + 1])
end

local function scene(g)
  local land = LANDS[floor((g.stage - 1) / 5) % 5 + 1]
  lg.push()
  if V.shake > 0 then lg.translate(sin(V.time * 71) * V.shake, sin(V.time * 97) * V.shake * .6) end
  sky(land)
  lg.setColor(1, .97, .85, .85); lg.circle("fill", 560, 215, 52)
  hills(V.scroll * .15, GROUND, 260, 210, land[3])
  hills(V.scroll * .4, GROUND, 150, 150, land[4])
  color(land[5]); lg.rectangle("fill", -20, GROUND - 30, W + 40, 150)
  color(land[4])
  for i = 0, 8 do lg.ellipse("fill", (i * 97 - V.scroll) % 860 - 60, GROUND + 22 + i % 3 * 14, 26, 4) end

  -- 상대
  local e = g.enemy
  local art = enemyArt(e)
  local size = e.boss and 285 or 165
  local ex, ey, scale, turn = ENEMY_X, GROUND, 1, 0
  if g.phase == "walk" then ex = ENEMY_X + 330 * (1 - g.timer / R.WALK) ^ 1.5
  elseif g.phase == "eat" then      -- 작아지며 입으로 빨려 든다
    local p = min(1, g.timer / R.EAT)
    ex, ey = ENEMY_X + (HERO_X + 50 - ENEMY_X) * p * p, GROUND - 90 * p - 60 * sin(p * math.pi)
    scale, turn = 1 - .9 * p, -p * 3
  end
  if g.phase ~= "down" or e.boss then
    lg.setColor(0, 0, 0, .28 * scale); lg.ellipse("fill", ex, GROUND + 2, size * .4 * scale, 11 * scale)
    local breathe = 1 + .02 * sin(V.time * 4)
    local red = (V.enemyFlash or 0) * .55
    lg.setColor(1, 1 - red, 1 - red)
    Art.stand(art, ex + (V.enemyFlash or 0) * 12, ey, size * scale, false, 1 / breathe, breathe, turn)
  end

  -- 나: 걷기 통통, 때릴 때 앞으로, 먹으면 부풀기
  local hero = Art.get(R.TIER_DIRS[R.tier(g.level)] .. "/" .. G.animalIds[g.animal + 1])
  local hs = V.heroSize(g)
  local hx, hy, tilt = HERO_X, GROUND, 0
  if g.phase == "walk" then hy = hy - abs(sin(V.time * 11)) * 14; tilt = sin(V.time * 11) * .05 end
  hx = hx + (V.heroJump or 0) * 46
  if V.chompTime > 0 then hx = hx + 210 * sin(V.chompTime / .35 * math.pi) end
  if g.phase == "down" then tilt = -min(1, g.timer * 3) * 1.4 end
  local puff = 1 + .16 * (V.gulp or 0) + .02 * sin(V.time * 3)
  lg.setColor(0, 0, 0, .28); lg.ellipse("fill", hx, GROUND + 2, hs * .4, 11)
  local hurt = (V.heroFlash or 0) * .6
  lg.setColor(1, 1 - hurt, 1 - hurt)
  Art.stand(hero, hx, hy, hs, true, puff, 1 + (puff - 1) * .5, tilt)

  for i = 1, #sparks do
    local s = sparks[i]
    if s.t > 0 then
      local p = s.t / .6; local q = 1 - p
      color(s.c, 1 - p * .3)
      lg.circle("fill", q * q * s.x + 2 * q * p * s.mx + p * p * s.tx, q * q * s.y + 2 * q * p * s.my + p * p * s.ty, s.r * (1 - p * .5))
    end
  end
  for i = 1, #floats do
    local f = floats[i]
    outlined(f.s, f.x - 200, f.y - 70 * f.t, 400, "center", f.f, f.c, min(1, (0.9 - f.t) * 4))
  end
  lg.pop()

  -- 체력 막대
  local eTop = GROUND - size - 26
  if g.phase == "fight" then
    if e.boss then
      bar(110, 196, 500, 24, e.hp / e.maxHp, ELEMENT[e.element + 1])
      bar(110, 224, 500, 10, g.bossTime / R.BOSS_TIME, GOLD)
    else bar(ex - 65, eTop, 130, 14, e.hp / e.maxHp, ELEMENT[e.element + 1]) end
    local line = R.chompLine(g)      -- 한입 기준선
    color(CREAM)
    if e.boss then lg.rectangle("fill", 110 + 500 * line, 196, 3, 24) else lg.rectangle("fill", ex - 65 + 130 * line, eTop, 3, 14) end
  end
  bar(HERO_X - 75, GROUND + 26, 150, 18, g.hp / g.stats.hp, ELEMENT[1])
end

local function header(g)
  lg.setColor(.05, .05, .1, .72); lg.rectangle("fill", 0, 0, W, 92)
  text(memo("lv", g.level, function(v) return "LV " .. v end), 24, 14, 200, "left", 36)
  text(R.TIER_NAMES[R.tier(g.level)], 180, 22, 120, "left", 24, DIM)
  bar(24, 62, 260, 16, g.exp / R.expNeed(g.level), ELEMENT[5])
  coin(330, 46, 15); text(num("gold", g.gold), 354, 32, 160)
  luckMark(520, 46, 15); text(num("luck", g.luck), 544, 32, 80)
  -- 소리 단추
  button("sound", nil, 630, 8, 84, 76)
  color(V.sound and CREAM or DIM)
  lg.polygon("fill", 652, 38, 662, 38, 676, 26, 676, 66, 662, 54, 652, 54)
  lg.setLineWidth(3)
  if V.sound then lg.arc("line", "open", 676, 46, 14, -.9, .9) else lg.line(684, 38, 698, 54); lg.line(698, 38, 684, 54) end

  outlined(memo("stage", g.stage, function(v) return v .. "단계" end), 0, 104, W, "center", 36, CREAM)
  for i = 1, R.WAVES do
    local x = W / 2 + (i - 4.5) * 34
    color(INK); lg.circle("fill", x, 166, i == R.WAVES and 13 or 9)
    color(i < g.wave and GOLD or i == g.wave and CREAM or LINE); lg.circle("fill", x, 166, i == R.WAVES and 10 or 6)
  end
end

local function skillRow(g)
  local cx, cy = 360, 700
  local ready = R.canChomp(g)
  local held = button("chomp", nil, cx - 62, cy - 62, 124, 124)
  color(INK); lg.circle("fill", cx, cy, 60)
  color(ready and RED or CARD); lg.circle("fill", cx, cy, held and 50 or 54)
  -- 입 모양: 위아래 이빨
  local gap = ready and 6 + 4 * sin(V.time * 8) or 2
  color(CREAM, ready and 1 or .45)
  for i = -2, g.chomp > 0 and -3 or 2 do
    lg.polygon("fill", cx + i * 15 - 7, cy - 22 - gap, cx + i * 15 + 7, cy - 22 - gap, cx + i * 15, cy - 2 - gap)
    lg.polygon("fill", cx + i * 15 - 7, cy + 22 + gap, cx + i * 15 + 7, cy + 22 + gap, cx + i * 15, cy + 2 + gap)
  end
  if g.chomp > 0 then
    lg.setColor(0, 0, 0, .5)
    lg.arc("fill", cx, cy, 54, -math.pi / 2, -math.pi / 2 + math.pi * 2 * g.chomp / g.stats.chompCd)
    outlined(memo("cd", math.ceil(g.chomp), tostring), cx - 50, cy - 20, 100, "center", 36, CREAM)
  end

  button("auto", nil, 40, 664, 180, 72)
  box(40, 664, 180, 72, CARD, 36); box(48, 672, 56, 56, g.auto and ELEMENT[1] or LINE, 28)
  text("자동", 116, 687, 90, "left", 24, g.auto and CREAM or DIM)

  if g.farming then
    button("boss", nil, 500, 664, 180, 72)
    box(500, 664, 180, 72, RED, 36, .8 + .2 * sin(V.time * 5)); text("도전", 500, 687, 180, "center")
  end
end

-- ── 아래 칸 ──
local TOP = 776
local function percent(v) return ("%.1f%%"):format(v * 100) end
local function upgrades(g)
  local s = g.stats
  for i = 1, 5 do
    local y = TOP + (i - 1) * 76
    box(20, y, 680, 68, CARD)
    box(30, y + 8, 52, 52, ELEMENT[i], 8)
    text(G.elementHanja[i], 30, y + 15, 52, "center", 36, INK)
    text(R.UPGRADES[i].name, 98, y + 9, 120)
    text(memo("uplv" .. i, g.up[i], function(v) return "LV " .. v end), 98, y + 37, 130, "left", 24, DIM)
    local value
    if i == 1 then value = memo("v1", s.regen, function(v) return percent(v) .. "/초" end)
    elseif i == 2 then value = num("v2", s.atk)
    elseif i == 3 then value = num("v3", s.hp)
    elseif i == 4 then value = memo("v4", s.crit, percent)
    else value = memo("v5", s.speed, function(v) return ("×%.2f"):format(v) end) end
    text(value, 230, y + 22, 220, "right", 24)
    local cap = R.UPGRADES[i].max
    local full, can = cap and g.up[i] >= cap, R.canUpgrade(g, i)
    local held = button("up", i, 480, y, 220, 68)
    box(486, y + (held and 9 or 6), 206, 56, can and GOLD or LINE, 10, held and .8 or 1)
    if full then text("최대", 486, y + 22, 206, "center", 24, DIM)
    else
      color(can and INK or DIM); lg.polygon("fill", 506, y + 40, 518, y + 24, 530, y + 40)
      text(num("cost" .. i, R.upgradeCost(g.up[i])), 536, y + 22, 146, "center", 24, can and INK or DIM)
    end
  end
end

local function board(g)
  local b = g.bonus
  for i = 1, 4 do
    local x, c = 20 + (i - 1) * 172, g.hand[i]
    local s, br = G.stemElement(c) + 1, G.branchElement(c) + 1
    local match = G.resonates(c)
    box(x, TOP, 164, 292, CARD)
    if match then color(GOLD); lg.setLineWidth(4); lg.rectangle("line", x + 2, TOP + 2, 160, 288, 10) end
    text(PILLARS[i], x, TOP + 8, 164, "center", 24, match and GOLD or DIM)
    box(x + 42, TOP + 40, 80, 74, ELEMENT[s]); text(G.stems[c % 10 + 1], x + 42, TOP + 53, 80, "center", 48, INK)
    box(x + 42, TOP + 120, 80, 74, ELEMENT[br]); text(G.branches[c % 12 + 1], x + 42, TOP + 133, 80, "center", 48, INK)
    local can = g.luck > 0
    local h1 = button("reroll", i, x, TOP + 200, 82, 90)
    box(x + 8, TOP + 208, 70, 74, can and (h1 and RED or GOLD) or LINE)
    -- 리롤: 도는 화살표
    color(INK); lg.setLineWidth(5); lg.arc("line", "open", x + 43, TOP + 245, 17, .4, 5.3)
    lg.polygon("fill", x + 48, TOP + 222, x + 64, TOP + 230, x + 50, TOP + 240)
    local h2 = button("flip", i, x + 82, TOP + 200, 82, 90)
    box(x + 86, TOP + 208, 70, 74, can and (h2 and RED or CREAM) or LINE)
    -- 음양 전환: 반은 검고 반은 붉은 원
    color(G.isYang(c) and RED or INK); lg.arc("fill", x + 121, TOP + 245, 21, -math.pi / 2, math.pi / 2)
    color(G.isYang(c) and INK or RED); lg.arc("fill", x + 121, TOP + 245, 21, math.pi / 2, math.pi * 1.5)
  end
  -- 오행 수와 맺음
  for i = 1, 5 do
    local x = 20 + (i - 1) * 68
    box(x, TOP + 306, 60, 60, ELEMENT[i], 8, b.letters[i] > 0 and 1 or .3)
    text(memo("let" .. i, b.letters[i], tostring), x, TOP + 317, 60, "center", 36, INK)
  end
  text(memo("all", b.all, function(v) return ("×%.2f"):format(v) end), 540, TOP + 317, 160, "right", 36, b.all >= 1 and GOLD or RED)
  local mark = b.combo >= 0 and COMBOS[b.combo + 1] or b.bad > 0 and "충·자형" or b.resonance > 0 and "공명" or ""
  text(mark, 368, TOP + 324, 170, "center", 24, b.bad > 0 and b.combo < 0 and RED or GOLD)
end

local function dex(g)
  for i = 1, 12 do
    local x, y = 20 + (i - 1) % 6 * 114, TOP + floor((i - 1) / 6) * 188
    local n = g.eaten[i]
    local step = R.dexSteps(n)
    box(x, y, 108, 180, CARD)
    if n > 0 then lg.setColor(1, 1, 1) else lg.setColor(.05, .05, .09) end
    Art.center(Art.get(R.TIER_DIRS[max(1, min(4, step))] .. "/" .. G.animalIds[i]), x + 54, y + 56, 88)
    text(num("dex" .. i, n), x, y + 106, 108, "center", 24, n > 0 and CREAM or DIM)
    for k = 1, 5 do color(k <= step and GOLD or LINE); lg.circle("fill", x + 54 + (k - 3) * 18, y + 144, 6) end
    bar(x + 10, y + 160, 88, 10, step < 5 and n / R.DEX_STEPS[step + 1] or 1, ELEMENT[G.branchElements[i] + 1])
  end
end

local function tabs()
  for i = 1, 3 do
    local x, on = (i - 1) * 240, V.tab == i
    button("tab", i, x, 1172, 240, 108)
    box(x + 4, on and 1172 or 1184, 232, 120, on and CARD or INK, 14)
    if on then color(GOLD); lg.rectangle("fill", x + 70, 1172, 100, 5, 2) end
    local cx = x + 72
    if i == 1 then for k = 1, 5 do local a = -math.pi / 2 + (k - 1) * math.pi * .4; color(ELEMENT[k], on and 1 or .5); lg.circle("fill", cx + math.cos(a) * 16, 1226 + sin(a) * 16, 7) end
    elseif i == 2 then color(on and CREAM or DIM); for k = 0, 3 do lg.rectangle("fill", cx - 22 + k * 12, 1208, 8, 16, 2); lg.rectangle("fill", cx - 22 + k * 12, 1228, 8, 16, 2) end
    else color(on and CREAM or DIM); lg.rectangle("fill", cx - 20, 1210, 18, 32, 3); lg.rectangle("fill", cx + 2, 1210, 18, 32, 3) end
    text(TABS[i], x + 108, 1214, 110, "left", 24, on and CREAM or DIM)
  end
end

local function veil() button("veil", nil, 0, 0, W, H); lg.setColor(.03, .03, .07, .82); lg.rectangle("fill", 0, 0, W, H) end

local function fortune(g)
  veil()
  outlined("대운", 0, 330, W, "center", 48, GOLD)
  for i = 1, 3 do
    local f, x = R.FORTUNES[g.choices[i]], 30 + (i - 1) * 224
    local held = button("fortune", i, x, 430, 212, 360)
    box(x, 430 + (held and 6 or 0), 212, 360, CARD, 14)
    color(ELEMENT[f.element + 1]); lg.setLineWidth(4); lg.rectangle("line", x + 3, 433 + (held and 6 or 0), 206, 354, 12)
    lg.circle("fill", x + 106, 540, 54)
    text(G.elementHanja[f.element + 1], x, 517, 212, "center", 48, INK)
    text(f.name, x, 630, 212, "center", 24)
    text(f.text, x + 12, 680, 188, "center", 24, GOLD)
  end
end

local function offline()
  veil()
  box(110, 440, 500, 330, CARD, 16)
  outlined("다녀온 사이", 110, 470, 500, "center", 36, CREAM)
  coin(220, 572, 18); text(V.offline.gold, 255, 554, 300, "left", 36, GOLD)
  color(ELEMENT[5]); lg.circle("fill", 220, 624, 14); text(V.offline.exp, 255, 612, 300, "left", 24)
  button("close", nil, 230, 672, 260, 76)
  box(230, 672, 260, 76, GOLD); text("받기", 230, 688, 260, "center", 36, INK)
end

-- 시작: 내 동물 고르기
function V.drawPick()
  count = 0
  sky(LANDS[5]); color(LANDS[5][2]); lg.rectangle("fill", 0, 600, W, 680)
  hills(60, 1290, 460, 260, LANDS[5][3]); hills(200, 1290, 270, 180, LANDS[5][4])
  outlined("팔자키우기", 0, 110, W, "center", 72, GOLD)
  text("내 동물", 0, 236, W, "center", 36)
  for i = 1, 12 do
    local x, y = 36 + (i - 1) % 3 * 220, 310 + floor((i - 1) / 3) * 226
    local held = button("pick", i - 1, x, y, 208, 214)
    box(x, y, 208, 214, held and LINE or CARD, 14, .92)
    lg.setColor(1, 1, 1); Art.center(Art.get("cubs/" .. G.animalIds[i]), x + 104, y + 88, 142)
    color(ELEMENT[G.branchElements[i] + 1]); lg.circle("fill", x + 26, y + 26, 13)
    text(G.animalNames[i], x, y + 176, 208, "center")
  end
end

function V.draw(g)
  count = 0
  scene(g)
  header(g)
  color(PANEL); lg.rectangle("fill", 0, 646, W, H - 646)
  skillRow(g)
  if V.tab == 1 then upgrades(g) elseif V.tab == 2 then board(g) else dex(g) end
  tabs()
  if V.noticeTime > 0 then outlined(V.notice, 0, 262, W, "center", 48, GOLD, min(1, V.noticeTime * 2)) end
  if V.flash > 0 then lg.setColor(1, 1, .9, V.flash * .8); lg.rectangle("fill", 0, 0, W, 646) end
  if V.offline then offline() elseif g.pending > 0 then fortune(g) end
end

function V.load()
  for _, size in ipairs({ 24, 36, 48, 72 }) do font[size] = lg.newFont("assets/fonts/Galmuri11.ttf", size) end
end

return V
