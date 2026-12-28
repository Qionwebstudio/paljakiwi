-- 들판 사냥 규칙(시제품 2). 순수 Lua(love.* 미참조). 화면은 step()이 남긴 events를 읽어 연출만 한다.
-- 고리: 들판으로 나가 사냥 → 먹고 자람 + 호리병에 정기 → 마당으로 돌아와 담기 → 네 기둥 세우기 → 더 멀리.
-- 전통에서 온 것: 오방(동 목·남 화·서 금·북 수·가운데 토), 방위별 지지(방합), 사신수·황룡, 상극·삼합·충·자형.
-- 게임이 정한 것: 수치, 호리병, 기둥 효과, 부적, 공명 보너스, 대운 카드.
local G = require("src.saju.ganji")
local R = {}

R.HOME = 280                -- 마당 반지름(가운데가 0,0)
R.WORLD = 2420              -- 들판 반지름
R.RINGS = 6                 -- 멀수록 센 고리 1..6
R.EVOLVE = { 1, 10, 22, 36 }
R.TIER_MULT = { 1, 1.25, 1.6, 2.1 }
R.TIER_DIRS = { "cubs", "adults", "kings", "spirits" }
R.TIER_NAMES = { "새끼", "성체", "왕", "영수" }
-- 방위 1 동, 2 남, 3 서, 4 북 (화면은 아래가 남쪽). 동물은 G.seasons(방합)와 같은 순서
R.DIR_ELEMENT = { 0, 1, 3, 4 }
R.PILLARS = { { effect = "체력" }, { effect = "호리병" }, { effect = "공격" }, { effect = "걸음", max = 20 } }
R.SLOTS = { 0, 4, 12, 24 }  -- 기둥 레벨 합이 이만큼이면 부적 칸이 하나씩 열린다
R.CAST_TIME, R.CAST_RADIUS = 1, 130
R.FORTUNES = {
  { name = "불꽃 대운", text = "공격 +20%", element = 1 },
  { name = "큰산 대운", text = "체력 +20%", element = 2 },
  { name = "금맥 대운", text = "정기 +25%", element = 3 },
  { name = "새싹 대운", text = "성장 +25%", element = 0 },
  { name = "샘물 대운", text = "호리병 +30%", element = 4 },
  { name = "바람 대운", text = "걸음 +6%", element = 0 },
}

local floor, min, max, sqrt, cos, sin, pi = math.floor, math.min, math.max, math.sqrt, math.cos, math.sin, math.pi
local function round(x) return floor(x + .5) end

-- 오행 상극(전통): 목극토·토극수·수극화·화극금·금극목
function R.beats(a, b) return (a + 2) % 5 == b end
function R.elementRate(a, b)
  if R.beats(a, b) then return 1.5 elseif R.beats(b, a) then return .8 end
  return 1
end
function R.tier(level)
  for t = 4, 1, -1 do if level >= R.EVOLVE[t] then return t end end
  return 1
end
function R.expNeed(level) return round(14 * 1.2 ^ (level - 1)) end
function R.pillarCost(level) return round(25 * 1.6 ^ level) end

-- 명식 보너스. 아직 세우지 않은 기둥은 -1
function R.handBonus(hand)
  local letters, built = { 0, 0, 0, 0, 0 }, {}
  local resonance, bad = 0, 0
  for i = 1, 4 do
    local c = hand[i]
    if c >= 0 then
      local s, b = G.stemElement(c) + 1, G.branchElement(c) + 1
      letters[s] = letters[s] + 1
      letters[b] = letters[b] + 1
      if G.resonates(c) then resonance = resonance + 1 end
      for _, o in ipairs(built) do if G.clash(c, o) or G.selfPunish(c, o) then bad = bad + 1 end end
      built[#built + 1] = c
    end
  end
  local combo = G.combo(built)
  local all = 1 + .1 * resonance - .05 * bad
  if combo >= 4 then all = all + .2 elseif combo >= 0 then all = all + .25 end
  return { letters = letters, resonance = resonance, bad = bad, combo = combo, all = all }
end

-- 부적: 같은 것 셋이 모이면 저절로 한 등급 오른다(1·3·9·27·81개 → 1~5등급)
function R.charmGrade(count)
  local grade, need = 0, 1
  while grade < 5 and count >= need do grade, need = grade + 1, need * 3 end
  return grade
end
function R.pillarSum(g) return g.pillars[1] + g.pillars[2] + g.pillars[3] + g.pillars[4] end
function R.slots(g)
  local n, sum = 0, R.pillarSum(g)
  for i = 1, 4 do if sum >= R.SLOTS[i] then n = i end end
  return n
end

function R.refresh(g)
  local hb = R.handBonus(g.hand)
  local L, f, p, s = hb.letters, g.fortunes, g.pillars, g.stats
  local grow = 1.1 ^ (g.level - 1) * R.TIER_MULT[R.tier(g.level)] * hb.all
  s.atk = 7 * grow * (1 + .12 * p[3]) * (1 + .06 * L[2]) * (1 + .2 * f[1])
  s.hp = 90 * grow * (1 + .12 * p[1]) * (1 + .06 * L[3]) * (1 + .2 * f[2])
  s.pouch = round(50 * 1.45 ^ p[2] * (1 + .3 * f[5]) * 4 ^ (g.era - 1))
  s.speed = 255 * (1 + .02 * p[4]) * (1 + .06 * min(f[6], 5))
  s.regen = .03 * (1 + .15 * L[1])
  s.crit = .08 + .03 * L[4]
  s.haste = 1 + .05 * L[5]
  s.gold, s.exp = 1 + .25 * f[3], 1 + .25 * f[4]
  g.bonus = hb
  g.hp = min(g.hp or s.hp, s.hp)
end

function R.new(animal, draw)
  local g = {
    animal = animal, level = 1, exp = 0, gold = 0, pouch = 0, luck = 0, era = 1, pending = 0,
    x = 0, y = 90, spill = 0, spillX = 0, spillY = 0,
    pillars = { 0, 0, 0, 0 }, hand = { -1, -1, -1, -1 },
    charms = { 0, 0, 0, 0, 0 }, equip = { 0, 0, 0, 0, 0 }, beaten = { 0, 0, 0, 0 },
    eaten = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }, fortunes = { 0, 0, 0, 0, 0, 0 },
  }
  local e = G.branchElement(animal) + 1
  g.charms[e], g.equip[e] = 1, 1          -- 내 오행 부적 하나로 시작
  return R.start(g, draw)
end

-- 저장하지 않는 상태를 붙인다(새 게임·불러오기 공용)
function R.start(g, draw)
  g.draw, g.stats, g.events, g.shots, g.choices = draw, {}, {}, {}, {}
  g.bite, g.calm, g.face, g.down = 0, 9, 1, 0
  g.cool, g.spin = { .3, .3, .3, .3, .3 }, 0
  R.refresh(g)
  g.hp = g.stats.hp
  R.populate(g)
  if g.pending > 0 then R.offerFortune(g) end
  return g
end

local function emit(g, kind, x, y, a, b) g.events[#g.events + 1] = { kind = kind, x = x, y = y, a = a, b = b } end

local harden
-- ── 들판 채우기 ──
local KIND = {
  wild  = { hp = 1, atk = 1, gold = 1, exp = 1, size = 92 },
  elite = { hp = 5, atk = 1.5, gold = 6, exp = 6, size = 150 },
  boss  = { hp = 14, atk = 1.8, gold = 25, exp = 25, size = 250 },
}
function R.enemyStats(ring, kind, era)
  local d, k, e = ring - 1, KIND[kind], era - 1
  return 18 * 2.6 ^ d * k.hp * 14 ^ e, 3.4 * 2.35 ^ d * k.atk * 9 ^ e, 4 * 1.8 ^ d * k.gold * 4 ^ e, 4 * 1.9 ^ d * k.exp * 5 ^ e
end
local function place(g, kind, ring, dir, x, y, animal)
  local e = { kind = kind, ring = ring, dir = dir, hx = x, hy = y, animal = animal, size = KIND[kind].size + (kind == "wild" and ring * 5 or 0) }
  e.element = kind == "boss" and (dir == 5 and 2 or R.DIR_ELEMENT[dir]) or G.branchElement(animal)
  e.tier = min(4, floor((ring - 1) / 2) + (kind == "elite" and 2 or 1) + (g.era - 1))
  e.x, e.y, e.face, e.swing, e.slow, e.dead, e.born, e.cast, e.wait = x, y, -1, .5, 0, 0, 1, 0, 3
  e.maxHp, e.atk, e.gold, e.exp = R.enemyStats(ring, kind, g.era)
  e.hp = e.maxHp
  g.enemies[#g.enemies + 1] = e
  return e
end
function R.populate(g)
  g.enemies = {}
  local all = true
  for dir = 1, 4 do
    local middle = (dir - 1) * pi / 2
    for ring = 1, R.RINGS do
      local r = 210 + ring * 300
      for _ = 1, 5 + ring do
        local a = middle + (g.draw(1000) / 1000 - .5) * 1.45
        local d = r + g.draw(260) - 130
        place(g, "wild", ring, dir, cos(a) * d, sin(a) * d, G.seasons[dir][g.draw(3) + 1])
      end
      if ring == 2 or ring == 4 or ring == 6 then
        local a = middle + (ring == 4 and -.5 or .5)
        place(g, "elite", ring, dir, cos(a) * r, sin(a) * r, G.seasons[dir][ring / 2])
      end
    end
    local boss = place(g, "boss", R.RINGS, dir, cos(middle) * 2230, sin(middle) * 2230, 4)
    if g.beaten[dir] == 1 then boss.dead = math.huge else all = false end
  end
  -- 황룡: 사신수를 모두 이기면 마당 위쪽에 나타난다
  g.dragon = place(g, "boss", R.RINGS, 5, 0, -640, 4)
  harden(g)
  g.dragon.dead = all and 0 or math.huge
end

-- ── 자라기 ──
function R.gainExp(g, amount)
  g.exp = g.exp + amount
  local from = g.level
  while g.exp >= R.expNeed(g.level) do
    g.exp, g.level = g.exp - R.expNeed(g.level), g.level + 1
  end
  if g.level > from then
    R.refresh(g)
    g.hp = min(g.stats.hp, g.hp + g.stats.hp * .3)
    emit(g, R.tier(g.level) > R.tier(from) and "evolve" or "level", g.x, g.y, g.level)
  end
end
function R.gainCharm(g, element, n)
  local i = element + 1
  local before = R.charmGrade(g.charms[i])
  g.charms[i] = g.charms[i] + n
  if before == 0 then R.toggleCharm(g, element) end     -- 빈 칸이 있으면 바로 찬다
  emit(g, "charm", g.x, g.y, element, R.charmGrade(g.charms[i]))
end
function R.equipped(g)
  local n = 0
  for i = 1, 5 do n = n + g.equip[i] end
  return n
end
function R.toggleCharm(g, element)
  local i = element + 1
  if g.equip[i] == 1 then g.equip[i] = 0; return true end
  if g.charms[i] < 1 or R.equipped(g) >= R.slots(g) then return false end
  g.equip[i] = 1
  return true
end

-- 사신수를 하나 먹을 때마다 남은 신수가 강해진다(한꺼번에 다 잡히지 않게)
function harden(g)
  local n = g.beaten[1] + g.beaten[2] + g.beaten[3] + g.beaten[4]
  for i = 1, #g.enemies do
    local e = g.enemies[i]
    if e.kind == "boss" then
      local hp, atk = R.enemyStats(R.RINGS, "boss", g.era)
      local own = e.dir == 5 and 1.25 or 1
      e.maxHp, e.atk = hp * own * 1.35 ^ n, atk * own * 1.15 ^ n
      e.hp = e.maxHp
    end
  end
end

local function eat(g, e)
  local gold = e.gold * g.stats.gold
  local room = max(0, g.stats.pouch - g.pouch)
  if gold > room then emit(g, "full", g.x, g.y) end
  g.pouch = g.pouch + min(gold, room)
  emit(g, "eat", e.x, e.y, e, min(gold, room))
  local grow = e.exp * g.stats.exp
  if e.kind == "boss" then
    e.dead = math.huge
    g.luck = g.luck + 3
    R.gainCharm(g, e.element, 3)
    if e.dir == 5 then           -- 황룡을 먹으면 운이 바뀐다: 더 센 들판 + 대운 카드
      g.era, g.beaten = g.era + 1, { 0, 0, 0, 0 }
      g.pending = g.pending + 1
      if g.pending == 1 then R.offerFortune(g) end
      g.reset = true
      emit(g, "era", g.x, g.y, g.era)
    else
      g.beaten[e.dir] = 1
      harden(g)
      emit(g, "boss", g.x, g.y, e.dir)
      if g.beaten[1] + g.beaten[2] + g.beaten[3] + g.beaten[4] == 4 then g.dragon.dead = 0; emit(g, "dragon", g.x, g.y) end
    end
  else
    g.eaten[e.animal + 1] = g.eaten[e.animal + 1] + 1
    if e.animal == g.animal then grow = grow * 2 end      -- 같은 종은 2배(컨셉 후보: 흡수 성장)
    e.dead = e.kind == "elite" and 60 or 14 + e.ring * 2
    if e.kind == "elite" then R.gainCharm(g, e.element, 1) end
  end
  R.gainExp(g, grow)
end

local function strike(g, e, mult, element)
  if e.dead > 0 then return end
  local crit = g.draw(1000) < g.stats.crit * 1000
  local damage = g.stats.atk * mult * R.elementRate(element, e.element) * (crit and 2 or 1)
  e.hp, e.angry = e.hp - damage, 4
  emit(g, "hit", e.x, e.y - e.size * .8, damage, crit)
  if e.hp <= 0 then eat(g, e) end
end

local function hurt(g, damage)
  if g.down > 0 then return end
  g.hp, g.calm = g.hp - damage, 0
  emit(g, "hurt", g.x, g.y, damage)
  if g.hp <= 0 then
    g.hp, g.down = 0, 1.6
    -- 호리병이 깨진다: 들고 있던 정기를 그 자리에 쏟는다(전에 쏟은 것과 합친다)
    if g.pouch > 0 then g.spill, g.spillX, g.spillY, g.pouch = g.spill + g.pouch, g.x, g.y, 0 end
    emit(g, "down", g.x, g.y)
  end
end

-- ── 부적: 오행마다 다른 저절로 나가는 공격 ──
R.CHARM_COOL = { 1.5, 1.1, 2, .35, 1.7 }
local function nearest(g, range)
  local best, bd
  for i = 1, #g.enemies do
    local e = g.enemies[i]
    if e.dead <= 0 then
      local d = (e.x - g.x) ^ 2 + (e.y - g.y) ^ 2
      if d < range * range and (not bd or d < bd) then best, bd = e, d end
    end
  end
  return best
end
local function around(g, x, y, r, mult, element, inner)
  for i = 1, #g.enemies do
    local e = g.enemies[i]
    if e.dead <= 0 then
      local d = sqrt((e.x - x) ^ 2 + (e.y - y) ^ 2)
      if d < r + e.size * .25 and d > (inner or -1) then strike(g, e, mult, element) end
    end
  end
end
R.BLADE = 135
local function charms(g, dt)
  for i = 1, 5 do
    if g.equip[i] == 1 then
      g.cool[i] = g.cool[i] - dt * g.stats.haste
      if g.cool[i] <= 0 then
        local power, target = 1.5 ^ (R.charmGrade(g.charms[i]) - 1), nearest(g, 330)
        g.cool[i] = target and R.CHARM_COOL[i] or .1
        if target then
          if i == 1 then         -- 목 덩굴: 한 상대를 물고 체력 회복
            emit(g, "vine", target.x, target.y)
            strike(g, target, 1.1 * power, 0)
            g.hp = min(g.stats.hp, g.hp + g.stats.hp * .03)
          elseif i == 3 then     -- 토 지진: 둘레를 친다
            emit(g, "quake", g.x, g.y, 190); around(g, g.x, g.y, 190, .9 * power, 2)
          elseif i == 4 then     -- 금 칼날: 둘레를 도는 칼
            around(g, g.x, g.y, R.BLADE + 30, .3 * power, 3, R.BLADE - 85)
          else                   -- 화 불씨(터짐)·수 물결(꿰뚫고 느리게)
            local dx, dy = target.x - g.x, target.y - g.y
            local d = max(1, sqrt(dx * dx + dy * dy))
            local v = i == 2 and 560 or 420
            g.shots[#g.shots + 1] = { element = i - 1, x = g.x, y = g.y - 30, vx = dx / d * v, vy = dy / d * v, life = i == 2 and .8 or 1.1, power = power, seen = {} }
          end
        end
      end
    end
  end
  for k = #g.shots, 1, -1 do
    local s = g.shots[k]
    s.x, s.y, s.life = s.x + s.vx * dt, s.y + s.vy * dt, s.life - dt
    local gone = s.life <= 0
    for i = 1, #g.enemies do
      local e = g.enemies[i]
      if gone then break end
      local reach = e.size * .4 + (s.element == 4 and 45 or 12)
      if e.dead <= 0 and not s.seen[e] and (e.x - s.x) ^ 2 + (e.y - e.size * .35 - s.y) ^ 2 < reach * reach then
        if s.element == 1 then
          emit(g, "boom", s.x, s.y, 95); around(g, s.x, s.y, 95, .9 * s.power, 1); gone = true
        else s.seen[e] = true; e.slow = 1.5; strike(g, e, .9 * s.power, 4) end
      end
    end
    if gone then table.remove(g.shots, k) end
  end
end

-- ── 상대 움직임 ──
local function enemies(g, dt, home)
  for i = 1, #g.enemies do
    local e = g.enemies[i]
    if e.dead > 0 then
      e.dead = e.dead - dt
      if e.dead <= 0 then e.dead, e.hp, e.x, e.y, e.born, e.angry = 0, e.maxHp, e.hx, e.hy, 0, 0 end
    else
      e.born = min(1, e.born + dt * 2)
      local dx, dy = g.x - e.x, g.y - e.y
      local d2 = dx * dx + dy * dy
      if d2 < 1.2e6 or e.moved then
        e.angry, e.slow = max(0, (e.angry or 0) - dt), max(0, e.slow - dt)
        local far = (e.x - e.hx) ^ 2 + (e.y - e.hy) ^ 2
        local sight = e.kind == "boss" and 420 or 110 + e.ring * 25   -- 가까운 고리일수록 순하다
        local chase = not home and g.down <= 0 and (d2 < sight * sight or e.angry > 0) and far < 620 ^ 2
        local d = max(1, sqrt(d2))
        local reach = e.size * .42 + 34
        local tx, ty = 0, 0
        if e.cast > 0 then                                -- 신수의 내려치기: 붉은 원을 피한다
          e.cast = e.cast - dt
          if e.cast <= 0 then
            emit(g, "slam", e.cx, e.cy, R.CAST_RADIUS)
            if (g.x - e.cx) ^ 2 + (g.y - e.cy) ^ 2 < R.CAST_RADIUS ^ 2 then hurt(g, e.atk * 2) end
          end
        elseif chase then
          e.moved = true
          if d > reach then tx, ty = dx / d, dy / d end
          e.swing = e.swing - dt
          if d <= reach + 12 and e.swing <= 0 then
            e.swing = 1
            emit(g, "swing", e.x, e.y, e)
            hurt(g, e.atk * R.elementRate(e.element, G.branchElement(g.animal)))
          end
          if e.kind == "boss" then
            e.wait = e.wait - dt
            if e.wait <= 0 then e.wait, e.cast, e.cx, e.cy = 3.2, R.CAST_TIME, g.x, g.y end
          end
        elseif far > 100 then
          local b = sqrt(far)
          tx, ty = (e.hx - e.x) / b, (e.hy - e.y) / b
          e.hp = min(e.maxHp, e.hp + e.maxHp * .15 * dt)
        else e.moved = false; e.hp = min(e.maxHp, e.hp + e.maxHp * .15 * dt) end
        if tx ~= 0 or ty ~= 0 then
          local v = (125 + e.ring * 9) * (e.slow > 0 and .5 or 1) * dt
          e.x, e.y = e.x + tx * v, e.y + ty * v
          if math.abs(tx) > .1 then e.face = tx > 0 and 1 or -1 end
          local r = sqrt(e.x * e.x + e.y * e.y)             -- 마당에는 못 들어온다
          if r < R.HOME + 30 then e.x, e.y = e.x / r * (R.HOME + 30), e.y / r * (R.HOME + 30) end
        end
      end
    end
  end
end

function R.atHome(g) return g.x * g.x + g.y * g.y < R.HOME * R.HOME end

-- dt초 진행. mx, my: 끄는 방향(길이 0..1)
function R.step(g, dt, mx, my)
  if g.pending > 0 then return end
  if g.reset then g.reset = nil; g.x, g.y, g.shots = 0, 90, {}; R.refresh(g); g.hp = g.stats.hp; R.populate(g) end
  local s = g.stats
  if g.down > 0 then
    g.down = g.down - dt
    if g.down <= 0 then g.down, g.x, g.y, g.hp = 0, 0, 90, s.hp end
    enemies(g, dt, true)
    return
  end
  local len = sqrt(mx * mx + my * my)
  if len > 1 then mx, my = mx / len, my / len end
  g.moving = len > .1
  if g.moving then
    g.x, g.y = g.x + mx * s.speed * dt, g.y + my * s.speed * dt
    if math.abs(mx) > .1 then g.face = mx > 0 and 1 or -1 end
    local r = sqrt(g.x * g.x + g.y * g.y)
    if r > R.WORLD then g.x, g.y = g.x / r * R.WORLD, g.y / r * R.WORLD end
  end
  local home = R.atHome(g)
  g.calm = g.calm + dt
  if home then g.hp = min(s.hp, g.hp + s.hp * .3 * dt)
  elseif g.calm > 3 then g.hp = min(s.hp, g.hp + s.hp * s.regen * dt) end
  -- 마당에 들어오면 호리병의 정기가 내 것이 된다
  if home and g.pouch > 0 then
    local flow = min(g.pouch, max(s.pouch, g.pouch) * 1.5 * dt)
    g.pouch, g.gold = g.pouch - flow, g.gold + flow
    if g.pouch < .01 then g.pouch = 0; emit(g, "bank", g.x, g.y) end
  end
  if g.spill > 0 and (g.x - g.spillX) ^ 2 + (g.y - g.spillY) ^ 2 < 70 ^ 2 then
    g.pouch, g.spill = g.pouch + g.spill, 0
    emit(g, "found", g.x, g.y)
  end
  -- 물기: 닿는 거리의 가장 가까운 상대를 저절로 문다
  g.bite = g.bite - dt * s.haste
  if g.bite <= 0 and not home then      -- 마당 안에서는 싸우지 않는다
    local e = nearest(g, 200)
    if e and (e.x - g.x) ^ 2 + (e.y - g.y) ^ 2 < (82 + e.size * .42) ^ 2 then
      g.bite = .55
      g.face = e.x > g.x and 1 or -1
      emit(g, "bite", e.x, e.y)
      strike(g, e, 1, G.branchElement(g.animal))
    end
  end
  g.spin = (g.spin + dt * 3.4) % (2 * pi)
  if home then g.shots = #g.shots > 0 and {} or g.shots else charms(g, dt) end
  enemies(g, dt, home)
end

-- ── 네 기둥 ──
function R.canRaise(g, i)
  local m = R.PILLARS[i].max
  return not (m and g.pillars[i] >= m) and g.gold >= R.pillarCost(g.pillars[i])
end
function R.raise(g, i)
  if not R.canRaise(g, i) then return false end
  g.gold = g.gold - R.pillarCost(g.pillars[i])
  g.pillars[i] = g.pillars[i] + 1
  if g.hand[i] < 0 then g.hand[i] = g.draw(60) end        -- 처음 세울 때 간지가 새겨진다
  if g.pillars[i] % 3 == 0 then g.luck = g.luck + 1 end   -- 3레벨마다 복 1개
  R.refresh(g)
  emit(g, "raise", 0, 0, i)
  return true
end
function R.reroll(g, i)
  if g.luck < 1 or g.hand[i] < 0 then return false end
  g.luck, g.hand[i] = g.luck - 1, g.draw(60)
  R.refresh(g)
  return true
end
function R.flip(g, i)
  if g.luck < 1 or g.hand[i] < 0 then return false end
  g.luck, g.hand[i] = g.luck - 1, G.flip(g.hand[i])
  R.refresh(g)
  return true
end

-- 대운: 서로 다른 카드 3장 중 1장
function R.offerFortune(g)
  local pool = { 1, 2, 3, 4, 5, 6 }
  for i = 1, 3 do
    local k = i + g.draw(#pool - i + 1)
    pool[i], pool[k] = pool[k], pool[i]
    g.choices[i] = pool[i]
  end
end
function R.chooseFortune(g, i)
  if g.pending < 1 or not g.choices[i] then return false end
  g.fortunes[g.choices[i]] = g.fortunes[g.choices[i]] + 1
  g.pending = g.pending - 1
  R.refresh(g)
  if g.pending > 0 then R.offerFortune(g) end
  return true
end

-- 자리 비운 동안 기둥이 정기를 모은다: 2시간에 호리병 하나, 최대 8시간. 기둥이 없으면 0
function R.offline(g, seconds)
  if seconds < 60 or R.pillarSum(g) == 0 then return 0 end
  local gold = floor(g.stats.pouch * min(seconds, 8 * 3600) / 7200)
  g.gold = g.gold + gold
  return gold
end

return R
