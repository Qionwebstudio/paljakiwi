-- 들판 사냥 규칙(시제품 3). 순수 Lua(love.* 미참조). 화면은 step()이 남긴 events를 읽어 연출만 한다.
-- 고리: 마을에서 길을 따라 사냥터로 → 사냥 → 먹고 자람 + 호리병에 정기 → 가득 차면 저절로 담김 → 네 기둥 → 더 멀리.
-- 섬 다섯은 마을·쉼터의 포탈로 오간다. 시작 마을은 내 사주의 일간(나를 뜻하는 글자) 오행 섬이다.
-- 전통에서 온 것: 오행과 지지, 신수, 상극·삼합·충·자형. 게임이 정한 것: 수치, 호리병, 기둥 효과, 부적, 공명, 대운 카드.
local G = require("src.saju.ganji")
local M = require("src.game.map")
local R = {}

R.RINGS = M.RINGS           -- 멀수록 센 고리 1..6
R.NEAR = 1150               -- 이 안의 상대만 움직인다(넓은 맵에서도 가볍게)
R.EVOLVE = { 1, 10, 22, 36 }
R.TIER_MULT = { 1, 1.25, 1.6, 2.1 }
R.TIER_DIRS = { "cubs", "adults", "kings", "spirits" }
R.TIER_NAMES = { "새끼", "성체", "왕", "영수" }
R.PILLARS = { { effect = "체력" }, { effect = "정기" }, { effect = "공격" }, { effect = "걸음", max = 20 } }
R.SLOTS = { 0, 4, 12, 24 }  -- 기둥 레벨 합이 이만큼이면 부적 칸이 하나씩 열린다
R.CAST_TIME, R.CAST_RADIUS = 1, 130
R.FORTUNES = {
  { name = "불꽃 대운", text = "공격 +20%", element = 1 },
  { name = "큰산 대운", text = "체력 +20%", element = 2 },
  { name = "금맥 대운", text = "정기 +25%", element = 3 },
  { name = "새싹 대운", text = "성장 +25%", element = 0 },
  { name = "샘물 대운", text = "회복 +30%", element = 4 },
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
  local A = g.absorb
  local grow = 1.088 ^ (g.level - 1) * R.TIER_MULT[R.tier(g.level)] * hb.all
  -- 흡수한 오행(사용자 결정 2026-12-28): 목 체력회복, 화 공격력, 토 방어력, 금 치명타피해, 수 공격속도. 명식 글자도 같은 능력을 돕는다
  s.atk = 7 * grow * (1 + .003 * A[2]) * (1 + .12 * p[3]) * (1 + .06 * L[2]) * (1 + .2 * f[1])
  s.hp = 90 * grow * (1 + .12 * p[1]) * (1 + .2 * f[2])
  s.pouch = round(40 * 1.1 ^ (g.level - 1) * 4 ^ (g.era - 1))   -- 호리병 크기: 가득 차면 저절로 담긴다
  s.speed = 280 * (1 + .02 * p[4]) * (1 + .06 * min(f[6], 5))
  s.regen = min(.075, (.012 + .05 * A[1] / (A[1] + 400)) * (1 + .1 * L[1]) * (1 + .3 * f[5]))   -- 초당 최대 체력 비율. 3초 동안 안 맞으면 4배
  s.defense = (10 + A[3]) * (1 + .1 * L[3])
  s.guard = 200 / (200 + s.defense)                             -- 받는 피해 배율
  s.crit = .15
  s.critDamage = 2 + .003 * A[4] + .12 * L[4]
  s.haste = (1 + 1.5 * A[5] / (A[5] + 600)) * (1 + .04 * L[5])
  s.gold, s.exp = (1 + .12 * p[2]) * (1 + .25 * f[3]), 1 + .25 * f[4]
  g.bonus = hb
  g.hp = min(g.hp or s.hp, s.hp)
end

-- 내 사주로 시작할 때의 재료. pillars: 연·월·일·시주(모르면 -1). 동물은 띠, 시작 섬은 일간 오행
function R.birth(pillars)
  return { animal = G.branch(pillars[1]), home = G.stemElement(pillars[3]) + 1, natal = { pillars[1], pillars[2], pillars[3], pillars[4] } }
end
-- start: R.birth() 결과, 또는 동물 번호만(그 동물 지지의 오행 섬에서 시작)
function R.new(start, draw)
  if type(start) == "number" then start = { animal = start, home = G.branchElement(start) + 1 } end
  local home = start.home
  local g = {
    animal = start.animal, home = home, island = home, restAt = home, spillAt = home,
    born = start.natal and 1 or 0, natal = start.natal or { -1, -1, -1, -1 }, level = 1, exp = 0, gold = 0, pouch = 0, luck = 0, era = 1, pending = 0,
    x = 0, y = 90, spill = 0, spillX = 0, spillY = 0, restX = 0, restY = 90,
    pillars = { 0, 0, 0, 0 }, hand = { -1, -1, -1, -1 },
    absorb = { 0, 0, 0, 0, 0 }, charms = { 0, 0, 0, 0, 0 }, equip = { 0, 0, 0, 0, 0 }, beaten = { 0, 0, 0, 0, 0 },
    eaten = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }, fortunes = { 0, 0, 0, 0, 0, 0 },
  }
  local e = home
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

-- ── 맵 채우기 ──
local KIND = {
  wild  = { hp = 1, atk = 1, gold = 1, exp = 1, size = 92 },
  elite = { hp = 5, atk = 1.5, gold = 6, exp = 6, size = 150 },
  boss  = { hp = 14, atk = 1.8, gold = 25, exp = 25, size = 250 },
}
function R.enemyStats(ring, kind, era)
  local d, k, e = ring - 1, KIND[kind], era - 1
  return 18 * 2.6 ^ d * k.hp * 14 ^ e, 3.4 * 2.35 ^ d * k.atk * 9 ^ e, 4 * 1.8 ^ d * k.gold * 4 ^ e, 4 * 1.9 ^ d * k.exp * 5 ^ e
end
-- 흡수량: 보통은 고리 번호(1~6), 우두머리 5배, 신수 25배
function R.absorbAmount(ring, kind) return ring * (kind == "boss" and 25 or kind == "elite" and 5 or 1) end
function R.sight(e) return e.kind == "boss" and 420 or 110 + e.ring * 25 end   -- 가까운 고리일수록 순하다
local function place(g, kind, ring, dir, d, l, animal)
  local x, y = M.world(dir, d, l)
  local e = { kind = kind, ring = ring, dir = dir, hx = x, hy = y, animal = animal, size = KIND[kind].size + (kind == "wild" and ring * 5 or 0) }
  e.element = dir - 1                      -- 맵의 오행 = 그 맵 동물 지지의 오행
  e.tier = min(4, floor((ring - 1) / 2) + (kind == "elite" and 2 or 1) + (g.era - 1))
  e.x, e.y, e.face, e.swing, e.slow, e.dead, e.born, e.cast, e.wait, e.angry = x, y, -1, .5, 0, 0, 1, 0, 3, 0
  e.maxHp, e.atk, e.gold, e.exp = R.enemyStats(ring, kind, g.era)
  e.hp = e.maxHp
  e.gain = R.absorbAmount(ring, kind)       -- 먹으면 얻는 오행(e.element)의 양
  g.enemies[#g.enemies + 1] = e
  return e
end
-- 신수를 하나 먹을 때마다 남은 신수가 강해진다(한꺼번에 다 잡히지 않게)
local function harden(g)
  local n = 0
  for i = 1, 5 do n = n + g.beaten[i] end
  local hp, atk = R.enemyStats(R.RINGS, "boss", g.era)
  for i = 1, 5 do
    local b = g.bosses[i]
    b.maxHp, b.atk = hp * 1.35 ^ n, atk * 1.15 ^ n
    b.hp = b.maxHp
  end
end
function R.populate(g)
  g.enemies, g.bosses, g.near, g.scan = {}, {}, {}, 0
  -- 무리 하나: 네댓 마리. 길 바로 옆에는 두지 않아 길 위는 비교적 안전하다
  local function pack(dir, ring, d, l)
    local x, y = M.world(dir, d, l)
    if M.safeAt(dir, x, y, 420) or math.abs(l) > M.half(dir, d, l < 0 and -1 or 1) - 170 then return end
    local animals = M.REGIONS[dir].animals
    for _ = 1, 4 + g.draw(2) do
      place(g, "wild", ring, dir, d + g.draw(240) - 120, l + g.draw(240) - 120, animals[g.draw(#animals) + 1])
    end
  end
  for dir = 1, 5 do
    for ring = 1, R.RINGS do
      local from = M.START + (ring - 1) * M.RING
      for k = 1, 5 do                                       -- 길가 무리: 왼쪽·오른쪽 번갈아
        local d, way = from + (k - .5) / 5 * M.RING, (k + ring) % 2 == 0 and 1 or -1
        pack(dir, ring, d, M.road(dir, d) + way * (330 + ring * 25 + g.draw(130)))
      end
      for k = 1, 4 do                                       -- 길에서 먼 무리
        local way = k % 2 == 0 and 1 or -1
        pack(dir, ring, from + (k - .5) / 4 * M.RING, way * (900 + g.draw(650)))
      end
      if ring % 2 == 0 then
        local d, l = M.side(dir, ring)
        local animals = M.REGIONS[dir].animals
        place(g, "elite", ring, dir, d, l, animals[ring / 2 % #animals + 1])
      end
    end
    local d = M.BOSS
    local boss = place(g, "boss", R.RINGS, dir, d, M.road(dir, d), 4)
    if g.beaten[dir] == 1 then boss.dead = math.huge end
    g.bosses[dir] = boss
  end
  harden(g)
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

local function eat(g, e)
  local gold = e.gold * g.stats.gold
  g.pouch = g.pouch + gold
  local a = e.element + 1
  g.absorb[a] = g.absorb[a] + e.gain
  R.refresh(g)
  emit(g, "eat", e.x, e.y, e, gold)
  if g.pouch >= g.stats.pouch then R.bank(g, 1.1) end        -- 가득 차면 그 자리에서 내 것이 된다(덤 10%)
  local grow = e.exp * g.stats.exp
  if e.kind == "boss" then
    e.dead = math.huge
    g.luck = g.luck + 3
    R.gainCharm(g, e.element, 3)
    g.beaten[e.dir] = 1
    emit(g, "boss", g.x, g.y, e.dir)
    local n = 0
    for i = 1, 5 do n = n + g.beaten[i] end
    if n == 5 then             -- 다섯 신수를 모두 먹으면 운이 바뀐다: 더 센 들판 + 대운 카드
      g.era, g.beaten = g.era + 1, { 0, 0, 0, 0, 0 }
      g.pending = g.pending + 1
      if g.pending == 1 then R.offerFortune(g) end
      g.reset = true
      emit(g, "era", g.x, g.y, g.era)
    else harden(g) end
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
  local damage = g.stats.atk * mult * R.elementRate(element, e.element) * (crit and g.stats.critDamage or 1)
  e.hp, e.angry = e.hp - damage, 4
  emit(g, "hit", e.x, e.y - e.size * .8, damage, crit)
  if e.hp <= 0 then eat(g, e) end
end

local function hurt(g, damage)
  if g.down > 0 then return end
  damage = damage * g.stats.guard
  g.hp, g.calm = g.hp - damage, 0
  emit(g, "hurt", g.x, g.y, damage)
  if g.hp <= 0 then
    g.hp, g.down = 0, 1.6
    -- 호리병이 깨진다: 들고 있던 정기를 그 자리에 쏟는다(전에 쏟은 것과 합친다)
    if g.pouch > 0 then g.spill, g.spillX, g.spillY, g.pouch, g.spillAt = g.spill + g.pouch, g.x, g.y, 0, g.island end
    emit(g, "down", g.x, g.y)
  end
end

-- ── 부적: 오행마다 다른 저절로 나가는 공격 ──
R.CHARM_COOL = { 1.5, 1.1, 2, .35, 1.7 }
local function nearest(g, range)
  local best, bd
  for i = 1, #g.near do
    local e = g.near[i]
    if e.dead <= 0 then
      local d = (e.x - g.x) ^ 2 + (e.y - g.y) ^ 2
      if d < range * range and (not bd or d < bd) then best, bd = e, d end
    end
  end
  return best
end
local function around(g, x, y, r, mult, element, inner)
  for i = 1, #g.near do
    local e = g.near[i]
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
    for i = 1, #g.near do
      local e = g.near[i]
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
-- 가까운 상대만 추린다(0.25초마다). 멀어진 상대는 제자리로 돌려놓는다
local function scan(g, dt)
  g.scan = g.scan - dt
  if g.scan > 0 then return end
  g.scan = .25
  local near = g.near
  for i = #near, 1, -1 do near[i] = nil end
  for i = 1, #g.enemies do
    local e = g.enemies[i]
    if e.dead > 0 then
      e.dead = e.dead - .25
      if e.dead <= 0 then e.dead, e.hp, e.x, e.y, e.born, e.angry, e.moved = 0, e.maxHp, e.hx, e.hy, 0, 0, false end
    elseif e.dir == g.island and (e.x - g.x) ^ 2 + (e.y - g.y) ^ 2 < R.NEAR ^ 2 then near[#near + 1] = e
    elseif e.moved or e.hp < e.maxHp then e.x, e.y, e.hp, e.moved, e.angry, e.cast = e.hx, e.hy, e.maxHp, false, 0, 0 end
  end
end
local function enemies(g, dt, home)
  for i = 1, #g.near do
    local e = g.near[i]
    if e.dead <= 0 then
      e.born = min(1, e.born + dt * 2)
      local dx, dy = g.x - e.x, g.y - e.y
      local d2 = dx * dx + dy * dy
      e.angry, e.slow = max(0, e.angry - dt), max(0, e.slow - dt)
      local far = (e.x - e.hx) ^ 2 + (e.y - e.hy) ^ 2
      local sight = R.sight(e)
      local chase = not home and g.down <= 0 and (d2 < sight * sight or e.angry > 0) and far < 620 ^ 2
      local d = max(1, sqrt(d2))
      local reach = e.size * .42 + 34
      local tx, ty = 0, 0
      if e.cast > 0 then                                  -- 신수의 내려치기: 붉은 원을 피한다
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
      else
        if far > 100 then local b = sqrt(far); tx, ty = (e.hx - e.x) / b, (e.hy - e.y) / b else e.moved = false end
        e.hp = min(e.maxHp, e.hp + e.maxHp * .15 * dt)
      end
      if tx ~= 0 or ty ~= 0 then
        local v = (125 + e.ring * 9) * (e.slow > 0 and .5 or 1) * dt
        e.x, e.y = e.x + tx * v, e.y + ty * v
        if math.abs(tx) > .1 then e.face = tx > 0 and 1 or -1 end
        local s = M.safeAt(e.dir, e.x, e.y, 30)                  -- 마을과 쉼터에는 못 들어온다
        if s then
          local ox, oy = e.x - s.x, e.y - s.y
          local r = max(1, sqrt(ox * ox + oy * oy))
          e.x, e.y = s.x + ox / r * (s.r + 30), s.y + oy / r * (s.r + 30)
        end
      end
    end
  end
end

-- 호리병의 정기를 내 것으로 담는다. bonus: 가득 채웠을 때의 덤
function R.bank(g, bonus)
  if g.pouch <= 0 then return end
  local gold = g.pouch * (bonus or 1)
  g.gold, g.pouch = g.gold + gold, 0
  emit(g, "bank", g.x, g.y, gold)
end

-- 포탈로 다른 섬 마을에 간다. 마을이나 쉼터의 포탈 위에서만 된다
function R.travel(g, island)
  if g.down > 0 or not M.REGIONS[island] or not M.onPad(g.island, g.x, g.y) then return false end
  R.bank(g)
  g.island, g.x, g.y, g.shots, g.scan, g.pad = island, 0, 90, {}, 0, false
  for i = #g.near, 1, -1 do g.near[i] = nil end
  emit(g, "arrive", 0, 90, island)
  return true
end

-- dt초 진행. mx, my: 끄는 방향(길이 0..1)
function R.step(g, dt, mx, my)
  if g.pending > 0 then return end
  if g.reset then
    g.reset = nil
    g.island, g.restAt = g.home, g.home
    g.x, g.y, g.restX, g.restY, g.spill, g.shots = 0, 90, 0, 90, 0, {}
    R.refresh(g); g.hp = g.stats.hp; R.populate(g)
  end
  local s = g.stats
  scan(g, dt)
  if g.down > 0 then
    g.down = g.down - dt
    if g.down <= 0 then g.island = g.restAt; g.down, g.x, g.y, g.hp, g.scan = 0, g.restX, g.restY, s.hp, 0 end
    enemies(g, dt, true)
    return
  end
  local len = sqrt(mx * mx + my * my)
  if len > 1 then mx, my = mx / len, my / len end
  g.moving = len > .1
  if g.moving then
    g.road = M.onRoad(g.island, g.x, g.y)
    local v = s.speed * (g.road and 1.25 or 1) * dt       -- 길 위에서는 빠르다
    g.x, g.y = M.clamp(g.island, g.x + mx * v, g.y + my * v)
    if math.abs(mx) > .1 then g.face = mx > 0 and 1 or -1 end
  end
  local home = M.safeAt(g.island, g.x, g.y)
  g.calm = g.calm + dt
  g.hp = min(s.hp, g.hp + s.hp * (home and .3 or g.calm > 3 and s.regen * 4 or s.regen) * dt)
  if home then
    if g.restAt ~= g.island or g.restX ~= home.x or g.restY ~= home.y + 90 then   -- 들른 쉼터에서 다시 깨어난다
      g.restAt, g.restX, g.restY = g.island, home.x, home.y + 90
      emit(g, "rest", g.x, g.y, home.village)
    end
    R.bank(g)
  end
  -- 포탈에 올라서면 한 번만 알린다(내려왔다가 다시 올라서야 또 열린다)
  local pad = M.onPad(g.island, g.x, g.y)
  if pad and not g.pad then emit(g, "portal", g.x, g.y) end
  g.pad = pad
  if g.spill > 0 and g.spillAt == g.island and (g.x - g.spillX) ^ 2 + (g.y - g.spillY) ^ 2 < 70 ^ 2 then
    g.gold = g.gold + g.spill
    emit(g, "found", g.x, g.y, g.spill)
    g.spill = 0
  end
  -- 물기: 닿는 거리의 가장 가까운 상대를 저절로 문다
  g.bite = g.bite - dt * s.haste
  if g.bite <= 0 and not home then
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

-- 옛 저장에 사주를 붙인다: 자란 것은 그대로 두고 시작 섬과 새길 간지만 정한다
function R.setBirth(g, start)
  g.home, g.natal, g.born = start.home, start.natal, 1
  g.island, g.x, g.y, g.restAt, g.restX, g.restY = g.home, 0, 90, g.home, 0, 90
  g.scan, g.shots, g.pad = 0, {}, false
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
  if g.hand[i] < 0 then g.hand[i] = g.natal[i] >= 0 and g.natal[i] or g.draw(60) end   -- 처음 세우면 내 사주의 간지가 새겨진다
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

-- 자리 비운 동안 기둥이 정기를 모은다: 1시간에 호리병 하나, 최대 8시간. 기둥이 없으면 0
function R.offline(g, seconds)
  if seconds < 60 or R.pillarSum(g) == 0 then return 0 end
  local gold = floor(g.stats.pouch * g.stats.gold * min(seconds, 8 * 3600) / 3600)
  g.gold = g.gold + gold
  return gold
end

return R
